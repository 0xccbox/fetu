/// Локальный приёмник и отправитель подписки на телевизор/ПК по Wi-Fi.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../../../core/constants/subscription_constants.dart';
import 'tv_share_http_handler.dart';
import 'tv_share_protocol.dart';

/// Причина сбоя локального обмена между телефоном и телевизором.
enum TvShareErrorKind {
  /// На устройстве нет локального Wi-Fi/LAN-адреса.
  noLocalNetwork,

  /// Не удалось подключиться к устройству по локальному адресу.
  unreachable,

  /// Устройство отклонило переданный кадр.
  rejected,
}

/// Ошибка обмена подпиской между телефоном и принимающим устройством.
class TvShareException implements Exception {
  /// Создаёт ошибку.
  const TvShareException(this.kind);

  /// Классификация ошибки для локализации в UI.
  final TvShareErrorKind kind;

  @override
  String toString() => 'TvShareException($kind)';
}

/// Провайдер локального IPv4-адреса устройства (переопределяется в тестах).
typedef LanIpv4Resolver = Future<String?> Function();

/// Приёмник на стороне телевизора/ПК: слушает локальный сокет для Fetu и браузера.
class TvShareReceiver {
  TvShareReceiver._({
    required ServerSocket server,
    required this.endpoint,
    required bool preferRu,
  })  : _server = server,
        _preferRu = preferRu {
    _listen();
  }

  final ServerSocket _server;
  final bool _preferRu;
  final Completer<String> _received = Completer<String>();
  bool _closed = false;

  /// Точка подключения, которая кодируется в QR-код.
  final TvShareEndpoint endpoint;

  /// Универсальный локальный URL для QR-кода (работает и в камере, и в Fetu).
  String get qrPayload => endpoint.toWebUriString();

  /// Ожидает получения валидной ссылки подписки от телефона.
  Future<String> waitForUrl() => _received.future;

  /// Запускает приёмник на свободном порту локального интерфейса.
  ///
  /// Throws: [TvShareException] с [TvShareErrorKind.noLocalNetwork], если у
  /// устройства нет доступного локального IPv4-адреса (Wi-Fi/Ethernet).
  static Future<TvShareReceiver> start({
    LanIpv4Resolver? resolveIp,
    InternetAddress? bindAddress,
    bool preferRu = true,
  }) async {
    final host = await (resolveIp ?? findLanIpv4)();
    if (host == null) {
      throw const TvShareException(TvShareErrorKind.noLocalNetwork);
    }
    final key = _randomKey();
    final server = await ServerSocket.bind(
      bindAddress ?? InternetAddress.anyIPv4,
      0,
    );
    return TvShareReceiver._(
      server: server,
      endpoint: TvShareEndpoint(host: host, port: server.port, key: key),
      preferRu: preferRu,
    );
  }

