/// Клиент API умного выбора провайдера: POST с контекстом, GET-fallback,
/// TTL-кэш рекомендации по сети.
///
/// Выделен из [SmartNodeScorer] (SRP, AGENTS.md №1): скорер считает
/// рейтинги, этот класс владеет обменом и кэшем. HTTP — через общий пул
/// соединений (правило 3); в логи попадают только типы ошибок (правило 16).
library;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/server_constants.dart';
import '../../../core/network/http_connection_pool.dart';
import '../models/smart_select_api.dart';

/// Инъектируемый обработчик запроса (для тестов): возвращает ответ или
/// бросает исключение (эмулирует недоступность бэкенда).
typedef SmartSelectApiHandler = Future<SmartSelectApiResponse?> Function(
  SmartSelectApiRequest request,
);

/// Инъекцируемый источник времени (для тестов TTL-кэша).
typedef SmartSelectClock = DateTime Function();

/// Отправляет запрос умного выбора и кэширует ответ до `ttl_sec`.
class SmartSelectApiClient {
  /// Создаёт клиент.
  ///
  /// [handler] подменяет реальный HTTP (тесты); по умолчанию — POST c
  /// GET-fallback через общий пул соединений.
  SmartSelectApiClient({
    SmartSelectApiHandler? handler,
    SmartSelectClock? clock,
  })  : _handler = handler,
        _clock = clock ?? DateTime.now;

  final SmartSelectApiHandler? _handler;
  final SmartSelectClock _clock;

  /// Кэш рекомендации: ключ — endpoint + тип сети.
  final Map<String, ({SmartSelectApiResponse response, DateTime expiresAt})>
      _cache = {};

  /// Сбрасывает кэш рекомендаций (при смене физической сети).
  void clearCache() => _cache.clear();

  /// Запрашивает рекомендацию провайдера.
  ///
  /// Внутри TTL кэша ответ возвращается без HTTP. POST-ответ имеет
  /// приоритет; при 4xx/405 (старый бэкенд без POST) — GET-fallback;
  /// при таймауте/сетевой ошибке — null (вызывающий уходит в локальный
  /// скоринг). Пустой `server_id` считается «нет рекомендации».
  Future<SmartSelectApiResponse?> select(SmartSelectApiRequest request) async {
    final blocked = [...request.blockedProtocols]..sort();
    final cacheKey =
        '${request.url}|${request.networkKind}|${request.currentServerId ?? ''}|${blocked.join(',')}';
    if (!request.bypassCache) {
      final cached = _cache[cacheKey];
      if (cached != null && cached.expiresAt.isAfter(_clock())) {
        return cached.response;
      }
    }

    final response = _handler != null
        ? await _tryHandler(_handler, request)
        : await _tryHttp(request);
    if (response == null) {
      _cache.remove(cacheKey);
      return null;
    }
    if (!response.hasServer && response.nodeLoads.isEmpty) {
      // Провайдер сознательно промолчал: короткий кэш, чтобы серия тапов
      // не превращалась в серию HTTP-запросов.
      _put(cacheKey, response, ServerConstants.smartSelectEmptyCacheTtl);
      return response;
    }
    // ttl_sec: 0 — провайдер запретил кэширование.
    final ttl = response.ttl ??
        request.cacheTtl ??
        ServerConstants.smartSelectDefaultCacheTtl;
    if (ttl <= Duration.zero) {
      _cache.remove(cacheKey);
      return response;
    }
    _put(cacheKey, response, ttl);
    return response;
  }

  /// Складывает ответ в кэш, вычищая истёкшие записи.
  void _put(String key, SmartSelectApiResponse response, Duration ttl) {
    final now = _clock();
    _cache.removeWhere((_, entry) => !entry.expiresAt.isAfter(now));
    _cache[key] = (response: response, expiresAt: now.add(ttl));
  }

  Future<SmartSelectApiResponse?> _tryHandler(
    SmartSelectApiHandler handler,
    SmartSelectApiRequest request,
  ) async {
    try {
      return await handler(request);
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[SmartSelectApiClient] handler failed: ${error.runtimeType}',
        );
      }
      return null;
    }
  }

  Future<SmartSelectApiResponse?> _tryHttp(
    SmartSelectApiRequest request,
  ) async {
    final client = HttpConnectionPool.instance.client;
    final options = _options(
      request.timeout ?? ServerConstants.smartSelectApiTimeout,
    );
    try {
      final data = await client.post<dynamic>(
        request.url,
        data: request.toJson(),
        options: options,
      );
      return _parse(data);
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      final canFallback = status != null && status < 500;
      if (kDebugMode) {
        debugPrint(
          '[SmartSelectApiClient] POST failed (${error.type}); '
          'fallback: $canFallback',
        );
      }
      if (!canFallback) return null;
    }
    try {
      final data = await client.get<dynamic>(
        request.url,
        options: options,
      );
      return _parse(data);
    } on DioException catch (error) {
      if (kDebugMode) {
        debugPrint('[SmartSelectApiClient] GET failed: ${error.type}');
      }
      return null;
    }
  }

  SmartSelectApiResponse? _parse(dynamic data) {
    if (data is! Map) return null;
    try {
      return SmartSelectApiResponse.fromJson(
        Map<String, dynamic>.from(data),
      );
    } catch (_) {
      return null;
    }
  }

  static Options _options(Duration timeout) => Options(
        receiveTimeout: timeout,
        sendTimeout: timeout,
        // Провайдер отвечает маленьким JSON; не-2xx считаем сбоем
        // и уходим в fallback/локальный скоринг.
        validateStatus: (status) =>
            status != null && status >= 200 && status < 300,
      );
}
