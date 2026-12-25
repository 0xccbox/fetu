/// Двусторонний зашифрованный канал живой сессии поверх одного TCP-сокета.
///
/// Гарантии безопасности:
/// - Разные ключи `AES-256-GCM` для направлений `c2s` и `s2c` и привязка
///   `(mode, dir, seq)` через `AAD` (защита от отражения, повтора и перестановки).
/// - В QR-режиме сервер требует валидный расшифрованный первый кадр ДО закрытия QR.
/// - В SAS-режиме сообщения не передаются и не пропускаются до взаимного подтверждения;
///   `sas_confirm` принимается ровно один раз с непереносимым общим дедлайном.
/// - Одноподписочный поток буферизирует ранние `hello`/`batch` без потерь.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../../core/constants/subscription_constants.dart';
import '../models/share_models.dart';
import 'lan_share_framing.dart';
import 'lan_share_messages.dart';
import 'tv_share_protocol.dart';

export 'lan_share_messages.dart';

/// Двусторонний зашифрованный канал живой сессии `FTV2`.
class EncryptedShareSession {
  EncryptedShareSession._({
    required Socket socket,
    required StreamIterator<Uint8List> iterator,
    required int mode,
    required String sendDirection,
    required String recvDirection,
    required int initialSendSeq,
    required int initialRecvSeq,
    required Uint8List sendKey,
    required Uint8List recvKey,
    required Uint8List fingerprintKey,
    required Uint8List initialBuffer,
    required bool sasRequired,
    Duration? sasTimeout,
    Completer<bool>? confirmCompleter,
    ShareSessionMessage? firstMessage,
  })  : _socket = socket,
        _iterator = iterator,
        _mode = mode,
        _sendDirection = sendDirection,
        _recvDirection = recvDirection,
        _sendSeq = initialSendSeq,
        _recvSeq = initialRecvSeq,
        _sendKey = SecretKey(sendKey),
        _recvKey = SecretKey(recvKey),
        fingerprintKey = Uint8List.fromList(fingerprintKey),
        _sasRequired = sasRequired,
        _localSasApproved = !sasRequired,
        _remoteSasApproved = !sasRequired,
        _remoteConfirmCompleter = confirmCompleter {
    if (firstMessage != null) _incoming.add(firstMessage);
    if (initialBuffer.isNotEmpty) _buffer.add(initialBuffer);
    _pumpIncoming();
    if (sasRequired && sasTimeout != null) {
      // Общий жёсткий дедлайн не сбрасывается входящими кадрами.
      _sasTimer = Timer(sasTimeout, () {
        if (!isMutuallyConfirmed) {
          if (_remoteConfirmCompleter != null &&
              !_remoteConfirmCompleter.isCompleted) {
            _remoteConfirmCompleter.complete(false);
          }
          unawaited(close());
        }
      });
    }
  }

  final Socket _socket;
  final StreamIterator<Uint8List> _iterator;
  final int _mode;
  final String _sendDirection;
  final String _recvDirection;
  int _sendSeq;
  int _recvSeq;
  final SecretKey _sendKey;
  final SecretKey _recvKey;
  final ChunkedByteBuffer _buffer = ChunkedByteBuffer();
  final StreamController<ShareSessionMessage> _incoming =
      StreamController<ShareSessionMessage>();
  final Completer<bool>? _remoteConfirmCompleter;
  final bool _sasRequired;
  bool _localSasApproved;
  bool _remoteSasApproved;
  bool _remoteSasReceived = false;
  Timer? _sasTimer;
  Future<void> _writeTail = Future<void>.value();
  bool _closed = false;

  /// Одноразовый ключ HMAC для несвязываемых отпечатков «Обновится».
  final Uint8List fingerprintKey;

  /// Поток входящих проверенных сообщений (один владелец, без потерь).
  Stream<ShareSessionMessage> get messages => _incoming.stream;

  /// Закрыта ли сессия.
  bool get isClosed => _closed;

  /// Готова ли сессия к передаче секретных данных (взаимное подтверждение SAS).
  bool get isMutuallyConfirmed => _localSasApproved && _remoteSasApproved;

  /// Проверяет, начинается ли буфер со знакомой 4-байтной сигнатуры `FTV2`.
  static bool startsWithFtv2Magic(List<int> bytes) {
    if (bytes.length < ftv2Magic.length) return false;
    for (var i = 0; i < ftv2Magic.length; i++) {
      if (bytes[i] != ftv2Magic[i]) return false;
    }
    return true;
  }

