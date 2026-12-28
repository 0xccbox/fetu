/// Выдача отдельного ключа для нового устройства из свободного места тарифа.
///
/// Телефон не копирует свой ключ на ТВ/ПК, а просит сервер выдать следующий
/// свободный ключ тарифа (`POST /family/tv/issue`, авторизация — собственный
/// ключ телефона). Так у каждого устройства свои настройки и учёт, а число
/// устройств не выходит за лимит тарифа. Работает только с ключами `hk_…`
/// нашего сервера; для чужих провайдеров вызывающий код шлёт ссылку как раньше.
library;

import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';

import '../../../core/network/bounded_body_reader.dart';
import 'cabinet_http_transport.dart';
import 'subscription_url_policy.dart';

/// Устройство тарифа, место которого можно отдать новому.
class ReplaceableDevice {
  /// Создаёт описание устройства.
  const ReplaceableDevice({required this.id, required this.alias});

  /// Идентификатор ключа на сервере.
  final int id;

  /// Имя устройства в кабинете.
  final String alias;
}

/// Выданный ключ нового устройства.
class IssuedDeviceKey {
  /// Создаёт результат.
  const IssuedDeviceKey({
    required this.url,
    required this.devicesUsed,
    required this.deviceLimit,
  });

  /// Полная ссылка подписки нового устройства.
  final String url;

  /// Занято мест после выдачи (по состоянию до выдачи, +1 для нового).
  final int devicesUsed;

  /// Лимит устройств тарифа (0 — без лимита).
  final int deviceLimit;
}

/// Причина отказа в выдаче.
enum DeviceKeyIssueFailure {
  /// Все места заняты — нужно выбрать устройство для замены.
  noFreeSlot,

  /// Ключ телефона не подошёл (не владелец тарифа, тариф неактивен).
  notAllowed,

  /// Сервер недоступен или ответил ошибкой.
  unavailable,
}

/// Ошибка выдачи ключа.
class DeviceKeyIssueException implements Exception {
  /// Создаёт ошибку.
  const DeviceKeyIssueException(
    this.failure, {
    this.replaceable = const <ReplaceableDevice>[],
    this.devicesUsed = 0,
    this.deviceLimit = 0,
  });

  /// Классификация.
  final DeviceKeyIssueFailure failure;

  /// Устройства, которые можно заменить (при [DeviceKeyIssueFailure.noFreeSlot]).
  final List<ReplaceableDevice> replaceable;

  /// Занято мест.
  final int devicesUsed;

  /// Лимит мест.
  final int deviceLimit;

  @override
  String toString() => 'DeviceKeyIssueException($failure)';
}

/// Разобранный собственный ключ: адрес сервера и токен.
class OwnKeyRef {
  const OwnKeyRef._(this.origin, this.token);

  /// `scheme://host[:port]` сервера, выдавшего ключ.
  final String origin;

  /// Токен ключа (часть после `/sub/`).
  final String token;

  /// Разбирает ссылку подписки; `null`, если это не ключ `hk_…` нашего вида.
  static OwnKeyRef? tryParse(String url) {
    final uri =
        SubscriptionUrlPolicy.parse(url.trim(), allowHttpInDebug: false);
    if (uri == null) return null;
    final segments = uri.pathSegments;
    final at = segments.indexOf('sub');
    if (at < 0 || at + 1 >= segments.length) return null;
    final token = segments[at + 1];
    if (!RegExp(r'^hk_[A-Za-z0-9_~-]{13,509}$').hasMatch(token)) return null;
    return OwnKeyRef._(uri.origin, token);
  }
}

/// Тип POST-вызова для подмены в тестах.
typedef DeviceKeyPost = Future<Response<dynamic>> Function(
  String url,
  Map<String, dynamic> body,
  Map<String, String> headers,
);

/// Клиент выдачи ключей нового устройства.
class DeviceKeyIssuer {
  /// Создаёт клиент.
  DeviceKeyIssuer({DeviceKeyPost? post}) : _post = post ?? _defaultPost;

