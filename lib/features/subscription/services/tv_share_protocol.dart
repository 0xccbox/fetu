/// Криптографический протокол передачи ссылки подписки на ТВ по локальной сети.
///
/// Формат QR-кода: `fetu://tv?h=<ipv4>&p=<port>&k=<base64url_key_32>`.
/// Содержимое шифруется одноразовым ключом (AES-256-GCM) прямо поверх TCP:
/// - не требует cleartext HTTP (соблюдается `usesCleartextTraffic="false"`),
/// - не требует самоподписанного X.509 сертификата,
/// - защищает ссылку подписки от перехвата и подмены в общей Wi-Fi сети.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../../core/constants/subscription_constants.dart';
import 'subscription_url_policy.dart';
import 'vpn_subscription_url.dart';

/// Данные подключения к локальному приёмнику телевизора из QR-кода.
class TvShareEndpoint {
  /// Создаёт точку подключения.
  const TvShareEndpoint({
    required this.host,
    required this.port,
    required this.key,
  });

  /// Локальный IPv4-адрес телевизора в домашней сети.
  final String host;

  /// Порт открытого приёмника на телевизоре.
  final int port;

  /// Одноразовый 32-байтный ключ AES-256-GCM.
  final Uint8List key;

  /// Кодирует точку подключения в компактный deep-link URI (`fetu://tv?...`).
  String toUriString() => Uri(
        scheme: TvShareProtocol.scheme,
        host: TvShareProtocol.host,
        queryParameters: {
          'h': host,
          'p': port.toString(),
          'k': encodedKey,
        },
      ).toString();

  /// Кодирует точку подключения в универсальный локальный URL для камеры и браузера.
  String toWebUriString() => Uri(
        scheme: 'http',
        host: host,
        port: port,
        path: TvShareProtocol.webPath,
        queryParameters: {'k': encodedKey},
      ).toString();

  /// Адрес для показа пользователю в формате `host:port`.
  String get displayAddress => '$host:$port';

  /// Относится ли [host] к частной/локальной сети (RFC1918, link-local, loopback).
  ///
  /// Публичный адрес в `fetu://tv` — признак попытки увести подписку на чужой
  /// хост (аудит H-4): UI предупреждает об этом перед отправкой.
  bool get isPrivateNetwork {
    final parts = host.split('.').map(int.tryParse).toList();
    if (parts.length != 4 || parts.any((p) => p == null)) return false;
    final a = parts[0]!;
    final b = parts[1]!;
    return a == 10 ||
        a == 127 ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168) ||
        (a == 169 && b == 254);
  }

  /// Одноразовый ключ в компактном Base64Url без `=`.
  String get encodedKey => base64UrlEncode(key).replaceAll('=', '');

  /// Проверяет, совпадает ли [rawKey] с ключом приёмника (constant-time).
  bool matchesKey(String? rawKey) {
    if (rawKey == null || rawKey.trim().isEmpty) return false;
    try {
      final decoded = VpnSubscriptionUrl.decodeBase64(rawKey.trim());
      if (decoded.length != key.length) return false;
      var diff = 0;
      for (var i = 0; i < key.length; i++) {
        diff |= decoded[i] ^ key[i];
      }
      return diff == 0;
    } on VpnSubscriptionUrlException {
      return false;
    }
  }

  /// Разбирает QR-строку или deep link (`fetu://tv?...` либо `http://<ip>:<port>/tv?k=...`).
  static TvShareEndpoint? tryParse(String raw) {
    final uri = Uri.tryParse(VpnSubscriptionUrl.sanitizeUrl(raw));
    if (uri == null) return null;
    final scheme = uri.scheme.toLowerCase();
    final String host;
    final int? port;
    if (scheme == TvShareProtocol.scheme &&
        uri.host.toLowerCase() == TvShareProtocol.host) {
      host = uri.queryParameters['h']?.trim() ?? '';
      port = int.tryParse(uri.queryParameters['p'] ?? '');
    } else if (scheme == 'http' &&
        uri.hasPort &&
        (uri.path == TvShareProtocol.webPath ||
            uri.path == '${TvShareProtocol.webPath}/')) {
      host = uri.host.trim();
      port = uri.port;
    } else {
      return null;
    }
    final keyRaw = uri.queryParameters['k']?.trim() ?? '';
    final addr = InternetAddress.tryParse(host);
    if (addr == null ||
        addr.type != InternetAddressType.IPv4 ||
        port == null ||
        port < 1 ||
        port > 65535 ||
        keyRaw.isEmpty) {
      return null;
    }
    try {
      final key = VpnSubscriptionUrl.decodeBase64(keyRaw);
      if (key.length != TvShareProtocol.keyLengthBytes) return null;
      return TvShareEndpoint(host: host, port: port, key: key);
    } on VpnSubscriptionUrlException {
      return null;
    }
  }
}

