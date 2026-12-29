/// Лёгкий TLS ClientHello-зонд для выявления DPI-блокировок по SNI/IP.
///
/// Отправляет валидный TLS 1.3 / 1.2 ClientHello (включая `legacy_session_id`
/// и эфемерный X25519 `key_share` по RFC 8446 §4.1.2) без пользовательских
/// данных и без отключения проверки сертификатов: достаточно увидеть заголовок
/// TLS-ответа (`0x16 0x03`), чтобы отличить живой узел от сброса на ТСПУ.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../connection/models/server_node.dart' show ProtocolType;
import '../../subscription/models/node_protocol.dart';
import '../../subscription/models/subscription_node.dart';

/// Один TCP-кандидат узла для проверки доступности и TLS-рукопожатия.
class ServerProbeTarget {
  /// Создаёт цель зонда.
  const ServerProbeTarget({
    required this.host,
    required this.port,
    required this.isTls,
    this.sni,
  });

  /// Нормализованный домен или IP входного узла (без квадратных скобок IPv6).
  final String host;

  /// TCP-порт узла.
  final int port;

  /// Ожидается ли TLS-рукопожатие (Reality, Trojan, AnyTLS, Naive и т.п.).
  final bool isTls;

  /// ASCII-имя сервера для TLS SNI (null — IP-литерал или не задан).
  final String? sni;
}

/// Инъектируемый TLS ClientHello-зонд (возвращает RTT до ответа сервера или null).
typedef TlsHelloProbe = Future<Duration?> Function(
  String host,
  int port,
  String? sni,
  Duration timeout,
);

/// Убирает пробелы, квадратные скобки вокруг IPv6 и завершающую точку домена.
String normalizeProbeHost(String raw) {
  var value = raw.trim();
  if (value.startsWith('[') && value.endsWith(']') && value.length > 2) {
    value = value.substring(1, value.length - 1);
  }
  while (value.endsWith('.')) {
    value = value.substring(0, value.length - 1);
  }
  return value.trim();
}

/// Извлекает уникальные TCP-цели узла (в порядке приоритета) с флагом TLS и SNI.
List<ServerProbeTarget> extractServerProbeTargets(SubscriptionNode node) {
  final fallbackHost = _nonEmptyHost(node.primaryAddress);
  final tcp = node.protocols
      .where((p) => p.protocolType?.isTcp == true)
      .toList()
    ..sort((a, b) => a.priority.compareTo(b.priority));
  final seen = <String>{};
  final result = <ServerProbeTarget>[];

  void addTarget(NodeProtocol protocol, String rawHost, int port) {
    final host = _nonEmptyHost(rawHost);
    if (host == null || port < 1 || port > 65535) return;
    final isTls = isTlsNodeProtocol(protocol);
    final sni = isTls ? extractProtocolSni(protocol, fallbackHost: host) : null;
    final key = '${host.toLowerCase()}:$port:$isTls:${sni ?? ''}';
    if (!seen.add(key)) return;
    result.add(
      ServerProbeTarget(host: host, port: port, isTls: isTls, sni: sni),
    );
  }

  if (node.entries.isNotEmpty) {
    for (final entry in node.entries) {
      for (final protocol in tcp) {
        final host = _nonEmptyHost(protocol.address) ?? entry.address;
        final port = entry.portFor(protocol.type) ?? protocol.port;
        addTarget(protocol, host, port);
      }
    }
    return result;
  }

  for (final protocol in tcp) {
    final host = _nonEmptyHost(protocol.address) ?? fallbackHost;
    if (host == null) continue;
    addTarget(protocol, host, protocol.port);
  }
  return result;
}

/// Определяет, использует ли TCP-протокол узла TLS/Reality.
bool isTlsNodeProtocol(NodeProtocol protocol) {
  final type = protocol.protocolType;
  if (type == null) return false;
  if (type == ProtocolType.vlessReality ||
      type == ProtocolType.trojan ||
      type == ProtocolType.anytls ||
      type == ProtocolType.naive ||
      type == ProtocolType.shadowTls ||
      type == ProtocolType.trusttunnel ||
      type == ProtocolType.masque) {
    return true;
  }
  final creds = protocol.credentials;
  final tlsFlag = creds['tls_enabled'];
  if (tlsFlag == false || tlsFlag == 'false' || tlsFlag == 0) return false;
  final security = creds['security']?.toString().trim().toLowerCase();
  if (security == 'none' || security == 'plain') return false;
  if (tlsFlag == true || tlsFlag == 'true' || tlsFlag == 1) return true;
  if (security == 'tls' || security == 'reality') return true;
  if (type == ProtocolType.vless && protocol.port == 443) return true;
  return _nonEmpty(creds['sni']?.toString()) != null ||
      _nonEmpty(creds['tls_sni']?.toString()) != null ||
      _nonEmpty(creds['server_name']?.toString()) != null;
}

