/// Иммутабельные модели живого обмена и пакетного переноса подписок.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:meta/meta.dart';

import '../../../core/platform/device_role_info.dart';
import '../services/subscription_url_policy.dart';
import '../services/vpn_subscription_url.dart';

export '../../../core/platform/device_role_info.dart'
    show DeviceRoleInfo, ShareDeviceKind, ShareDeviceRole;

/// Удаляет управляющие, невидимые и BiDi-символы и безопасно обрезает по рунам.
String sanitizeShareLabel(String raw, {int maxRunes = 40}) {
  final stripped = raw
      .replaceAll(
        RegExp(
          r'[\u0000-\u001F\u007F-\u009F\u061C\u200B-\u200F\u2028-\u202E\u2060\u2066-\u2069\uFEFF]',
        ),
        '',
      )
      .trim();
  if (stripped.runes.length <= maxRunes) return stripped;
  return String.fromCharCodes(stripped.runes.take(maxRunes)).trim();
}

/// Приводит URL подписки к единому виду для точной сверки дубликатов.
///
/// Приводит схему и домен к нижнему регистру, убирает стандартный порт `:443`,
/// завершающие `/` в пути, `#fragment` и сортирует параметры запроса.
String canonicalSubscriptionUrl(String raw) {
  final sanitized = VpnSubscriptionUrl.sanitizeUrl(raw);
  final uri = Uri.tryParse(sanitized);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return sanitized;
  final scheme = uri.scheme.toLowerCase();
  final host = uri.host.toLowerCase();
  int? port;
  try {
    if (uri.hasPort) {
      final candidate = uri.port;
      final isDefault = (scheme == 'https' && candidate == 443) ||
          (scheme == 'http' && candidate == 80);
      if (!isDefault) port = candidate;
    }
  } on FormatException {
    return sanitized;
  }
  var path = uri.path;
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  String? sortedQuery;
  if (uri.queryParametersAll.isNotEmpty) {
    final entries = <(String, String)>[];
    uri.queryParametersAll.forEach((key, values) {
      for (final value in values) {
        entries.add((key, value));
      }
    });
    entries.sort((a, b) {
      final byKey = a.$1.compareTo(b.$1);
      return byKey != 0 ? byKey : a.$2.compareTo(b.$2);
    });
    sortedQuery = entries
        .map(
          (e) =>
              '${Uri.encodeQueryComponent(e.$1)}=${Uri.encodeQueryComponent(e.$2)}',
        )
        .join('&');
  }
  return Uri(
    scheme: scheme,
    host: host,
    port: port,
    path: path,
    query: sortedQuery,
  ).toString();
}

/// Режим QR-кода передачи `fetu://tv?...`.
enum ShareQrMode {
  /// Приёмник ждёт, пока сканирующее устройство отправит ему подписки.
  push,

  /// Раздающее устройство держит сессию открытой, чтобы сканер сам забрал выбор.
  pull,
}

/// Устройство Fetu, найденное автопоиском в домашней сети.
@immutable
class NearbyShareDevice {
  /// Создаёт запись найденного устройства.
  const NearbyShareDevice({
    required this.sessionId,
    required this.name,
    required this.kind,
    required this.role,
    required this.hosts,
    required this.port,
    required this.lastSeenAt,
  });

  /// Одноразовый идентификатор текущей открытой сессии (не привязан к устройству).
  final String sessionId;

  /// Короткое понятное имя («Телевизор», «Компьютер»).
  final String name;

  /// Тип устройства для иконки.
  final ShareDeviceKind kind;

  /// Принимает ли устройство подписки или раздаёт их.
  final ShareDeviceRole role;

  /// Кандидаты локальных IPv4-адресов (включая адрес источника UDP-пакета).
  final List<String> hosts;

  /// TCP-порт шифрованной сессии.
  final int port;

  /// Когда последний раз приходил маяк.
  final DateTime lastSeenAt;

  /// Обновляет запись, сохраняя список всех рабочих адресов.
  NearbyShareDevice copyWith({
    String? name,
    ShareDeviceKind? kind,
    ShareDeviceRole? role,
    List<String>? hosts,
    int? port,
    DateTime? lastSeenAt,
  }) =>
      NearbyShareDevice(
        sessionId: sessionId,
        name: name ?? this.name,
        kind: kind ?? this.kind,
        role: role ?? this.role,
        hosts: hosts ?? this.hosts,
        port: port ?? this.port,
        lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      );
}

/// Сессионный HMAC-SHA256 отпечаток URL подписки для пометки «Обновится».
///
/// Привязан к одноразовому ключу текущей сессии (`fpKey`), поэтому не позволяет
/// связывать устройства между сессиями и проверять чужие ссылки офлайн.
String sessionUrlFingerprint(String url, List<int> sessionKey) {
  final canonical = canonicalSubscriptionUrl(url);
  final digest = Hmac(sha256, sessionKey).convert(utf8.encode(canonical));
  return digest.toString().substring(0, 16);
}