  /// Параллельно пробует все IPv4-адреса и возвращает первый рабочий TCP-сокет.
  static Future<Socket> connectAnyHost({
    required List<String> hosts,
    required int port,
    Duration timeout = SubscriptionConstants.tvShareRaceConnectTimeout,
  }) =>
      connectAnyShareHost(hosts: hosts, port: port, timeout: timeout);

  /// Клиент: открывает живую сессию по ключу QR и сразу шлёт зашифрованный `hello`.
  static Future<EncryptedShareSession> connectWithQr(
    TvShareEndpoint endpoint, {
    SharePeerHello? clientHello,
    Duration timeout = SubscriptionConstants.tvShareRaceConnectTimeout,
  }) async {
    final keys = await LanSasHandshake.deriveFromSharedKey(endpoint.key);
    final socket = await connectAnyHost(
      hosts: endpoint.candidateHosts,
      port: endpoint.port,
      timeout: timeout,
    );
    try {
      socket.add(<int>[...ftv2Magic, ftv2ModeQr]);
      await writeEncryptedShareJson(
        socket,
        SecretKey(keys.clientToServerKey),
        ShareHelloMessage(
          clientHello ??
              const SharePeerHello(
                name: '',
                kind: ShareDeviceKind.phone,
                role: ShareDeviceRole.send,
              ),
        ).toJson(),
        aad: buildShareFrameAad(mode: ftv2ModeQr, direction: 'c2s', seq: 0),
      );
      return EncryptedShareSession._(
        socket: socket,
        iterator: StreamIterator<Uint8List>(socket),
        mode: ftv2ModeQr,
        sendDirection: 'c2s',
        recvDirection: 's2c',
        initialSendSeq: 1,
        initialRecvSeq: 0,
        sendKey: keys.clientToServerKey,
        recvKey: keys.serverToClientKey,
        fingerprintKey: keys.fingerprintKey,
        initialBuffer: Uint8List(0),
        sasRequired: false,
      );
    } catch (_) {
      socket.destroy();
      rethrow;
    }
  }

  /// Клиент: запускает `X25519`-рукопожатие при подключении через автопоиск рядом.
  static Future<
      ({
        EncryptedShareSession session,
        String sasCode,
        Future<bool> remoteConfirmed,
      })> connectWithSas({
    required NearbyShareDevice device,
    required String localName,
    required ShareDeviceKind localKind,
    Duration connectTimeout = SubscriptionConstants.tvShareRaceConnectTimeout,
    Duration sasTimeout = SubscriptionConstants.tvShareSasTimeout,
  }) async {
    final socket = await connectAnyHost(
      hosts: device.hosts,
      port: device.port,
      timeout: connectTimeout,
    );
    final iterator = StreamIterator<Uint8List>(socket);
    try {
      final keyPair = await LanSasHandshake.newKeyPair();
      final pubBytes = (await keyPair.extractPublicKey()).bytes;
      final reader = RawShareByteReader(iterator);
      socket.add(<int>[...ftv2Magic, ftv2ModeSas, ...pubBytes]);
      await socket.flush().timeout(lanShareFlushTimeout);

      final deadline =
          DateTime.now().add(SubscriptionConstants.tvShareReadTimeout);
      final serverPub = await reader.readExact(32, deadline);
      if (serverPub == null) throw const SocketException('Handshake timeout');
      final derived = await LanSasHandshake.derive(
        localKeyPair: keyPair,
        remotePublicKeyBytes: serverPub,
      );
      await writeEncryptedShareJson(
        socket,
        SecretKey(derived.keys.clientToServerKey),
        <String, dynamic>{
          't': 'peer_meta',
          'name': sanitizeShareLabel(localName, maxRunes: 32),
          'kind': DeviceRoleInfo.wireCode(localKind),
        },
        aad: buildShareFrameAad(mode: ftv2ModeSas, direction: 'c2s', seq: 0),
      );
      final confirmCompleter = Completer<bool>();
      final session = EncryptedShareSession._(
        socket: socket,
        iterator: iterator,
        mode: ftv2ModeSas,
        sendDirection: 'c2s',
        recvDirection: 's2c',
        initialSendSeq: 1,
        initialRecvSeq: 0,
        sendKey: derived.keys.clientToServerKey,
        recvKey: derived.keys.serverToClientKey,
        fingerprintKey: derived.keys.fingerprintKey,
        initialBuffer: reader.takeRemainder(),
        sasRequired: true,
        sasTimeout: sasTimeout,
        confirmCompleter: confirmCompleter,
      );
      return (
        session: session,
        sasCode: derived.sasCode,
        remoteConfirmed: confirmCompleter.future,
      );
    } catch (_) {
      await iterator.cancel().catchError((_) {});
      socket.destroy();
      rethrow;
    }
  }

