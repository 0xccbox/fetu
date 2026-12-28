import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';

import '../constants/network_constants.dart';

/// Синглтон пул HTTP-соединений с поддержкой Keep-Alive.
///
/// **ОБЯЗАТЕЛЬНОЕ ПРАВИЛО (из AGENTS.md #3):**
/// Никогда не создавай `HttpClient()` напрямую в сервисах — это приводит
/// к утечке сокетов и дескрипторов ОС. Всегда используй `HttpConnectionPool.instance.client`.
///
/// Пул — единственное место, где разрешено создавать `HttpClient`: он
/// настраивает лимит соединений на хост и время жизни простаивающих
/// keep-alive соединений.
final class HttpConnectionPool {
  /// Глобальный синглтон экземпляр пула.
  static final HttpConnectionPool instance = HttpConnectionPool._internal();

  late final Dio _client;

  /// Доступ к настроенному Dio-клиенту с Keep-Alive.
  Dio get client => _client;

  HttpConnectionPool._internal() {
    _client = Dio(
      BaseOptions(
        headers: const {'User-Agent': NetworkConstants.userAgent},
        connectTimeout: NetworkConstants.connectTimeout,
        receiveTimeout: NetworkConstants.receiveTimeout,
        sendTimeout: NetworkConstants.sendTimeout,
        // Включаем Keep-Alive для переиспользования TCP-соединений.
        persistentConnection: true,
        maxRedirects: NetworkConstants.maxRedirects,
        // Валидация статус-кодов (по умолчанию 200-299).
        validateStatus: (status) =>
            status != null && status >= 200 && status < 300,
      ),
    );

    _client.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () => HttpClient()
        ..idleTimeout = NetworkConstants.idleTimeout
        ..maxConnectionsPerHost = NetworkConstants.maxConnectionsPerHost
        // gzip-ответы (подписки, правила) распаковываются автоматически.
        ..autoUncompress = true
        ..findProxy = (uri) {
          final host = uri.host.toLowerCase();
          if (uri.scheme == 'http' &&
              (host == '127.0.0.1' || host == 'localhost' || host == '::1')) {
            return 'DIRECT';
          }
          return HttpClient.findProxyFromEnvironment(uri);
        },
    );

    // Логирование только в debug и без URL/заголовков/токенов запроса:
    // в адресах подписки лежат ключи доступа (правило 16 AGENTS.md).
    if (kDebugMode) {
      _client.interceptors.add(
        InterceptorsWrapper(
          onResponse: (response, handler) {
            debugPrint(
              '[HttpConnectionPool] ${response.requestOptions.method} '
              '-> ${response.statusCode}',
            );
            handler.next(response);
          },
          onError: (error, handler) {
            debugPrint(
              '[HttpConnectionPool] ${error.requestOptions.method} '
              'failed: ${error.type.name}'
              '${error.response?.statusCode != null ? ' (${error.response!.statusCode})' : ''}',
            );
            handler.next(error);
          },
        ),
      );
    }
  }

  /// Закрывает все открытые соединения при завершении работы приложения.
  void close() {
    _client.close(force: true);
  }
}
