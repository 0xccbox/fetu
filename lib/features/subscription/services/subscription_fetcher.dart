/// Отказоустойчивый HTTP-загрузчик подписок с повторами и зеркалами.
///
/// Использует общий пул соединений [HttpConnectionPool] (AGENTS.md, правило 3).
library;

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/network_constants.dart';
import '../../../core/constants/subscription_constants.dart';
import '../../../core/network/bounded_body_reader.dart';
import '../../../core/network/http_connection_pool.dart';
import '../services/panel_body_metadata.dart';
import '../services/panel_headers_mapper.dart';
import 'subscription_signature_verifier.dart';
import 'subscription_url_policy.dart';
import 'vpn_subscription_url.dart';

part 'subscription_fetch_budget.dart';

/// Причина сбоя HTTP-загрузки подписки.
enum SubscriptionFetchErrorKind {
  /// Сеть недоступна, таймаут, DNS или TLS.
  network,

  /// Сервер ответил 5xx / 429 / пустым телом.
  serverError,

  /// Сервер отклонил доступ (401 / 403).
  accessDenied,

  /// Подписка не найдена (404 / 410).
  notFound,
}

/// Исключение HTTP-загрузки подписки (без утечки URL в `message`, правило 16).
class SubscriptionFetchException implements Exception {
  /// Создаёт исключение загрузки.
  const SubscriptionFetchException(this.kind, {this.statusCode});

  /// Классификация ошибки.
  final SubscriptionFetchErrorKind kind;

  /// HTTP-код ответа, если сервер ответил.
  final int? statusCode;

  @override
  String toString() =>
      'SubscriptionFetchException($kind${statusCode != null ? ', $statusCode' : ''})';
}

/// Ответ сервера подписки с метаданными ротации доменов из заголовков.
class SubscriptionFetchResult {
  /// Создаёт результат загрузки.
  const SubscriptionFetchResult({
    required this.body,
    required this.resolvedUrl,
    this.fallbackUrls = const <String>[],
    this.profileUpdateIntervalSeconds,
    this.panelHeaders = const <String, String>{},
    this.signature,
  });

  /// Сырое тело подписки (JSON, Base64 или URI-список).
  final String body;

  /// URL, по которому реально удалось получить ответ.
  final String resolvedUrl;

  /// Запасной URL из заголовка `Fallback-Url`, если передан и валиден.
  final List<String> fallbackUrls;

  /// Интервал обновления из HTTP-заголовка `Profile-Update-Interval` (в секундах).
  final int? profileUpdateIntervalSeconds;

  /// Заголовки панели (трафик, срок, кабинет, объявление) для дашборда.
  final Map<String, String> panelHeaders;

  /// Base64 Ed25519-подпись тела ответа из заголовка `X-Fetu-Signature`.
  final String? signature;
}

/// Одиночный HTTP-вызов для подмены в тестах.
typedef SubscriptionHttpGet = Future<Response<String>> Function(
  String url,
  Options options,
);

/// Загрузчик подписок с повторами, зеркалами и переходами внутри HTTPS-источника.
class SubscriptionHttpFetcher {
  /// Создаёт загрузчик.
  SubscriptionHttpFetcher({
    SubscriptionHttpGet? httpGet,
    Future<void> Function(Duration delay)? sleep,
    int maxAttemptsPerUrl = SubscriptionConstants.httpMaxAttempts,
    Future<Map<String, String>> Function()? headersProvider,
    Duration totalTimeout = SubscriptionConstants.httpFetchDeadline,
  })  : _httpGet = httpGet ?? _defaultHttpGet,
        _sleep = sleep ?? Future<void>.delayed,
        _maxAttemptsPerUrl = maxAttemptsPerUrl,
        _headersProvider = headersProvider,
        _totalTimeout = totalTimeout;

  /// Дополнительные заголовки запроса (HWID устройства для панелей с лимитом).
  final Future<Map<String, String>> Function()? _headersProvider;

  final SubscriptionHttpGet _httpGet;
  final Future<void> Function(Duration delay) _sleep;
  final int _maxAttemptsPerUrl;
  final Duration _totalTimeout;

