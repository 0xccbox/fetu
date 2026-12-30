/// Клиент Cabinet API: управление устройствами аккаунта у провайдера.
///
/// Безопасность:
///  * адрес API обязан совпадать с источником подписки по схеме, хосту и порту;
///  * только `https`, редиректы запрещены (иначе токен «утёк» бы по `Location`);
///  * размер ответа и число устройств ограничены, ответ разбирается защитно;
///  * к URL, имени и токену ничего не пишется в логи (правило 16);
///  * это единственные операции: список, переименование, удаление, выдача
///    ключа устройству. Оплаты, смены почты/пароля в API нет и не будет.
library;

import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/constants/cabinet_constants.dart';
import '../../../core/network/bounded_body_reader.dart';
import '../../../core/security/safe_link_policy.dart';
import '../models/cabinet_api_config.dart';
import '../models/cabinet_device.dart';
import '../models/cabinet_settings.dart';
import '../models/cabinet_text.dart';
import 'cabinet_http_transport.dart';
import 'subscription_url_policy.dart';

/// Причина отказа Cabinet API.
enum CabinetApiFailure {
  /// Сеть/сервер недоступны или API не настроен.
  unavailable,

  /// Токен не подошёл или действие запрещено тарифом.
  notAllowed,

  /// Устройство не найдено.
  notFound,

  /// Нет свободного места под новое устройство.
  noFreeSlot,

  /// Слишком много запросов.
  rateLimited,

  /// Ответ не соответствует формату.
  invalidResponse,

  /// Настройки защищены администратором.
  managedByAdmin,

  /// Выбранный список запрещён глобальной политикой провайдера.
  listNotAllowed,
}

/// Ошибка Cabinet API (без адресов и токенов в тексте).
class CabinetApiException implements Exception {
  /// Создаёт ошибку.
  const CabinetApiException(this.failure);

  /// Классификация.
  final CabinetApiFailure failure;

  @override
  String toString() => 'CabinetApiException($failure)';
}

/// Тип HTTP-вызова для подмены в тестах.
typedef CabinetHttp = Future<Response<String>> Function(
  String method,
  Uri url,
  Map<String, String> headers,
  Object? body,
);

/// Проверенное подключение к Cabinet API.
class CabinetApiClient {
  CabinetApiClient._(this._base, this._token, this._origin, this._http);

  /// Создаёт клиент или возвращает `null`, если API нельзя использовать.
  static CabinetApiClient? create({
    required CabinetApiConfig? config,
    required String? subscriptionUrl,
    CabinetHttp? http,
  }) {
    if (config == null || subscriptionUrl == null) return null;
    final subscription = SubscriptionUrlPolicy.parse(
      subscriptionUrl,
      allowHttpInDebug: false,
    );
    final link = SafeLinkPolicy.evaluate(config.baseUrl);
    if (subscription == null || link == null || link.isInternational) {
      return null;
    }
    final base = SubscriptionUrlPolicy.parse(
      link.uri.toString(),
      allowHttpInDebug: false,
    );
    if (base == null ||
        base.origin != subscription.origin ||
        base.hasQuery ||
        base.hasFragment) {
      return null;
    }
    final token = config.token ?? tokenFromUrl(subscriptionUrl);
    if (token == null) return null;
    return CabinetApiClient._(
      base,
      token,
      subscription.origin,
      http ?? requestCabinetApi,
    );
  }

  /// Хосты доверенных адресов.
  static List<String> trustedHostsOf(Iterable<String> urls) => [
        for (final url in urls)
          if (Uri.tryParse(url)?.host case final host? when host.isNotEmpty)
            host.toLowerCase(),
      ];

  /// Токен из ссылки подписки: `?token=…` либо последний сегмент пути.
  static String? tokenFromUrl(String url) {
    final uri = SubscriptionUrlPolicy.parse(url, allowHttpInDebug: false);
    if (uri == null) return null;
    final fromQuery = uri.queryParameters['token'];
    final candidate = fromQuery != null && fromQuery.isNotEmpty
        ? fromQuery
        : uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull;
    if (candidate == null || candidate.length < 8 || candidate.length > 512) {
      return null;
    }
    return RegExp(r'^[A-Za-z0-9._~+/=\-]+$').hasMatch(candidate)
        ? candidate
        : null;
  }

  final Uri _base;
  final String _token;
  final String _origin;
  final CabinetHttp _http;

  /// Список устройств.
  Future<CabinetDevices> listDevices() async {
    final json = await _call('GET', 'devices');
    return CabinetDevices.fromJson(json);
  }

  /// Переименовывает устройство [id].
  Future<void> renameDevice(String id, String name) async {
    final clean = CabinetTextSanitizer.clean(
      name,
      maxLength: CabinetConstants.maxDeviceNameLength,
    );
    if (clean == null) {
      throw const CabinetApiException(CabinetApiFailure.invalidResponse);
    }
    await _call('PATCH', 'devices/${_segment(id)}', body: {'name': clean});
  }

