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
import '../models/share_models.dart';
import 'lan_ipv4_selector.dart';
import 'subscription_url_policy.dart';
import 'vpn_subscription_url.dart';

/// Данные подключения к локальному устройству Fetu из QR-кода.
class TvShareEndpoint {
  /// Создаёт точку подключения.
  const TvShareEndpoint({
    required this.host,
    required this.port,
    required this.key,
    this.hosts = const <String>[],
    this.version = 1,
    this.mode = ShareQrMode.push,
    this.deviceName = '',
    this.deviceKind = ShareDeviceKind.tv,
  });

  /// Основной локальный IPv4-адрес устройства.
  final String host;

  /// Все локальные IPv4-адреса устройства (для быстрого автоподбора рабочего).
  final List<String> hosts;

  /// Порт открытого приёмника/раздатчика.
  final int port;

  /// Одноразовый 32-байтный ключ AES-256-GCM.
  final Uint8List key;

  /// Версия QR-формата (`1` — одиночная ссылка, `2` — живая сессия).
  final int version;

  /// Режим QR: `push` (принимает ссылки) или `pull` (раздаёт выбранные).
  final ShareQrMode mode;

  /// Короткое имя устройства, показавшего QR.
  final String deviceName;

  /// Тип устройства, показавшего QR.
  final ShareDeviceKind deviceKind;

  /// Упорядоченный список уникальных IPv4-кандидатов с основным адресом первым.
  List<String> get candidateHosts {
    final result = <String>[];
    final seen = <String>{};
    for (final raw in [host, ...hosts]) {
      final clean = raw.trim();
      final addr = InternetAddress.tryParse(clean);
      if (addr != null &&
          addr.type == InternetAddressType.IPv4 &&
          seen.add(clean)) {
        result.add(clean);
      }
      if (result.length >= SubscriptionConstants.tvShareMaxHosts) break;
    }
    return result;
  }

  /// Кодирует точку подключения в компактный deep-link URI (`fetu://tv?...`).
  ///
  /// Совместим со старыми сканерами v1: обязательные `h`, `p`, `k` сохраняются.
  String toUriString() {
    final extras = candidateHosts.where((h) => h != host).toList();
    final safeName = sanitizeShareLabel(deviceName, maxRunes: 32);
    return Uri(
      scheme: TvShareProtocol.scheme,
      host: TvShareProtocol.host,
      queryParameters: <String, String>{
        'h': host,
        'p': port.toString(),
        'k': encodedKey,
        if (version >= 2) 'v': version.toString(),
        if (extras.isNotEmpty) 'hs': extras.join(','),
        if (mode == ShareQrMode.pull) 'm': 'pull',
        if (safeName.isNotEmpty) 'n': safeName,
        if (version >= 2) 'd': DeviceRoleInfo.wireCode(deviceKind),
      },
    ).toString();
  }

  /// Адрес для показа пользователю в формате `host:port`.
  String get displayAddress => '$host:$port';

  /// Показывает все адреса цели (если в `hs` есть запасные/внешние IP).
  String get allHostsDisplay {
    final all = candidateHosts;
    if (all.isEmpty) return displayAddress;
    if (all.length == 1) return '${all.first}:$port';
    return '${all.join(', ')}:$port';
  }

  /// Список не-RFC1918 адресов (включая loopback, link-local и внешние IP).
  List<String> get nonPrivateHosts =>
      candidateHosts.where((ip) => !isPrivateIpv4(ip)).toList(growable: false);

  /// Относятся ли ВСЕ адреса к частной домашней сети RFC1918.
  ///
  /// Внешний, loopback (`127/8`) или link-local (`169.254/16`) адрес в
  /// `fetu://tv` — признак подмены: UI блокирует автоотправку до подтверждения.
  bool get isPrivateNetwork =>
      candidateHosts.isNotEmpty && candidateHosts.every(isPrivateIpv4);

  /// Строгая проверка частной домашней сети RFC1918 (`10/8`, `172.16/12`, `192.168/16`).
  static bool isPrivateIpv4(String ip) => isRfc1918Ipv4(ip);

  /// Одноразовый ключ в компактном Base64Url без `=`.
  String get encodedKey => base64UrlEncode(key).replaceAll('=', '');

  /// Разбирает QR-код Fetu v1/v2. Старый HTTP-адрес читается как данные QR
  /// для зашифрованного обмена со старым приёмником.
  static TvShareEndpoint? tryParse(String raw) {
    try {
      final uri = Uri.parse(VpnSubscriptionUrl.sanitizeUrl(raw));
      if (uri.authority.contains('@')) return null;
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
          !_isUsableEndpointIpv4(host) ||
          port == null ||
          port < 1 ||
          port > 65535 ||
          keyRaw.isEmpty) {
        return null;
      }
      final key = VpnSubscriptionUrl.decodeBase64(keyRaw);
      if (key.length != TvShareProtocol.keyLengthBytes) return null;
      final extraHosts = <String>[host];
      final hsRaw = uri.queryParameters['hs']?.trim() ?? '';
      if (hsRaw.isNotEmpty) {
        for (final piece in hsRaw.split(',')) {
          final candidate = piece.trim();
          final parsed = InternetAddress.tryParse(candidate);
          if (parsed != null &&
              parsed.type == InternetAddressType.IPv4 &&
              _isUsableEndpointIpv4(candidate) &&
              !extraHosts.contains(candidate)) {
            extraHosts.add(candidate);
          }
          if (extraHosts.length >= SubscriptionConstants.tvShareMaxHosts) break;
        }
      }
      final parsedVersion = int.tryParse(uri.queryParameters['v'] ?? '') ?? 1;
      final mode = uri.queryParameters['m'] == 'pull'
          ? ShareQrMode.pull
          : ShareQrMode.push;
      final name = sanitizeShareLabel(
        uri.queryParameters['n'] ?? '',
        maxRunes: 32,
      );
      final rawKind = uri.queryParameters['d'];
      final kind = (rawKind == null || rawKind.isEmpty)
          ? ShareDeviceKind.tv
          : DeviceRoleInfo.parseKind(rawKind);
      return TvShareEndpoint(
        host: host,
        hosts: extraHosts,
        port: port,
        key: key,
        version: parsedVersion >= 2 ? parsedVersion : 1,
        mode: mode,
        deviceName: name,
        deviceKind: kind,
      );
    } on FormatException {
      return null;
    } on VpnSubscriptionUrlException {
      return null;
    }
  }
}

bool _isUsableEndpointIpv4(String ip) {
  if (!isCanonicalIpv4(ip)) return false;
  final first = int.parse(ip.substring(0, ip.indexOf('.')));
  // Отклоняем `0.0.0.0/8` и multicast/reserved `224.0.0.0+`.
  return first > 0 && first < 224;
}

/// Упаковка, шифрование и проверка кадров протокола передачи на ТВ.
abstract final class TvShareProtocol {
  /// Схема URI телевизионного QR-кода.
  static const String scheme = 'fetu';

  /// Хост URI телевизионного QR-кода.
  static const String host = 'tv';

  /// Путь в старых QR-кодах, поддерживаемых сканером Fetu.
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