  /// Загружает подписку, перебирая [primaryUrl] и [fallbackUrls] с ретраями.
  ///
  /// Throws: [SubscriptionFetchException] при исчерпании всех URL и попыток.
  Future<SubscriptionFetchResult> fetch(
    String primaryUrl, {
    List<String> fallbackUrls = const <String>[],
  }) async {
    final candidates = _buildCandidateUrls(primaryUrl, fallbackUrls);
    if (candidates.isEmpty) {
      throw const SubscriptionFetchException(
        SubscriptionFetchErrorKind.network,
      );
    }

    SubscriptionFetchException? lastError;
    // Заголовки устройства нужны один раз на загрузку (все попытки и зеркала
    // используют один снимок), а не на каждый адрес и повтор.
    final extraHeaders = await _loadHeaders();
    final budget = _FetchBudget(_totalTimeout);
    for (final url in candidates) {
      if (budget.exhausted) break;
      final outcome =
          await _fetchSingleUrlWithRetries(url, extraHeaders, budget);
      if (outcome.result != null) {
        return outcome.result!;
      }
      final err = outcome.error!;
      lastError = _moreSpecificError(lastError, err);
      // 401/403 — явный отказ по ключу/устройству; резервный домен не поможет.
      if (err.kind == SubscriptionFetchErrorKind.accessDenied) {
        throw err;
      }
    }

    throw lastError ??
        const SubscriptionFetchException(SubscriptionFetchErrorKind.network);
  }

  /// Заголовки устройства; сбой провайдера не должен ломать загрузку.
  Future<Map<String, String>?> _loadHeaders() async {
    final provider = _headersProvider;
    if (provider == null) return null;
    try {
      return await provider();
    } catch (_) {
      return null;
    }
  }

  Future<({SubscriptionFetchResult? result, SubscriptionFetchException? error})>
      _fetchSingleUrlWithRetries(
    String url,
    Map<String, String>? extraHeaders,
    _FetchBudget budget,
  ) async {
    SubscriptionFetchException? lastError;
    final options = Options(
      headers: extraHeaders,
      responseType: ResponseType.plain,
      followRedirects: false,
      maxRedirects: 0,
      connectTimeout: SubscriptionConstants.httpConnectTimeout,
      receiveTimeout: SubscriptionConstants.httpTimeout,
      sendTimeout: SubscriptionConstants.httpTimeout,
      validateStatus: (_) => true,
    );
    for (var attempt = 1; attempt <= _maxAttemptsPerUrl; attempt++) {
      if (budget.exhausted) break;
      try {
        final (response, resolvedUrl) =
            await _getFollowingRedirects(url, options).timeout(
          budget.remaining,
          onTimeout: () => throw DioException(
            requestOptions: RequestOptions(path: url),
            type: DioExceptionType.receiveTimeout,
          ),
        );
        final status = response.statusCode ?? 0;
        if (status >= 200 && status < 300) {
          final body = response.data ?? '';
          if (body.trim().isEmpty) {
            lastError = SubscriptionFetchException(
              SubscriptionFetchErrorKind.serverError,
              statusCode: status,
            );
            if (attempt < _maxAttemptsPerUrl &&
                budget.canSleep(_backoffDelay(attempt))) {
              await _sleep(_backoffDelay(attempt));
              continue;
            }
            return (result: null, error: lastError);
          }
          return (
            result: _parseSuccess(resolvedUrl, body, response.headers),
            error: null,
          );
        }

        lastError = _classifyStatus(status);
        if (_isRetryableStatus(status) && attempt < _maxAttemptsPerUrl) {
          final retryAfter = _parseRetryAfter(response.headers);
          final delay = retryAfter ?? _backoffDelay(attempt);
          if (budget.canSleep(delay)) {
            await _sleep(delay);
            continue;
          }
        }
        return (result: null, error: lastError);
      } on DioException catch (e) {
        lastError = _classifyDioError(e);
        if (_isRetryableDioError(e) && attempt < _maxAttemptsPerUrl) {
          final delay = _backoffDelay(attempt);
          if (budget.canSleep(delay)) {
            await _sleep(delay);
            continue;
          }
        }
        return (result: null, error: lastError);
      }
    }
    return (
      result: null,
      error: lastError ??
          const SubscriptionFetchException(SubscriptionFetchErrorKind.network),
    );
  }

