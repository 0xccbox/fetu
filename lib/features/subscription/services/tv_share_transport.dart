/// Локальный приёмник подписки на телевизор/ПК/телефон по Wi-Fi.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../../../core/constants/subscription_constants.dart';
import '../models/share_models.dart';
import 'lan_ipv4_selector.dart';
import 'lan_share_framing.dart';
import 'lan_share_session.dart';
import 'tv_share_protocol.dart';
import 'tv_share_sender.dart';

export 'tv_share_sender.dart';

/// Приёмник (или раздатчик pull-QR) на стороне устройства: слушает локальный сокет.
class TvShareReceiver {
  TvShareReceiver._({
    required ServerSocket server,
    required this.endpoint,
    required bool allowLegacyV1,
    required bool restrictToPrivateClients,
  })  : _server = server,
        _allowLegacyV1 = allowLegacyV1 || endpoint.version < 2,
        _restrictToPrivateClients = restrictToPrivateClients {
    _listen();
  }

  final ServerSocket _server;
  final bool _allowLegacyV1;
  final bool _restrictToPrivateClients;
  final Set<Socket> _clients = {};
  final Map<String, int> _pendingPerIp = {};
  final Map<String, ({int failures, DateTime? blockedUntil})> _sasLimits = {};
  static const int _maxTrackedSasIps = 64;

  Socket? _acceptedClient;
  final Completer<String> _received = Completer<String>();
  final StreamController<IncomingShareEvent> _incomingSessions =
      StreamController<IncomingShareEvent>.broadcast();
  bool _v2SessionActive = false;
  bool _closed = false;

  /// Помечает, занят ли приёмник живой сессией v2 (блокирует перехват).
  void setV2SessionActive(bool active) {
    _v2SessionActive = active;
  }

  /// Точка подключения, которая кодируется в QR-код.
  final TvShareEndpoint endpoint;

  /// QR-код для сканера Fetu с одноразовым ключом шифрования.
  String get qrPayload => endpoint.toUriString();

  /// Ожидает получения одиночной ссылки от старого клиента v1.
  Future<String> waitForUrl() => _received.future;

  /// Поток входящих живых сессий v2 (`QR` и `автопоиск рядом`).
  Stream<IncomingShareEvent> get incomingSessions => _incomingSessions.stream;

  /// Запускает приёмник (или раздатчик [ShareQrMode.pull]) на свободном порту.
  ///
  /// Для приёмников `version >= 2` старый неаутентифицированный кадр v1 по
  /// умолчанию отключён (`allowLegacyV1: true` — только для тестов совместимости).
  static Future<TvShareReceiver> start({
    LanIpv4Resolver? resolveIp,
    InternetAddress? bindAddress,
    ShareQrMode mode = ShareQrMode.push,
    String deviceName = '',
    ShareDeviceKind deviceKind = ShareDeviceKind.tv,
    int version = 2,
    bool allowLegacyV1 = false,
  }) async {
    final List<String> hosts;
    if (resolveIp != null) {
      final single = await resolveIp();
      hosts = single == null ? const <String>[] : <String>[single];
    } else {
      hosts = await findLanIpv4Candidates();
    }
    if (hosts.isEmpty) {
      throw const TvShareException(TvShareErrorKind.noLocalNetwork);
    }
    final primaryHost = hosts.first;
    final key = _randomKey();
    final targetBind = bindAddress ??
        (hosts.length > 1
            ? InternetAddress.anyIPv4
            : InternetAddress.tryParse(primaryHost) ?? InternetAddress.anyIPv4);
    final server = await ServerSocket.bind(targetBind, 0);
    return TvShareReceiver._(
      server: server,
      allowLegacyV1: allowLegacyV1,
      restrictToPrivateClients:
          bindAddress == null && hosts.every(isRfc1918Ipv4),
      endpoint: TvShareEndpoint(
        host: primaryHost,
        hosts: hosts,
        port: server.port,
        key: key,
        version: version,
        mode: mode,
        deviceName: deviceName,
        deviceKind: deviceKind,
      ),
    );
  }

  /// Выбирает лучший локальный IPv4-адрес устройства, минуя виртуальные адаптеры.
  static Future<String?> findLanIpv4() => findBestLanIpv4();

  /// Возвращает отсортированный список локальных IPv4-адресов (лучшие первыми).
  static Future<List<String>> findLanIpv4Candidates() =>
      findRankedLanIpv4Candidates();

  /// Выбирает приоритетный IPv4 из списка `(interfaceName, address)`.
  static String? pickBestLanIpv4(
    Iterable<({String interfaceName, String address})> candidates,
  ) {
    final ranked = rankLanIpv4Addresses(candidates);
    return ranked.isEmpty ? null : ranked.first;
  }

