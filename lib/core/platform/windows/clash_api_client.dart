/// Клиент локального Clash API работающего `sing-box.exe`.
library;

import 'dart:io';

import 'package:dio/dio.dart';

import '../../constants/windows_core_constants.dart';
import '../../network/http_connection_pool.dart';
import '../service/windows_service_identity.dart';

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
  int? _corePid;

  /// [port] — loopback-порт, [secret] — токен; [dio] — для тестов.
  ClashApiClient({required this.port, required String secret, Dio? dio})
      : _secret = secret,
        _dio = dio ?? HttpConnectionPool.instance.client;

  Uri _uri(String path) =>
      Uri.parse('http://${WindowsCoreConstants.clashHost}:$port$path');

  /// Associates the temporary control endpoint with its launched process.
  void bindToProcess(int pid) => _corePid = pid;

  bool get _isTrustedListener {
    final pid = _corePid;
    return !Platform.isWindows ||
        (pid != null && windowsProcessOwnsLoopbackListener(port, pid));
  }

  Options get _options => Options(
        followRedirects: false,
        headers: {'Authorization': 'Bearer $_secret'},
        sendTimeout: WindowsCoreConstants.readyRequestTimeout,
        receiveTimeout: WindowsCoreConstants.readyRequestTimeout,
      );

  /// Отвечает ли ядро на запросы.
  Future<bool> isReady() async {
    try {
      if (!_isTrustedListener) return false;
      final response = await _dio.getUri<Object?>(
        _uri('/version'),
        options: _options,
      );
      final reply = response.data;
      return response.statusCode == 200 &&
          reply is Map<Object?, Object?> &&
          reply['version'] is String;
    } on DioException {
      return false;
    }
  }

  /// Текущие суммарные счётчики трафика или `null`, если ядро недоступно.
  Future<ClashTotals?> fetchTotals() async {
    try {
      if (!_isTrustedListener) return null;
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
      if (!_isTrustedListener) return false;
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