  final DeviceKeyPost _post;

  static Future<Response<String>> _defaultPost(
    String url,
    Map<String, dynamic> body,
    Map<String, String> headers,
  ) =>
      requestCabinetApi('POST', Uri.parse(url), headers, body);

  /// Новый случайный ключ идемпотентности: повтор запроса не займёт второе место.
  static String newIdempotencyKey([Random? random]) {
    final rnd = random ?? Random.secure();
    return List<int>.generate(12, (_) => rnd.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  /// Просит сервер выдать ключ для нового устройства.
  ///
  /// [ownUrl] — ссылка подписки телефона, [idempotencyKey] нужно сохранять
  /// между повторными нажатиями одной отправки.
  ///
  /// Throws: [DeviceKeyIssueException].
  Future<IssuedDeviceKey> issue({
    required OwnKeyRef own,
    required String idempotencyKey,
    String deviceName = '',
    int? replaceKeyId,
    Map<String, String> extraHeaders = const <String, String>{},
  }) async {
    final Response<dynamic> response;
    try {
      response = await _post(
        '${own.origin}/family/tv/issue',
        <String, dynamic>{
          'idempotency_key': idempotencyKey,
          'device_name': deviceName,
          if (replaceKeyId != null) 'replace_key_id': replaceKeyId,
        },
        <String, String>{
          ...extraHeaders,
          'Authorization': 'Bearer ${own.token}',
        },
      );
    } on DioException {
      throw const DeviceKeyIssueException(DeviceKeyIssueFailure.unavailable);
    } on ResponseTooLargeException {
      throw const DeviceKeyIssueException(DeviceKeyIssueFailure.unavailable);
    } on FormatException {
      throw const DeviceKeyIssueException(DeviceKeyIssueFailure.unavailable);
    }
    final status = response.statusCode ?? 0;
    final data = _asMap(response.data);
    if (status == 409 && data['error'] == 'no_free_slot') {
      throw DeviceKeyIssueException(
        DeviceKeyIssueFailure.noFreeSlot,
        replaceable: _devices(data['replaceable']),
        devicesUsed: _asInt(data['devices_used']),
        deviceLimit: _asInt(data['device_limit']),
      );
    }
    if (status == 401 || status == 403 || status == 409) {
      throw const DeviceKeyIssueException(DeviceKeyIssueFailure.notAllowed);
    }
    final path = data['subscription_path'];
    if (status != 200 || path is! String || !path.startsWith('/sub/')) {
      throw const DeviceKeyIssueException(DeviceKeyIssueFailure.unavailable);
    }
    final issued = SubscriptionUrlPolicy.parse(
      '${own.origin}$path',
      allowHttpInDebug: false,
    );
    if (issued == null ||
        issued.origin != own.origin ||
        issued.hasQuery ||
        issued.hasFragment ||
        !issued.path.startsWith('/sub/')) {
      throw const DeviceKeyIssueException(DeviceKeyIssueFailure.unavailable);
    }
    return IssuedDeviceKey(
      url: issued.toString(),
      devicesUsed: _asInt(data['devices_used']),
      deviceLimit: _asInt(data['device_limit']),
    );
  }

  static Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is String) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
      } catch (_) {}
    }
    return const <String, dynamic>{};
  }

  static int _asInt(Object? v) => v is num ? v.toInt() : 0;

  static List<ReplaceableDevice> _devices(Object? raw) {
    if (raw is! List) return const <ReplaceableDevice>[];
    return <ReplaceableDevice>[
      for (final item in raw)
        if (item is Map && item['id'] is num)
          ReplaceableDevice(
            id: (item['id'] as num).toInt(),
            alias: item['alias'] is String &&
                    (item['alias'] as String).trim().isNotEmpty
                ? item['alias'] as String
                : '#${item['id']}',
          ),
    ];
  }
}