  /// Удаляет устройство [id].
  Future<void> removeDevice(String id) async {
    await _call('DELETE', 'devices/${_segment(id)}');
  }

  /// Выдаёт ключ новому устройству; возвращает ссылку подписки.
  ///
  /// [replaceDeviceId] — какое устройство вытеснить, если места нет.
  Future<String> issueDevice({
    required String name,
    required String idempotencyKey,
    String? replaceDeviceId,
  }) async {
    final json = await _call(
      'POST',
      'devices/issue',
      body: {
        'name': CabinetTextSanitizer.clean(
              name,
              maxLength: CabinetConstants.maxDeviceNameLength,
            ) ??
            '',
        'idempotency_key': idempotencyKey,
        if (replaceDeviceId != null)
          'replace_device_id': _segment(replaceDeviceId),
      },
    );
    final raw = json['subscription_url'];
    final uri = raw is String
        ? SubscriptionUrlPolicy.parse(raw, allowHttpInDebug: false)
        : null;
    if (uri == null || uri.origin != _origin) {
      throw const CabinetApiException(CabinetApiFailure.invalidResponse);
    }
    return uri.toString();
  }

  /// Настройки защиты DNS и маршрута устройства [id].
  Future<CabinetDeviceSettings> getDeviceSettings(String id) async {
    final json = await _call('GET', 'devices/${_segment(id)}/settings');
    return CabinetDeviceSettings.fromJson(json);
  }

  /// Меняет только переданные поля настроек; возвращает обновлённый снимок.
  Future<CabinetDeviceSettings> updateDeviceSettings(
    String id, {
    ProtectionSettings? protection,
    String? trafficMode,
    bool? strictDns,
  }) async {
    final body = <String, dynamic>{
      if (protection != null) 'protection': protection.toJson(),
      if (trafficMode != null) 'traffic_mode': trafficMode,
      if (strictDns != null) 'strict_dns': strictDns,
    };
    if (body.isEmpty) {
      throw const CabinetApiException(CabinetApiFailure.invalidResponse);
    }
    final json = await _call(
      'PATCH',
      'devices/${_segment(id)}/settings',
      body: body,
    );
    return CabinetDeviceSettings.fromJson(json);
  }

  /// Каталог шаблонов и списков защиты для этого ключа.
  Future<CabinetProtectionCatalog> protectionCatalog() async {
    final json = await _call('GET', 'protection/catalog');
    return CabinetProtectionCatalog.fromJson(json);
  }

  static String _segment(String id) {
    final clean = CabinetTextSanitizer.cleanId(
      id,
      maxLength: CabinetConstants.maxIdLength,
    );
    if (clean == null) {
      throw const CabinetApiException(CabinetApiFailure.invalidResponse);
    }
    return Uri.encodeComponent(clean);
  }

  Future<Map<String, dynamic>> _call(
    String method,
    String path, {
    Object? body,
  }) async {
    final url = _base.replace(path: '${_base.path}/$path');
    final Response<String> response;
    try {
      response = await _http(
        method,
        url,
        {'Authorization': 'Bearer $_token', 'Accept': 'application/json'},
        body,
      );
    } on DioException {
      throw const CabinetApiException(CabinetApiFailure.unavailable);
    } on ResponseTooLargeException {
      throw const CabinetApiException(CabinetApiFailure.invalidResponse);
    } on FormatException {
      throw const CabinetApiException(CabinetApiFailure.invalidResponse);
    }
    final status = response.statusCode ?? 0;
    if (status >= 300 && status < 400) {
      throw const CabinetApiException(CabinetApiFailure.unavailable);
    }
    final data = response.data ?? '';
    if (utf8.encode(data).length > CabinetConstants.maxApiResponseBytes) {
      throw const CabinetApiException(CabinetApiFailure.invalidResponse);
    }
    final json = _asMap(data);
    if (status >= 200 && status < 300) return json;
    throw CabinetApiException(_classify(status, json['error']));
  }

  static CabinetApiFailure _classify(int status, Object? error) {
    if (error == 'no_free_slot') return CabinetApiFailure.noFreeSlot;
    if (error == 'protection_managed_by_admin') {
      return CabinetApiFailure.managedByAdmin;
    }
    if (error == 'protection_list_not_allowed') {
      return CabinetApiFailure.listNotAllowed;
    }
    return switch (status) {
      400 => CabinetApiFailure.invalidResponse,
      401 || 403 => CabinetApiFailure.notAllowed,
      404 => CabinetApiFailure.notFound,
      409 => CabinetApiFailure.notAllowed,
      429 => CabinetApiFailure.rateLimited,
      _ => CabinetApiFailure.unavailable,
    };
  }

  static Map<String, dynamic> _asMap(String text) {
    if (text.trim().isEmpty) return const <String, dynamic>{};
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // Тело не JSON — для успешных ответов без данных это нормально.
    }
    return const <String, dynamic>{};
  }
}