/// Упаковка, шифрование и проверка кадров протокола передачи на ТВ.
abstract final class TvShareProtocol {
  /// Схема URI телевизионного QR-кода.
  static const String scheme = 'fetu';

  /// Хост URI телевизионного QR-кода.
  static const String host = 'tv';

  /// Путь локальной веб-страницы для сканирования обычной камерой телефона.
  static const String webPath = '/tv';

  /// Длина ключа шифрования (AES-256).
  static const int keyLengthBytes = 32;

  /// Длина nonce (96 бит).
  static const int nonceLengthBytes = 12;

  /// Длина тега аутентификации GCM (128 бит).
  static const int macLengthBytes = 16;

  /// Верхний предел одного кадра, чтобы защитить память ТВ от мусора.
  static const int maxFrameBytes = SubscriptionConstants.tvShareMaxFrameBytes;

  /// Однобайтовый ответ сервера: ссылка принята.
  static const int ackAccepted = 0x01;

  /// Однобайтовый ответ сервера: кадр отклонён.
  static const int ackRejected = 0x00;

  static final AesGcm _aesGcm = AesGcm.with256bits();

  /// Шифрует URL подписки и пакует в кадр `[len:4][nonce:12][cipher][mac:16]`.
  static Future<Uint8List> encodeFrame(
    String subscriptionUrl,
    List<int> keyBytes,
  ) async {
    final clean = VpnSubscriptionUrl.sanitizeUrl(subscriptionUrl);
    if (!SubscriptionUrlPolicy.isAllowed(clean)) {
      throw const FormatException('Invalid subscription URL');
    }
    if (keyBytes.length != keyLengthBytes) {
      throw ArgumentError('Key must be $keyLengthBytes bytes');
    }
    final nonce = _aesGcm.newNonce();
    final secretBox = await _aesGcm.encrypt(
      utf8.encode(clean),
      secretKey: SecretKey(keyBytes),
      nonce: nonce,
    );
    final payloadLen =
        nonce.length + secretBox.cipherText.length + secretBox.mac.bytes.length;
    if (payloadLen > maxFrameBytes) {
      throw const FormatException('Subscription URL is too long');
    }
    final out = ByteData(4 + payloadLen);
    out.setUint32(0, payloadLen, Endian.big);
    final bytes = out.buffer.asUint8List();
    var offset = 4;
    bytes.setAll(offset, nonce);
    offset += nonce.length;
    bytes.setAll(offset, secretBox.cipherText);
    offset += secretBox.cipherText.length;
    bytes.setAll(offset, secretBox.mac.bytes);
    return bytes;
  }

  /// Расшифровывает и проверяет полезную нагрузку кадра `[nonce][cipher][mac]`.
  static Future<String?> decodePayload(
    Uint8List payload,
    List<int> keyBytes,
  ) async {
    if (keyBytes.length != keyLengthBytes) return null;
    if (payload.length <= nonceLengthBytes + macLengthBytes ||
        payload.length > maxFrameBytes) {
      return null;
    }
    final nonce = payload.sublist(0, nonceLengthBytes);
    final macStart = payload.length - macLengthBytes;
    final cipherText = payload.sublist(nonceLengthBytes, macStart);
    final macBytes = payload.sublist(macStart);
    try {
      final clear = await _aesGcm.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
        secretKey: SecretKey(keyBytes),
      );
      final clean = VpnSubscriptionUrl.sanitizeUrl(utf8.decode(clear));
      return SubscriptionUrlPolicy.isAllowed(clean) ? clean : null;
    } catch (_) {
      return null;
    }
  }
}