  /// Сервер: принимает QR-сессию только после проверки первого зашифрованного кадра.
  static Future<EncryptedShareSession?> acceptQr({
    required Socket socket,
    required StreamIterator<Uint8List> iterator,
    required Uint8List key,
    required Uint8List remainder,
    DateTime? deadline,
  }) async {
    final keys = await LanSasHandshake.deriveFromSharedKey(key);
    final reader = RawShareByteReader(iterator, remainder);
    final effectiveDeadline = deadline ??
        DateTime.now().add(SubscriptionConstants.tvShareReadTimeout);
    final firstJson = await readEncryptedShareJson(
      reader,
      SecretKey(keys.clientToServerKey),
      effectiveDeadline,
      aad: buildShareFrameAad(mode: ftv2ModeQr, direction: 'c2s', seq: 0),
    );
    if (firstJson == null) return null;
    final firstMessage = ShareSessionMessage.tryFromJson(firstJson);
    if (firstMessage is! ShareHelloMessage) return null;
    return EncryptedShareSession._(
      socket: socket,
      iterator: iterator,
      mode: ftv2ModeQr,
      sendDirection: 's2c',
      recvDirection: 'c2s',
      initialSendSeq: 0,
      initialRecvSeq: 1,
      sendKey: keys.serverToClientKey,
      recvKey: keys.clientToServerKey,
      fingerprintKey: keys.fingerprintKey,
      initialBuffer: reader.takeRemainder(),
      sasRequired: false,
      firstMessage: firstMessage,
    );
  }

  /// Сервер: завершает `X25519`-рукопожатие и ждёт взаимного подтверждения кода.
  static Future<
      ({
        EncryptedShareSession session,
        String sasCode,
        String peerName,
        ShareDeviceKind peerKind,
        Future<bool> remoteConfirmed,
      })?> acceptSas({
    required Socket socket,
    required StreamIterator<Uint8List> iterator,
    required Uint8List initialAfterHeader,
    Duration sasTimeout = SubscriptionConstants.tvShareSasTimeout,
    DateTime? deadline,
  }) async {
    final reader = RawShareByteReader(iterator, initialAfterHeader);
    final effectiveDeadline = deadline ??
        DateTime.now().add(SubscriptionConstants.tvShareReadTimeout);
    final clientPub = await reader.readExact(32, effectiveDeadline);
    if (clientPub == null) return null;

    final keyPair = await LanSasHandshake.newKeyPair();
    final serverPub = (await keyPair.extractPublicKey()).bytes;
    final derived = await LanSasHandshake.derive(
      localKeyPair: keyPair,
      remotePublicKeyBytes: clientPub,
    );
    socket.add(serverPub);
    await socket.flush().timeout(lanShareFlushTimeout);

    final meta = await readEncryptedShareJson(
      reader,
      SecretKey(derived.keys.clientToServerKey),
      effectiveDeadline,
      aad: buildShareFrameAad(mode: ftv2ModeSas, direction: 'c2s', seq: 0),
    );
    if (meta == null || meta['t'] != 'peer_meta') return null;

    final peerName = meta['name'] is String
        ? sanitizeShareLabel(meta['name'] as String, maxRunes: 32)
        : '';
    final peerKind = DeviceRoleInfo.parseKind(
      meta['kind'] is String ? meta['kind'] as String : null,
    );
    final confirmCompleter = Completer<bool>();
    final session = EncryptedShareSession._(
      socket: socket,
      iterator: iterator,
      mode: ftv2ModeSas,
      sendDirection: 's2c',
      recvDirection: 'c2s',
      initialSendSeq: 0,
      initialRecvSeq: 1,
      sendKey: derived.keys.serverToClientKey,
      recvKey: derived.keys.clientToServerKey,
      fingerprintKey: derived.keys.fingerprintKey,
      initialBuffer: reader.takeRemainder(),
      sasRequired: true,
      sasTimeout: sasTimeout,
      confirmCompleter: confirmCompleter,
    );
    return (
      session: session,
      sasCode: derived.sasCode,
      peerName: peerName,
      peerKind: peerKind,
      remoteConfirmed: confirmCompleter.future,
    );
  }

