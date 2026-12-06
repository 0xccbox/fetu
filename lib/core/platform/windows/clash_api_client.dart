/// Клиент локального Clash API работающего `sing-box.exe`.
library;

import 'package:dio/dio.dart';

import '../../constants/windows_core_constants.dart';
import '../../network/http_connection_pool.dart';

/// Накопленные счётчики трафика ядра.
class ClashTotals {
  /// Всего загружено байт.
  final int download;

  /// Всего отправлено байт.
  final int upload;

  const ClashTotals({required this.download, required this.upload});
}

/// Обращается к Clash API на loopback с эфемерным токеном.
///
/// Используется для проверки готовности ядра и снятия метрик: `CommandServer`
/// libbox есть только в мобильных биндингах Go.
class ClashApiClient {
  final int port;
  final String _secret;
  final Dio _dio;

  /// [port] — loopback-порт, [secret] — токен; [dio] — для тестов.
  ClashApiClient({required this.port, required String secret, Dio? dio})
      : _secret = secret,
        _dio = dio ?? HttpConnectionPool.instance.client;

  Uri _uri(String path) =>
      Uri.parse('http://${WindowsCoreConstants.clashHost}:$port$path');

  Options get _options => Options(
        headers: {'Authorization': 'Bearer $_secret'},
        sendTimeout: WindowsCoreConstants.readyRequestTimeout,
        receiveTimeout: WindowsCoreConstants.readyRequestTimeout,
      );

  /// Отвечает ли ядро на запросы.
  Future<bool> isReady() async {
    try {
      final response = await _dio.getUri<Object?>(
        _uri('/version'),
        options: _options,
      );
      return response.statusCode == 200;
    } on DioException {
      return false;
    }
  }

  /// Текущие суммарные счётчики трафика или `null`, если ядро недоступно.
  Future<ClashTotals?> fetchTotals() async {
    try {
      final response = await _dio.getUri<Object?>(
        _uri('/connections'),
        options: _options,
      );
      final data = response.data;
      if (data is! Map) return null;
      return ClashTotals(
        download: (data['downloadTotal'] as num?)?.toInt() ?? 0,
        upload: (data['uploadTotal'] as num?)?.toInt() ?? 0,
      );
    } on DioException {
      return null;
    }
  }

  /// Закрывает зависшие соединения и сбрасывает сетевой стек ядра (после сна ОС).
  Future<bool> resetConnections() async {
    try {
      final response = await _dio.deleteUri<Object?>(
        _uri('/connections'),
        options: _options,
      );
      final code = response.statusCode ?? 0;
      return code >= 200 && code < 300;
    } on DioException {
      return false;
    }
  }
}