  Future<(Response<String>, String)> _getFollowingRedirects(
    String url,
    Options options,
  ) async {
    var current = Uri.parse(url).removeFragment();
    final visited = {current};
    for (var hops = 0;; hops++) {
      final response = await _httpGet(current.toString(), options);
      if (hops >= NetworkConstants.maxRedirects) {
        return (response, current.toString());
      }
      final target = _redirectTarget(current, response);
      if (target == null || !visited.add(target)) {
        return (response, current.toString());
      }
      current = target;
    }
  }

  static Uri? _redirectTarget(Uri source, Response<String> response) {
    const redirectStatuses = {301, 302, 303, 307, 308};
    if (!source.isScheme('https') ||
        !redirectStatuses.contains(response.statusCode)) {
      return null;
    }
    final location = response.headers['location']?.singleOrNull?.trim();
    if (location == null || location.isEmpty) return null;
    try {
      final target = SubscriptionUrlPolicy.parse(
        source.resolve(location).removeFragment().toString(),
        allowHttpInDebug: false,
      );
      return target?.origin == source.origin ? target : null;
    } on FormatException {
      return null;
    }
  }

  SubscriptionFetchResult _parseSuccess(
    String url,
    String body,
    Headers headers,
  ) {
    final fallbackHeader = headers['fallback-url']?.singleOrNull;
    final fallback = SubscriptionUrlPolicy.parse(
      VpnSubscriptionUrl.sanitizeUrl(fallbackHeader ?? ''),
      allowHttpInDebug: false,
    );
    final source = SubscriptionUrlPolicy.parse(url);
    final validatedFallback =
        fallback != null && fallback.origin == source?.origin
            ? fallback.toString()
            : null;
    final profileUpdateSeconds = PanelBodyMetadata.parseUpdateIntervalSeconds(
      headers.value('profile-update-interval'),
    );
    final signature = headers
        .value(SubscriptionSignatureVerifier.signatureHeaderName)
        ?.trim();
    return SubscriptionFetchResult(
      body: body,
      resolvedUrl: url,
      fallbackUrls: validatedFallback == null || validatedFallback == url
          ? const <String>[]
          : <String>[validatedFallback],
      profileUpdateIntervalSeconds: profileUpdateSeconds,
      panelHeaders: _panelHeaders(headers),
      signature: signature == null || signature.isEmpty ? null : signature,
    );
  }

  /// Берёт только известные заголовки панели и ограничивает их длину.
  static Map<String, String> _panelHeaders(Headers headers) {
    final result = <String, String>{};
    for (final name in PanelHeadersMapper.capturedHeaders) {
      final value = headers.value(name);
      if (value != null && value.isNotEmpty && value.length <= 4096) {
        result[name] = value;
      }
    }
    return Map.unmodifiable(result);
  }

  static List<String> _buildCandidateUrls(
    String primaryUrl,
    List<String> fallbackUrls,
  ) {
    final seen = <String>{};
    final result = <String>[];
    final primary = _sanitizeCandidateUrl(primaryUrl, allowHttpInDebug: true);
    if (primary != null && seen.add(primary)) {
      result.add(primary);
    }
    for (final raw in fallbackUrls) {
      final clean = _sanitizeCandidateUrl(raw, allowHttpInDebug: false);
      if (clean != null && seen.add(clean)) {
        result.add(clean);
      }
    }
    return result;
  }

  static String? _sanitizeCandidateUrl(
    String? raw, {
    required bool allowHttpInDebug,
  }) {
    if (raw == null) return null;
    final clean = VpnSubscriptionUrl.sanitizeUrl(raw);
    final uri = SubscriptionUrlPolicy.parse(
      clean,
      allowHttpInDebug: allowHttpInDebug,
    );
    return uri == null ? null : clean;
  }