final RegExp _strictHexFingerprint = RegExp(r'^[0-9a-f]{16,64}$');

/// Провайдер, доступный для выбора в шторке отправки или экспорта.
@immutable
class ShareableProvider {
  /// Создаёт описание провайдера.
  const ShareableProvider({
    required this.id,
    required this.name,
    required this.url,
    required this.domain,
    required this.serverCount,
    required this.supportsDeviceKey,
    this.isPrimary = false,
    this.isExpired = false,
  });

  /// Локальный ключ записи провайдера (или индексный id).
  final String id;

  /// Человеческое имя (бренд, название подписки или домен).
  final String name;

  /// Полный HTTPS-адрес подписки.
  final String url;

  /// Домен для компактной подписи.
  final String domain;

  /// Число серверов в подписке.
  final int serverCount;

  /// Поддерживает ли сервер выдачу отдельного ключа для нового устройства.
  final bool supportsDeviceKey;

  /// Основной ли это провайдер.
  final bool isPrimary;

  /// Истекла ли подписка.
  final bool isExpired;

  /// Вычисляет сессионный отпечаток ссылки для сверки дублей у получателя.
  String sessionFingerprint(List<int> fpKey) =>
      sessionUrlFingerprint(url, fpKey);
}

/// Элемент пакета передачи или файла `.fetu`.
@immutable
class ShareItemPayload {
  /// Создаёт элемент пакета.
  const ShareItemPayload({
    required this.id,
    required this.name,
    required this.url,
    this.serverCount = 0,
    this.issuedNewKey = false,
  });

  /// Временный идентификатор элемента внутри пакета для живого статуса.
  final String id;

  /// Название провайдера для показа на принимающем экране.
  final String name;

  /// Безопасный HTTPS-адрес подписки.
  final String url;

  /// Число серверов (для предпросмотра).
  final int serverCount;

  /// Была ли ссылка выдана как отдельный ключ для принимающего устройства.
  final bool issuedNewKey;

  /// Кодирует элемент в JSON-карту.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'url': url,
        'servers': serverCount,
        'new_key': issuedNewKey,
      };

  /// Читает элемент из JSON-карты (или возвращает `null` при мусоре).
  static ShareItemPayload? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final idRaw = raw['id'];
    final urlRaw = raw['url'];
    if (idRaw is! String || urlRaw is! String) return null;
    final id = sanitizeShareLabel(idRaw, maxRunes: 64);
    final url = VpnSubscriptionUrl.sanitizeUrl(urlRaw);
    if (id.isEmpty ||
        url.isEmpty ||
        url.length > 4096 ||
        !SubscriptionUrlPolicy.isAllowed(url)) {
      return null;
    }
    final name =
        raw['name'] is String ? sanitizeShareLabel(raw['name'] as String) : '';
    final servers = raw['servers'] is num ? (raw['servers'] as num).toInt() : 0;
    final newKey = raw['new_key'] == true;
    return ShareItemPayload(
      id: id,
      name: name,
      url: url,
      serverCount: servers.clamp(0, 10000),
      issuedNewKey: newKey,
    );
  }
}

/// Состояние обработки одного элемента на принимающей стороне.
enum ShareItemStatus {
  /// Поставлено в очередь или ждёт подтверждения.
  pending,

  /// Идёт скачивание и проверка подписки.
  loading,

  /// Добавлено как новый провайдер.
  added,

  /// Обновлён уже существовавший провайдер.
  updated,

  /// Не хватило свободного места (лимит 9 провайдеров).
  limitReached,

  /// Ошибка загрузки или отклонено.
  failed,
}

/// Живой статус одного провайдера в открытой сессии обмена.
@immutable
class ShareItemProgress {
  /// Создаёт статус.
  const ShareItemProgress({
    required this.id,
    required this.status,
    this.name = '',
    this.errorCode,
  });

  /// Временный идентификатор элемента из [ShareItemPayload].
  final String id;

  /// Короткое название (для экрана приёма).
  final String name;

  /// Текущее состояние.
  final ShareItemStatus status;

  /// Короткий код ошибки для локализации.
  final String? errorCode;

  /// Возвращает копию с обновлёнными полями.
  ShareItemProgress copyWith({
    String? name,
    ShareItemStatus? status,
    String? errorCode,
  }) =>
      ShareItemProgress(
        id: id,
        name: name ?? this.name,
        status: status ?? this.status,
        errorCode: errorCode,
      );

