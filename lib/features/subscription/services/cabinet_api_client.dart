/// Клиент Cabinet API: управление устройствами аккаунта у провайдера.
///
/// Безопасность:
///  * адрес API обязан быть на домене самой подписки — токен пользователя
///    никогда не уходит на чужой сайт (`SafeLinkPolicy.trustedApiBase`);
///  * только `https`, редиректы запрещены (иначе токен «утёк» бы по `Location`);
///  * размер ответа и число устройств ограничены, ответ разбирается защитно;
///  * к URL, имени и токену ничего не пишется в логи (правило 16);
///  * это единственные операции: список, переименование, удаление, выдача
///    ключа устройству. Оплаты, смены почты/пароля в API нет и не будет.
library;

import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/constants/cabinet_constants.dart';
import '../../../core/network/http_connection_pool.dart';
import '../../../core/security/safe_link_policy.dart';
import '../models/cabinet_api_config.dart';
import '../models/cabinet_device.dart';
import '../models/cabinet_text.dart';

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
  CabinetApiClient._(this._base, this._token, this._trustedHosts, this._http);

  /// Создаёт клиент или возвращает `null`, если API нельзя использовать.
  ///
  /// [subscriptionUrl] и [fallbackUrls] — адреса, с которых пользователь сам
  /// получил подписку: только их домены считаются доверенными.
  static CabinetApiClient? create({
    required CabinetApiConfig? config,
    required String? subscriptionUrl,
    List<String> fallbackUrls = const <String>[],
    CabinetHttp? http,
  }) {
    if (config == null || subscriptionUrl == null) return null;
    final hosts = trustedHostsOf([subscriptionUrl, ...fallbackUrls]);
    final base = SafeLinkPolicy.trustedApiBase(
      config.baseUrl,
      trustedHosts: hosts,
    );
    final token = config.token ?? tokenFromUrl(subscriptionUrl);
    if (base == null || token == null) return null;
    return CabinetApiClient._(base, token, hosts, http ?? _defaultHttp);
  }

  /// Хосты доверенных адресов.
  static List<String> trustedHostsOf(Iterable<String> urls) => [
        for (final url in urls)
          if (Uri.tryParse(url)?.host case final host? when host.isNotEmpty)
            host.toLowerCase(),
      ];

  /// Токен из ссылки подписки: `?token=…` либо последний сегмент пути.
  static String? tokenFromUrl(String url) {
    final uri = Uri.tryParse(url);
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
  final List<String> _trustedHosts;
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
    final link = SafeLinkPolicy.evaluate(
      json['subscription_url'],
      trustedHosts: _trustedHosts,
    );
    // Ссылка нового устройства должна вести на тот же сайт, что и подписка.
    if (link == null || link.needsConfirmation) {
      throw const CabinetApiException(CabinetApiFailure.invalidResponse);
    }
    return link.uri.toString();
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
    }
    final status = response.statusCode ?? 0;
    final data = response.data ?? '';
    if (data.length > CabinetConstants.maxApiResponseBytes) {
      throw const CabinetApiException(CabinetApiFailure.invalidResponse);
    }
    final json = _asMap(data);
    if (status >= 200 && status < 300) return json;
    throw CabinetApiException(_classify(status, json['error']));
  }

  static CabinetApiFailure _classify(int status, Object? error) {
    if (error == 'no_free_slot') return CabinetApiFailure.noFreeSlot;
    return switch (status) {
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

  static Future<Response<String>> _defaultHttp(
    String method,
    Uri url,
    Map<String, String> headers,
    Object? body,
  ) =>
      HttpConnectionPool.instance.client.requestUri<String>(
        url,
        data: body == null ? null : jsonEncode(body),
        options: Options(
          method: method,
          headers: {
            ...headers,
            if (body != null) 'Content-Type': 'application/json',
          },
          responseType: ResponseType.plain,
          followRedirects: false,
          maxRedirects: 0,
          connectTimeout: CabinetConstants.apiTimeout,
          receiveTimeout: CabinetConstants.apiTimeout,
          sendTimeout: CabinetConstants.apiTimeout,
          validateStatus: (status) => status != null && status < 500,
        ),
      );
}
