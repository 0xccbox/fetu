/// Локальный приёмник и отправитель подписки на телевизор по Wi-Fi.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../../../core/constants/subscription_constants.dart';
import 'tv_share_protocol.dart';

/// Причина сбоя локального обмена между телефоном и телевизором.
enum TvShareErrorKind {
  /// На устройстве нет локального Wi-Fi/LAN-адреса.
  noLocalNetwork,

  /// Не удалось подключиться к телевизору по локальному адресу.
  unreachable,

  /// Телевизор отклонил переданный кадр.
  rejected,
}

/// Ошибка обмена подпиской между телефоном и ТВ.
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

/// Приёмник на стороне телевизора: поднимает одноразовый сокет и ждёт ссылку.
class TvShareReceiver {
  TvShareReceiver._({
    required ServerSocket server,
    required this.endpoint,
  }) : _server = server {
    _listen();
  }

  final ServerSocket _server;
  final Completer<String> _received = Completer<String>();
  bool _closed = false;

  /// Точка подключения, которая кодируется в QR на экране телевизора.
  final TvShareEndpoint endpoint;

  /// Строка для QR-кода.
  String get qrPayload => endpoint.toUriString();

  /// Ожидает получения валидной ссылки подписки от телефона.
  Future<String> waitForUrl() => _received.future;

  /// Запускает приёмник на свободном порту локального интерфейса.
  ///
  /// Throws: [TvShareException] с [TvShareErrorKind.noLocalNetwork], если у
  /// устройства нет доступного локального IPv4-адреса (Wi-Fi/Ethernet).
  static Future<TvShareReceiver> start({
    LanIpv4Resolver? resolveIp,
    InternetAddress? bindAddress,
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
    );
  }

  /// Выбирает лучший локальный IPv4-адрес устройства (приоритет RFC1918 LAN).
  static Future<String?> findLanIpv4() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
      includeLinkLocal: false,
    );
    String? fallback;
    for (final iface in interfaces) {
      for (final addr in iface.addresses) {
        final ip = addr.address;
        if (_isPrivateLanIpv4(ip)) return ip;
        fallback ??= ip;
      }
    }
    return fallback;
  }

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
    try {
      final payload = await _readFramedPayload(socket).timeout(
        SubscriptionConstants.tvShareReadTimeout,
      );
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
      if (!_received.isCompleted) {
        _received.complete(url);
      }
      await close();
    } catch (_) {
      // Игнорируем случайные/битые подключения в локальной сети.
    } finally {
      try {
        await socket.close();
      } catch (_) {}
    }
  }

  static Future<Uint8List?> _readFramedPayload(Socket socket) async {
    final buffer = BytesBuilder(copy: false);
    int? expectedLength;
    await for (final chunk in socket) {
      buffer.add(chunk);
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
    }
    return null;
  }

  static Future<void> _sendAck(Socket socket, {required bool accepted}) async {
    socket.add([
      accepted ? TvShareProtocol.ackAccepted : TvShareProtocol.ackRejected,
    ]);
    await socket.flush();
  }

  /// Останавливает приёмник и закрывает сокет.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _server.close();
  }
}

/// Отправитель ссылки подписки с телефона на телевизор.
abstract final class TvShareSender {
  /// Зашифровывает [subscriptionUrl] и отправляет его в приёмник [endpoint].
  ///
  /// Throws: [TvShareException] если ТВ недоступен или отклонил кадр.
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