  static Duration? _parseRetryAfter(Headers headers) {
    final raw = headers.value('retry-after')?.trim();
    if (raw == null || raw.isEmpty) return null;
    final seconds = int.tryParse(raw);
    if (seconds == null || seconds <= 0) return null;
    final clamped = Duration(seconds: seconds);
    return clamped > SubscriptionConstants.httpMaxRetryAfter
        ? SubscriptionConstants.httpMaxRetryAfter
        : clamped;
  }

  Duration _backoffDelay(int attempt) => Duration(
        milliseconds:
            SubscriptionConstants.httpRetryBaseDelay.inMilliseconds * attempt,
      );

  static bool _isRetryableStatus(int status) =>
      status == 429 || status == 502 || status == 503 || status == 504;

  static bool _isRetryableDioError(DioException e) => switch (e.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.connectionError =>
          true,
        DioExceptionType.unknown => !_looksCancelled(e),
        DioExceptionType.badResponse =>
          _isRetryableStatus(e.response?.statusCode ?? 0),
        _ => false,
      };

  /// Отмена могла прийти как `unknown` из адаптера: её нельзя повторять (A59).
  static bool _looksCancelled(DioException e) =>
      (e.requestOptions.cancelToken?.isCancelled ?? false) ||
      (e.message?.toLowerCase().contains('cancel') ?? false);

  static SubscriptionFetchException _classifyStatus(int status) {
    if (status == 401 || status == 403) {
      return SubscriptionFetchException(
        SubscriptionFetchErrorKind.accessDenied,
        statusCode: status,
      );
    }
    if (status == 404 || status == 410) {
      return SubscriptionFetchException(
        SubscriptionFetchErrorKind.notFound,
        statusCode: status,
      );
    }
    if (status >= 500 || status == 429) {
      return SubscriptionFetchException(
        SubscriptionFetchErrorKind.serverError,
        statusCode: status,
      );
    }
    return SubscriptionFetchException(
      SubscriptionFetchErrorKind.network,
      statusCode: status,
    );
  }

  static SubscriptionFetchException _classifyDioError(DioException e) {
    final status = e.response?.statusCode;
    if (status != null && status > 0) {
      return _classifyStatus(status);
    }
    return const SubscriptionFetchException(SubscriptionFetchErrorKind.network);
  }

  static SubscriptionFetchException _moreSpecificError(
    SubscriptionFetchException? prev,
    SubscriptionFetchException next,
  ) {
    if (prev == null) return next;
    int rank(SubscriptionFetchErrorKind k) => switch (k) {
          SubscriptionFetchErrorKind.accessDenied => 4,
          SubscriptionFetchErrorKind.notFound => 3,
          SubscriptionFetchErrorKind.serverError => 2,
          SubscriptionFetchErrorKind.network => 1,
        };
    return rank(next.kind) >= rank(prev.kind) ? next : prev;
  }

  /// Загрузка по умолчанию: потоковое чтение с лимитом размера тела.
  static Future<Response<String>> _defaultHttpGet(
    String url,
    Options options,
  ) async {
    final cancel = CancelToken();
    final response = await HttpConnectionPool.instance.client.get<ResponseBody>(
      url,
      cancelToken: cancel,
      options: options.copyWith(responseType: ResponseType.stream),
    );
    final body = response.data;
    final status = response.statusCode ?? 0;
    if (body != null && (status < 200 || status >= 300)) {
      cancel.cancel();
      return Response<String>(
        requestOptions: response.requestOptions,
        statusCode: status,
        headers: response.headers,
      );
    }
    try {
      final bytes = body == null
          ? Uint8List(0)
          : await readBoundedBody(
              body,
              SubscriptionConstants.subscriptionMaxBodyBytes,
            );
      return Response<String>(
        requestOptions: response.requestOptions,
        statusCode: response.statusCode,
        headers: response.headers,
        data: utf8.decode(bytes, allowMalformed: true),
      );
    } on ResponseTooLargeException {
      cancel.cancel();
      // Слишком большой ответ — сетевая ошибка без повторов.
      throw DioException(
        requestOptions: response.requestOptions,
        type: DioExceptionType.cancel,
      );
    }
  }
}