  /// Отправляет зашифрованное подтверждение 4-значного кода.
  Future<void> sendSasDecision({required bool accepted}) async {
    if (_closed) return;
    if (accepted) {
      _localSasApproved = true;
      if (isMutuallyConfirmed) _cancelSasTimer();
    }
    await _enqueueWrite(<String, dynamic>{
      't': 'sas_confirm',
      'ok': accepted,
    });
    if (!accepted) await close();
  }

  /// Отправляет зашифрованное сообщение живой сессии (строго после подтверждения SAS).
  Future<void> send(ShareSessionMessage message) async {
    if (_closed) return;
    if (_sasRequired && !isMutuallyConfirmed) {
      throw StateError('SAS confirmation is not complete');
    }
    await _enqueueWrite(message.toJson());
  }

  Future<void> _enqueueWrite(Map<String, dynamic> payload) {
    final next = _writeTail.then((_) async {
      if (_closed) return;
      final seq = _sendSeq++;
      await writeEncryptedShareJson(
        _socket,
        _sendKey,
        payload,
        aad: buildShareFrameAad(
          mode: _mode,
          direction: _sendDirection,
          seq: seq,
        ),
      );
    });
    _writeTail = next.catchError((_) {});
    return next;
  }

  void _pumpIncoming() {
    unawaited(() async {
      try {
        while (!_closed) {
          final frame = _tryPopFrame();
          if (frame != null) {
            final seq = _recvSeq++;
            final decoded = await decryptShareJson(
              frame,
              _recvKey,
              aad: buildShareFrameAad(
                mode: _mode,
                direction: _recvDirection,
                seq: seq,
              ),
            );
            if (decoded == null) break;
            if (decoded['t'] == 'sas_confirm') {
              // Повторный `sas_confirm` недопустим (защита от сброса состояния).
              if (!_sasRequired || _remoteSasReceived) break;
              _remoteSasReceived = true;
              final ok = decoded['ok'] == true;
              _remoteSasApproved = ok;
              if (isMutuallyConfirmed) _cancelSasTimer();
              if (_remoteConfirmCompleter != null &&
                  !_remoteConfirmCompleter.isCompleted) {
                _remoteConfirmCompleter.complete(ok);
              }
              if (!ok) break;
              continue;
            }
            if (_sasRequired && !isMutuallyConfirmed) break;
            final message = ShareSessionMessage.tryFromJson(decoded);
            if (message == null) continue;
            if (message is ShareCloseMessage) break;
            if (!_incoming.isClosed) _incoming.add(message);
            continue;
          }
          final hasNext = await _iterator
              .moveNext()
              .timeout(SubscriptionConstants.tvShareSessionIdleTimeout);
          if (!hasNext) break;
          if (_buffer.length + _iterator.current.length >
              maxBufferedShareBytes) {
            break;
          }
          _buffer.add(_iterator.current);
        }
      } catch (_) {
        // Обрыв, повтор кадра или таймаут завершают сессию без утечки данных.
      } finally {
        if (_remoteConfirmCompleter != null &&
            !_remoteConfirmCompleter.isCompleted) {
          _remoteConfirmCompleter.complete(false);
        }
        await close();
      }
    }());
  }

  Uint8List? _tryPopFrame() {
    if (_buffer.length < 4) return null;
    final len = _buffer.peekUint32BigEndian();
    if (len <=
            TvShareProtocol.nonceLengthBytes + TvShareProtocol.macLengthBytes ||
        len > TvShareProtocol.maxFrameBytes) {
      throw const FormatException('Invalid frame length');
    }
    if (_buffer.length < 4 + len) return null;
    _buffer.takeExact(4);
    return _buffer.takeExact(len);
  }

  void _cancelSasTimer() {
    _sasTimer?.cancel();
    _sasTimer = null;
  }

  /// Закрывает сокет и поток сообщений без ожидания зависшего буфера.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _cancelSasTimer();
    if (_remoteConfirmCompleter != null &&
        !_remoteConfirmCompleter.isCompleted) {
      _remoteConfirmCompleter.complete(false);
    }
    try {
      await _iterator.cancel().timeout(const Duration(seconds: 1));
    } catch (_) {}
    _socket.destroy();
    // Не ждём close() на одноподписочном StreamController: без слушателя в Dart
    // его Future не завершается (например, при отмене ещё на экране кода SAS).
    if (!_incoming.isClosed) unawaited(_incoming.close());
  }
}