  /// Кодирует статус в JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'status': status.name,
        if (name.isNotEmpty) 'name': name,
        if (errorCode != null) 'err': errorCode,
      };

  /// Читает статус из JSON.
  static ShareItemProgress? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final idRaw = raw['id'];
    final statusName = raw['status'];
    if (idRaw is! String || statusName is! String) return null;
    final id = sanitizeShareLabel(idRaw, maxRunes: 64);
    if (id.isEmpty) return null;
    final status = ShareItemStatus.values.where((v) => v.name == statusName);
    if (status.isEmpty) return null;
    return ShareItemProgress(
      id: id,
      status: status.first,
      name: raw['name'] is String
          ? sanitizeShareLabel(raw['name'] as String)
          : '',
      errorCode: raw['err'] is String
          ? sanitizeShareLabel(raw['err'] as String, maxRunes: 32)
          : null,
    );
  }
}

/// Паспорт собеседника, которым стороны обмениваются сразу после шифрования.
@immutable
class SharePeerHello {
  /// Создаёт приветствие.
  const SharePeerHello({
    required this.name,
    required this.kind,
    required this.role,
    this.usedSlots = 0,
    this.maxSlots = 9,
    this.existingFingerprints = const <String>[],
  });

  /// Отображаемое имя («Телевизор», «Телефон»).
  final String name;

  /// Тип устройства.
  final ShareDeviceKind kind;

  /// Роль собеседника.
  final ShareDeviceRole role;

  /// Занято слотов провайдеров (актуально для приёмника).
  final int usedSlots;

  /// Максимум слотов провайдеров.
  final int maxSlots;

  /// Короткие SHA-256 отпечатки уже добавленных URL (для бейджа «Обновится»).
  final List<String> existingFingerprints;

  /// Сколько свободных слотов осталось.
  int get freeSlots => (maxSlots - usedSlots).clamp(0, maxSlots);

  /// Проверяет, есть ли уже такой URL на принимающем устройстве (по `fpKey`).
  bool hasUrl(String url, {List<int>? fpKey}) {
    if (fpKey == null || fpKey.isEmpty) return false;
    return existingFingerprints.contains(sessionUrlFingerprint(url, fpKey));
  }

  /// Кодирует в JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'kind': DeviceRoleInfo.wireCode(kind),
        'role': role.name,
        'used': usedSlots,
        'max': maxSlots,
        'fps': existingFingerprints,
      };

  /// Разбирает приветствие из JSON.
  static SharePeerHello? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['name'] is String
        ? sanitizeShareLabel(raw['name'] as String, maxRunes: 32)
        : '';
    final role = raw['role'] == ShareDeviceRole.send.name
        ? ShareDeviceRole.send
        : ShareDeviceRole.receive;
    final used = raw['used'] is num ? (raw['used'] as num).toInt() : 0;
    final max = raw['max'] is num ? (raw['max'] as num).toInt() : 9;
    final fpsRaw = raw['fps'];
    final fps = <String>[
      if (fpsRaw is List)
        for (final entry in fpsRaw.take(32))
          if (entry is String && _strictHexFingerprint.hasMatch(entry)) entry,
    ];
    return SharePeerHello(
      name: name,
      kind: DeviceRoleInfo.parseKind(
        raw['kind'] is String ? raw['kind'] as String : null,
      ),
      role: role,
      usedSlots: used.clamp(0, 100),
      maxSlots: max.clamp(1, 100),
      existingFingerprints: fps,
    );
  }
}

/// Кандидат подписки для умного чек-листа импорта (текст / файл / `.fetu`).
@immutable
class ImportCandidateItem {
  /// Создаёт кандидата на добавление.
  const ImportCandidateItem({
    required this.url,
    this.name = '',
    this.serverCount = 0,
    this.alreadyAdded = false,
  });

  /// Проверенный HTTPS-адрес.
  final String url;

  /// Необязательное имя (из файла `.fetu` или домена).
  final String name;

  /// Число серверов (из `.fetu`, если известно).
  final int serverCount;

  /// Совпадает ли с уже добавленной подпиской («Обновится»).
  final bool alreadyAdded;
}

/// Содержимое расшифрованного файла `.fetu`.
@immutable
class DecryptedSubscriptionBundle {
  /// Создаёт результат расшифровки.
  const DecryptedSubscriptionBundle({
    required this.items,
    required this.createdAt,
  });

  /// Выбранные провайдеры из файла.
  final List<ShareItemPayload> items;

  /// Когда файл был создан.
  final DateTime createdAt;
}

/// Короткий итог диагностики домашней сети при сбое передачи.
enum ShareNetworkDiagnosis {
  /// Сбой не связан с сетью или причина неизвестна.
  unknown,

  /// Нет ни Wi-Fi, ни Ethernet.
  offline,

  /// Телефон сидит только на мобильной сети.
  cellularOnly,

  /// Обе стороны в локальной сети, но роутер или брандмауэр режет связь.
  isolatedOrFirewall,

  /// Включён VPN, который может перехватывать или блокировать локальный обмен.
  vpnActive,
}