  /// Выбирает лучший локальный IPv4-адрес устройства, минуя виртуальные адаптеры.
  static Future<String?> findLanIpv4() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
      includeLinkLocal: false,
    );
    return pickBestLanIpv4([
      for (final iface in interfaces)
        for (final addr in iface.addresses)
          (interfaceName: iface.name, address: addr.address),
    ]);
  }

  /// Выбирает приоритетный IPv4 из списка `(interfaceName, address)`.
  static String? pickBestLanIpv4(
    Iterable<({String interfaceName, String address})> candidates,
  ) {
    String? bestIp;
    var bestScore = -1000;
    for (final entry in candidates) {
      final ip = entry.address.trim();
      if (ip.isEmpty) continue;
      final score = _scoreLanCandidate(entry.interfaceName, ip);
      if (score > bestScore) {
        bestScore = score;
        bestIp = ip;
      }
    }
    return bestIp;
  }

  static int _scoreLanCandidate(String ifaceName, String ip) {
    final lower = ifaceName.toLowerCase();
    var score = 0;
    if (_isPrivateLanIpv4(ip)) {
      score += ip.startsWith('192.168.') || ip.startsWith('10.') ? 100 : 80;
    }
    if (_virtualAdapterTokens.any(lower.contains)) {
      score -= 60;
    } else if (_preferredAdapterTokens.any(lower.contains)) {
      score += 20;
    }
    return score;
  }

  static const _virtualAdapterTokens = [
    'vethernet',
    'wsl',
    'hyper-v',
    'virtualbox',
    'vmware',
    'docker',
    'tailscale',
    'zerotier',
    'hamachi',
    'radmin',
    'sing-box',
    'utun',
    'tun',
    'tap',
    'wg',
    'loopback',
    'bluetooth',
  ];

  static const _preferredAdapterTokens = [
    'wi-fi',
    'wifi',
    'wlan',
    'ethernet',
    'беспроводн',
    'en0',
    'en1',
    'eth',
  ];

  static bool _isPrivateLanIpv4(String ip) {
    if (ip.startsWith('192.168.') || ip.startsWith('10.')) return true;
    if (ip.startsWith('172.')) {
      final second = int.tryParse(ip.split('.').elementAtOrNull(1) ?? '');
      return second != null && second >= 16 && second <= 31;
    }
    return false;
  }

  static Uint8List _randomKey() {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(
        TvShareProtocol.keyLengthBytes,
        (_) => random.nextInt(256),
      ),
    );
  }

  void _listen() {
    _server.listen(
      (socket) => unawaited(_handleClient(socket)),
      onError: (_) {},
      cancelOnError: false,
    );
  }

  Future<void> _handleClient(Socket socket) async {
    final iterator = StreamIterator<Uint8List>(socket);
    try {
      final first = await _nextChunk(
        iterator,
        DateTime.now().add(SubscriptionConstants.tvShareReadTimeout),
      );
      if (first == null || first.isEmpty) return;
      if (_looksLikeHttp(first)) {
        await TvShareHttpHandler.handle(
          socket: socket,
          iterator: iterator,
          firstChunk: first,
          endpoint: endpoint,
          preferRu: _preferRu,
          isCompleted: () => _received.isCompleted || _closed,
          readChunk: _nextChunk,
          onAccepted: _completeWithUrl,
        );
      } else {
        await _handleBinaryClient(socket, iterator, first);
      }
    } catch (_) {
      // Игнорируем случайные/битые подключения в локальной сети.
    } finally {
      try {
        await iterator.cancel();
      } catch (_) {}
      try {
        await socket.close();
      } catch (_) {}
    }
  }

  static bool _looksLikeHttp(Uint8List first) {
    final byte = first[0];
    return byte >= 0x41 && byte <= 0x5A;
  }

  Future<void> _handleBinaryClient(
    Socket socket,
    StreamIterator<Uint8List> iterator,
    Uint8List firstChunk,
  ) async {
    final payload = await _readFramedPayload(iterator, firstChunk);
    if (payload == null) {
      await _sendAck(socket, accepted: false);
      return;
    }
    final url = await TvShareProtocol.decodePayload(payload, endpoint.key);
    if (url == null) {
      await _sendAck(socket, accepted: false);
      return;
    }
    await _sendAck(socket, accepted: true);
    await _completeWithUrl(url);
  }

  Future<void> _completeWithUrl(String url) async {
    if (!_received.isCompleted) {
      _received.complete(url);
    }
    await close();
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
  ) async {
    final deadline =
        DateTime.now().add(SubscriptionConstants.tvShareReadTimeout);
    final buffer = BytesBuilder(copy: false)..add(firstChunk);
    int? expectedLength;

    while (true) {
      if (buffer.length > TvShareProtocol.maxFrameBytes + 4) {
        return null;
      }
      if (expectedLength == null && buffer.length >= 4) {
        final header = ByteData.sublistView(buffer.toBytes(), 0, 4);
        expectedLength = header.getUint32(0, Endian.big);
        if (expectedLength <= 0 ||
            expectedLength > TvShareProtocol.maxFrameBytes) {
          return null;
        }
      }
      if (expectedLength != null && buffer.length >= 4 + expectedLength) {
        final all = buffer.toBytes();
        return Uint8List.sublistView(all, 4, 4 + expectedLength);
      }
      final chunk = await _nextChunk(iterator, deadline);
      if (chunk == null) return null;
      buffer.add(chunk);
    }
  }

  static Future<void> _writeAndFlush(Socket socket, Uint8List bytes) async {
    socket.add(bytes);
    await socket.flush();
  }

  static Future<void> _sendAck(Socket socket, {required bool accepted}) =>
      _writeAndFlush(
        socket,
        Uint8List.fromList([
          accepted ? TvShareProtocol.ackAccepted : TvShareProtocol.ackRejected,
        ]),
      );

  /// Останавливает приёмник и закрывает сокет.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _server.close();
  }
}

/// Отправитель ссылки подписки с телефона на телевизор/ПК.
abstract final class TvShareSender {
  /// Зашифровывает [subscriptionUrl] и отправляет его в приёмник [endpoint].
  ///
  /// Throws: [TvShareException] если устройство недоступно или отклонило кадр.
  static Future<void> sendUrl({
    required TvShareEndpoint endpoint,
    required String subscriptionUrl,
    Duration connectTimeout = SubscriptionConstants.tvShareConnectTimeout,
    Duration ackTimeout = SubscriptionConstants.tvShareAckTimeout,
  }) async {
    final Uint8List frame;
    try {
      frame = await TvShareProtocol.encodeFrame(subscriptionUrl, endpoint.key);
    } on FormatException {
      throw const TvShareException(TvShareErrorKind.rejected);
    }

    final Socket socket;
    try {
      socket = await Socket.connect(
        endpoint.host,
        endpoint.port,
        timeout: connectTimeout,
      );
    } on SocketException {
      throw const TvShareException(TvShareErrorKind.unreachable);
    } on TimeoutException {
      throw const TvShareException(TvShareErrorKind.unreachable);
    }

    try {
      socket.add(frame);
      await socket.flush();
      final ack = await socket.first.timeout(ackTimeout);
      if (ack.isEmpty || ack.first != TvShareProtocol.ackAccepted) {
        throw const TvShareException(TvShareErrorKind.rejected);
      }
    } on TvShareException {
      rethrow;
    } catch (_) {
      throw const TvShareException(TvShareErrorKind.unreachable);
    } finally {
      try {
        await socket.close();
      } catch (_) {}
    }
  }
}