  /// Сортирует уникальные локальные IPv4 по надёжности (Wi-Fi/Ethernet первыми).
  static List<String> rankLanIpv4Candidates(
    Iterable<({String interfaceName, String address})> candidates,
  ) =>
      rankLanIpv4Addresses(candidates);

  static Uint8List _randomKey() {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(
        TvShareProtocol.keyLengthBytes,
        (_) => random.nextInt(256),
      ),
    );
  }

  bool _isRemoteAllowed(String remoteIp) =>
      !_restrictToPrivateClients ||
      isRfc1918Ipv4(remoteIp) ||
      isLoopbackIpv4(remoteIp);

  bool _isIpSasBlocked(String remoteIp) {
    final state = _sasLimits[remoteIp];
    if (state == null || state.blockedUntil == null) return false;
    if (DateTime.now().isBefore(state.blockedUntil!)) return true;
    _sasLimits.remove(remoteIp);
    return false;
  }

  void _listen() {
    _server.listen(
      (socket) {
        final remoteIp = socket.remoteAddress.address;
        final pendingForIp = _pendingPerIp[remoteIp] ?? 0;
        if (_closed ||
            _acceptedClient != null ||
            _v2SessionActive ||
            !_isRemoteAllowed(remoteIp) ||
            pendingForIp >= SubscriptionConstants.tvShareMaxPendingPerIp ||
            _clients.length >= SubscriptionConstants.tvShareMaxClients) {
          socket.destroy();
          return;
        }
        _clients.add(socket);
        _pendingPerIp[remoteIp] = pendingForIp + 1;
        unawaited(_handleClient(socket, remoteIp));
      },
      onError: (_) {},
      cancelOnError: false,
    );
  }

  Future<void> _handleClient(Socket socket, String remoteIp) async {
    final iterator = StreamIterator<Uint8List>(socket);
    var ownershipTransferred = false;
    final deadline =
        DateTime.now().add(SubscriptionConstants.tvShareReadTimeout);
    try {
      final header = BytesBuilder(copy: false);
      while (header.length < 4) {
        final chunk = await _nextChunk(iterator, deadline);
        if (chunk == null || chunk.isEmpty) return;
        if (header.length == 0 && chunk[0] != ftv2Magic[0]) {
          header.add(chunk);
          break;
        }
        if (header.length + chunk.length > maxBufferedShareBytes) return;
        header.add(chunk);
      }
      final first = header.toBytes();
      if (EncryptedShareSession.startsWithFtv2Magic(first)) {
        ownershipTransferred = await _handleV2Client(
          socket,
          iterator,
          first,
          remoteIp,
          deadline,
        );
        return;
      }
      if (!_allowLegacyV1 || _v2SessionActive) {
        await _sendAck(socket, accepted: false);
        return;
      }
      await _handleBinaryClient(socket, iterator, first, deadline);
    } catch (_) {
      // Игнорируем случайные/битые подключения в локальной сети.
    } finally {
      if (!ownershipTransferred) {
        try {
          await iterator.cancel().timeout(const Duration(seconds: 1));
        } catch (_) {}
        socket.destroy();
      }
      _clients.remove(socket);
      final left = (_pendingPerIp[remoteIp] ?? 1) - 1;
      if (left <= 0) {
        _pendingPerIp.remove(remoteIp);
      } else {
        _pendingPerIp[remoteIp] = left;
      }
    }
  }

  Future<bool> _handleV2Client(
    Socket socket,
    StreamIterator<Uint8List> iterator,
    Uint8List firstChunk,
    String remoteIp,
    DateTime deadline,
  ) async {
    if (_closed ||
        _v2SessionActive ||
        _acceptedClient != null ||
        !_incomingSessions.hasListener) {
      return false;
    }
    final header = BytesBuilder(copy: false)..add(firstChunk);
    while (header.length < 5) {
      final chunk = await _nextChunk(iterator, deadline);
      if (chunk == null) return false;
      if (header.length + chunk.length > maxBufferedShareBytes) return false;
      header.add(chunk);
    }
    final all = header.toBytes();
    final mode = all[4];
    final remainder = Uint8List.fromList(all.sublist(5));
    if (mode == ftv2ModeQr) {
      final session = await EncryptedShareSession.acceptQr(
        socket: socket,
        iterator: iterator,
        key: endpoint.key,
        remainder: remainder,
        deadline: deadline,
      );
      if (session == null ||
          _closed ||
          _v2SessionActive ||
          _acceptedClient != null ||
          _incomingSessions.isClosed) {
        await session?.close();
        return session != null;
      }
      _incomingSessions.add(IncomingQrSession(session));
      return true;
    }
    if (mode == ftv2ModeSas) {
      if (_isIpSasBlocked(remoteIp)) return false;
      try {
        final result = await LanSasHandshakeHost.accept(
          socket: socket,
          iterator: iterator,
          remainder: remainder,
          deadline: deadline,
        );
        if (result == null) {
          recordSasFailure(remoteIp: remoteIp);
          return false;
        }
        if (_closed ||
            _v2SessionActive ||
            _acceptedClient != null ||
            _incomingSessions.isClosed ||
            _isIpSasBlocked(remoteIp)) {
          await result.session.close();
          return true;
        }
        _incomingSessions.add(
          IncomingSasSession(
            session: result.session,
            sasCode: result.sasCode,
            peerName: result.peerName,
            peerKind: result.peerKind,
            remoteConfirmed: result.remoteConfirmed,
            remoteIp: remoteIp,
          ),
        );
        return true;
      } catch (_) {
        recordSasFailure(remoteIp: remoteIp);
        return false;
      }
    }
    return false;
  }

  /// Фиксирует неудачную попытку SAS для конкретного IP (короткая пауза без DoS).
  void recordSasFailure({String? remoteIp}) {
    final key = (remoteIp == null || remoteIp.isEmpty) ? 'unknown' : remoteIp;
    if (!_sasLimits.containsKey(key) &&
        _sasLimits.length >= _maxTrackedSasIps) {
      _sasLimits.remove(_sasLimits.keys.first);
    }
    final prev = _sasLimits[key];
    final failures = (prev?.failures ?? 0) + 1;
    final hitLimit = failures >= SubscriptionConstants.tvShareMaxSasAttempts;
    _sasLimits[key] = (
      failures: hitLimit ? 0 : failures,
      blockedUntil: hitLimit
          ? DateTime.now().add(SubscriptionConstants.tvShareSasCooldown)
          : prev?.blockedUntil,
    );
  }

  Future<void> _handleBinaryClient(
    Socket socket,
    StreamIterator<Uint8List> iterator,
    Uint8List firstChunk,
    DateTime deadline,
  ) async {
    final payload = await _readFramedPayload(iterator, firstChunk, deadline);
    if (payload == null) {
      await _sendAck(socket, accepted: false);
      return;
    }
    final url = await TvShareProtocol.decodePayload(payload, endpoint.key);
    if (url == null || _closed || _acceptedClient != null || _v2SessionActive) {
      await _sendAck(socket, accepted: false);
      return;
    }
    _acceptedClient = socket;
    try {
      await _sendAck(socket, accepted: true);
      if (!_closed) _received.complete(url);
      await close();
    } finally {
      _acceptedClient = null;
    }
  }

  static Future<Uint8List?> _nextChunk(
    StreamIterator<Uint8List> iterator,
    DateTime deadline,
  ) async {
    final remaining = deadline.difference(DateTime.now());
    if (remaining <= Duration.zero) return null;
    final hasNext = await iterator.moveNext().timeout(remaining);
    return hasNext ? iterator.current : null;
  }

  static Future<Uint8List?> _readFramedPayload(
    StreamIterator<Uint8List> iterator,
    Uint8List firstChunk,
    DateTime deadline,
  ) async {
    final buffer = ChunkedByteBuffer()..add(firstChunk);
    int? expectedLength;
    while (true) {
      if (expectedLength == null && buffer.length >= 4) {
        expectedLength = buffer.peekUint32BigEndian();
        if (expectedLength <= 0 ||
            expectedLength > TvShareProtocol.maxFrameBytes) {
          return null;
        }
      }
      if (expectedLength != null && buffer.length >= 4 + expectedLength) {
        buffer.takeExact(4);
        return buffer.takeExact(expectedLength);
      }
      final chunk = await _nextChunk(iterator, deadline);
      if (chunk == null) return null;
      if (buffer.length + chunk.length > TvShareProtocol.maxFrameBytes + 4) {
        return null;
      }
      buffer.add(chunk);
    }
  }

  static Future<void> _sendAck(Socket socket, {required bool accepted}) async {
    socket.add(
      Uint8List.fromList([
        accepted ? TvShareProtocol.ackAccepted : TvShareProtocol.ackRejected,
      ]),
    );
    await socket.flush().timeout(lanShareFlushTimeout);
  }

  /// Останавливает приёмник и закрывает сокет.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    for (final socket in _clients) {
      if (socket != _acceptedClient) socket.destroy();
    }
    if (!_incomingSessions.isClosed) await _incomingSessions.close();
    await _server.close();
  }
}