/// Достаёт ASCII-SNI из протокола (не использует IP и не-ASCII строки).
String? extractProtocolSni(
  NodeProtocol protocol, {
  required String fallbackHost,
}) {
  final candidates = [
    protocol.reality['server_name']?.toString(),
    protocol.credentials['tls_sni']?.toString(),
    protocol.credentials['sni']?.toString(),
    protocol.credentials['server_name']?.toString(),
    fallbackHost,
  ];
  for (final raw in candidates) {
    final host = _cleanAsciiSni(raw);
    if (host != null) return host;
  }
  return null;
}

String? _cleanAsciiSni(String? raw) {
  final normalized = _nonEmptyHost(raw);
  if (normalized == null || normalized.length > 253) return null;
  if (InternetAddress.tryParse(normalized) != null) return null;
  // По RFC 6066 SNI должен быть ASCII DNS-именем без управляющих символов.
  final isAsciiHost = RegExp(r'^[A-Za-z0-9.\-_]+$').hasMatch(normalized);
  return isAsciiHost ? normalized : null;
}

String? _nonEmptyHost(String? raw) {
  if (raw == null) return null;
  final normalized = normalizeProbeHost(raw);
  return normalized.isEmpty ? null : normalized;
}

String? _nonEmpty(String? raw) {
  final trimmed = raw?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

/// Валидный TLS 1.3 / 1.2 ClientHello без передачи пользовательских данных.
///
/// Возвращает RTT до получения заголовка TLS-ответа (`0x16 0x03`), либо
/// `null` при сбросе/таймауте/блокировке DPI.
Future<Duration?> defaultTlsHelloProbe(
  String host,
  int port,
  String? sni,
  Duration timeout,
) async {
  final cleanHost = normalizeProbeHost(host);
  if (cleanHost.isEmpty || timeout <= Duration.zero) return null;
  final stopwatch = Stopwatch()..start();
  Socket? socket;
  try {
    final keyPair = await X25519().newKeyPair();
    final pubKey = await keyPair.extractPublicKey();
    final remainingBeforeConnect = timeout - stopwatch.elapsed;
    if (remainingBeforeConnect <= Duration.zero) return null;
    socket = await Socket.connect(
      cleanHost,
      port,
      timeout: remainingBeforeConnect,
    );
    final remainingBeforeSend = timeout - stopwatch.elapsed;
    if (remainingBeforeSend <= Duration.zero) return null;
    socket.add(
      buildMinimalTlsClientHello(
        sni: sni,
        x25519PublicKey: Uint8List.fromList(pubKey.bytes),
      ),
    );
    await socket.flush().timeout(remainingBeforeSend);
    final header =
        await _readFirstTwoBytes(socket, timeout - stopwatch.elapsed);
    if (header == null) return null;
    // Запись TLS Handshake (0x16) с версией SSL/TLS 3.x (0x03).
    if (header[0] == 0x16 && header[1] == 0x03) {
      return stopwatch.elapsed;
    }
    return null;
  } catch (_) {
    return null;
  } finally {
    try {
      socket?.destroy();
    } catch (_) {}
  }
}

Future<List<int>?> _readFirstTwoBytes(Socket socket, Duration timeout) async {
  if (timeout <= Duration.zero) return null;
  final collected = <int>[];
  final completer = Completer<List<int>?>();
  late final StreamSubscription<Uint8List> sub;
  sub = socket.listen(
    (chunk) {
      for (final byte in chunk) {
        collected.add(byte);
        if (collected.length == 2) {
          if (!completer.isCompleted) completer.complete(collected);
          unawaited(sub.cancel());
          return;
        }
      }
    },
    onError: (_) {
      if (!completer.isCompleted) completer.complete(null);
    },
    onDone: () {
      if (!completer.isCompleted) completer.complete(null);
    },
    cancelOnError: true,
  );
  try {
    return await completer.future.timeout(timeout, onTimeout: () => null);
  } finally {
    unawaited(sub.cancel());
  }
}

/// Собирает валидный бинарный TLS ClientHello с SNI, `session_id` и X25519 `key_share`.
Uint8List buildMinimalTlsClientHello({
  String? sni,
  Uint8List? x25519PublicKey,
}) {
  final rng = Random.secure();
  final randomBytes = Uint8List.fromList(
    List<int>.generate(32, (_) => rng.nextInt(256)),
  );
  final sessionId = Uint8List.fromList(
    List<int>.generate(32, (_) => rng.nextInt(256)),
  );
  final extensions = BytesBuilder(copy: false);

  final cleanSni = _cleanAsciiSni(sni);
  if (cleanSni != null) {
    final hostBytes = ascii.encode(cleanSni);
    final listLen = hostBytes.length + 3;
    final extLen = listLen + 2;
    extensions
      ..add(const [0x00, 0x00]) // server_name
      ..add([extLen >> 8, extLen & 0xff])
      ..add([listLen >> 8, listLen & 0xff])
      ..add(const [0x00]) // host_name
      ..add([hostBytes.length >> 8, hostBytes.length & 0xff])
      ..add(hostBytes);
  }

  // supported_groups: x25519 (0x001d), secp256r1 (0x0017)
  extensions.add(const [
    0x00,
    0x0a,
    0x00,
    0x06,
    0x00,
    0x04,
    0x00,
    0x1d,
    0x00,
    0x17,
  ]);
  // ec_point_formats: uncompressed
  extensions.add(const [0x00, 0x0b, 0x00, 0x02, 0x01, 0x00]);
  // signature_algorithms
  extensions.add(const [
    0x00, 0x0d, 0x00, 0x0e, 0x00, 0x0c,
    0x04, 0x03, // ecdsa_secp256r1_sha256
    0x08, 0x04, // rsa_pss_rsae_sha256
    0x04, 0x01, // rsa_pkcs1_sha256
    0x05, 0x03, // ecdsa_secp384r1_sha384
    0x08, 0x05, // rsa_pss_rsae_sha384
    0x05, 0x01, // rsa_pkcs1_sha384
  ]);
  // supported_versions: TLS 1.3 (0x0304), TLS 1.2 (0x0303)
  extensions.add(const [0x00, 0x2b, 0x00, 0x05, 0x04, 0x03, 0x04, 0x03, 0x03]);
  // key_share (RFC 8446 §4.2.8): x25519 (0x001d) длиной 32 байта.
  final keyBytes = (x25519PublicKey != null && x25519PublicKey.length == 32)
      ? x25519PublicKey
      : _fallbackX25519Key(rng);
  extensions
    ..add(const [
      0x00, 0x33, // key_share
      0x00, 0x26, // ext len = 38
      0x00, 0x24, // client_shares len = 36
      0x00, 0x1d, // x25519
      0x00, 0x20, // key_exchange len = 32
    ])
    ..add(keyBytes);
  // ALPN: h2, http/1.1
  extensions.add(const [
    0x00,
    0x10,
    0x00,
    0x0e,
    0x00,
    0x0c,
    0x02,
    0x68,
    0x32,
    0x08,
    0x68,
    0x74,
    0x74,
    0x70,
    0x2f,
    0x31,
    0x2e,
    0x31,
  ]);

  final extBytes = extensions.toBytes();
  const cipherSuites = <int>[
    0x13, 0x01, // TLS_AES_128_GCM_SHA256
    0x13, 0x02, // TLS_AES_256_GCM_SHA384
    0x13, 0x03, // TLS_CHACHA20_POLY1305_SHA256
    0xc0, 0x2b, // TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256
    0xc0, 0x2f, // TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256
    0xcc, 0xa9, // TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305_SHA256
    0xcc, 0xa8, // TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305_SHA256
  ];

  final body = BytesBuilder(copy: false)
    ..add(const [0x03, 0x03]) // legacy_version TLS 1.2
    ..add(randomBytes)
    ..add(const [0x20]) // legacy_session_id len = 32 (TLS 1.3 middlebox compat)
    ..add(sessionId)
    ..add([cipherSuites.length >> 8, cipherSuites.length & 0xff])
    ..add(cipherSuites)
    ..add(const [0x01, 0x00]) // compression_methods: null
    ..add([extBytes.length >> 8, extBytes.length & 0xff])
    ..add(extBytes);

  final bodyBytes = body.toBytes();
  final handshakeLen = bodyBytes.length;
  final handshake = BytesBuilder(copy: false)
    ..add(const [0x01]) // ClientHello
    ..add([
      (handshakeLen >> 16) & 0xff,
      (handshakeLen >> 8) & 0xff,
      handshakeLen & 0xff,
    ])
    ..add(bodyBytes);

  final handshakeBytes = handshake.toBytes();
  final recordLen = handshakeBytes.length;
  return (BytesBuilder(copy: false)
        ..add(const [0x16, 0x03, 0x01]) // Handshake, legacy record TLS 1.0
        ..add([recordLen >> 8, recordLen & 0xff])
        ..add(handshakeBytes))
      .toBytes();
}

Uint8List _fallbackX25519Key(Random rng) {
  final bytes = Uint8List.fromList(
    List<int>.generate(32, (_) => rng.nextInt(256)),
  );
  // RFC 7748 clamping: гарантирует корректный формат ключа без нулевого элемента.
  bytes[0] &= 248;
  bytes[31] = (bytes[31] & 127) | 64;
  return bytes;
}
