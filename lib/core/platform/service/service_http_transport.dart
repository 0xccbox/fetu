/// HTTP/JSON-транспорт клиента системной службы (выделен из [ServiceVpnChannel],
/// AGENTS.md №1).
library;

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../../constants/service_constants.dart';
import '../../constants/windows_core_constants.dart';
import '../vpn_method_channel.dart';
import '../windows/windows_core_config.dart';
import 'service_endpoint.dart';
import 'service_vpn_channel.dart';

/// Выполняет авторизованные запросы к loopback-HTTP API системной службы.
class ServiceHttpTransport {
  /// Создаёт транспорт поверх общего [Dio] и провайдера [readEndpoint].
  const ServiceHttpTransport({
    required Dio dio,
    required ServiceEndpoint? Function() readEndpoint,
  })  : _dio = dio,
        _readEndpoint = readEndpoint;

  final Dio _dio;
  final ServiceEndpoint? Function() _readEndpoint;

  /// Проверяет корректность JSON-конфигурации перед отправкой в службу.
  void validateJson(String configJson) {
    try {
      jsonDecode(configJson);
    } on FormatException catch (e) {
      throw VpnChannelException(
        'Invalid JSON configuration: ${e.message}',
        code: ServiceErrorCodes.invalidConfig,
      );
    }
  }

  /// Адаптирует конфиг для desktop-службы (`strictRoute` и имя TUN на macOS).
  String adaptForDesktop(String configJson, {required bool killSwitchEnabled}) {
    try {
      return WindowsCoreConfig.adapt(
        configJson,
        // На Linux строгий маршрут обязателен всегда: иначе ICMP и часть
        // сокетов обходят туннель. На Windows его включает только Kill Switch.
        strictRoute: Platform.isLinux || killSwitchEnabled ? true : null,
        tunInterfaceName: Platform.isMacOS ? '' : null,
      );
    } on FormatException catch (e) {
      throw VpnChannelException(
        'Invalid JSON configuration: ${e.message}',
        code: ServiceErrorCodes.invalidConfig,
      );
    }
  }

  /// Отправляет `POST`-команду с опциональной конфигурацией и флагом Kill Switch.
  Future<Map<String, dynamic>> postCommand(
    String path,
    String? configJson, {
    bool? killSwitch,
    required bool currentKillSwitchEnabled,
  }) async {
    final String? body;
    if (configJson == null) {
      body = null;
    } else {
      final adapted = adaptForDesktop(
        configJson,
        killSwitchEnabled: currentKillSwitchEnabled,
      );
      body = killSwitch == null
          ? '{"config":$adapted}'
          : '{"config":$adapted,"killSwitch":$killSwitch}';
    }
    return request('POST', path, body: body);
  }

  /// Выполняет запрос к службе, возвращая `null` при ошибке транспорта.
  Future<Map<String, dynamic>?> tryRequest(String method, String path) async {
    try {
      return await request(method, path);
    } on VpnChannelException {
      return null;
    }
  }

  /// Выполняет авторизованный HTTP-запрос к loopback-порту службы.
  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    String? body,
  }) async {
    final endpoint = _readEndpoint();
    if (endpoint == null) {
      throw const VpnChannelException(
        'Fetu service is not installed or not running',
        code: ServiceErrorCodes.serviceUnavailable,
      );
    }
    final isCoreOperation = path == ServiceConstants.connectPath ||
        path == ServiceConstants.reloadPath;
    final timeout = isCoreOperation
        ? ServiceConstants.coreOperationTimeout
        : ServiceConstants.requestTimeout;
    try {
      final response = await _dio.request<Object?>(
        'http://${WindowsCoreConstants.clashHost}:${endpoint.port}$path',
        data: body,
        options: Options(
          method: method,
          followRedirects: false,
          headers: {
            'Authorization': 'Bearer ${endpoint.token}',
            if (body != null) 'Content-Type': 'application/json',
          },
          sendTimeout: timeout,
          receiveTimeout: timeout,
          responseType: ResponseType.json,
          validateStatus: (_) => true,
        ),
      );
      final data = response.data;
      final map = data is Map<String, dynamic> ? data : <String, dynamic>{};
      final code = response.statusCode ?? 0;
      if (code >= 200 && code < 300) return map;
      throw VpnChannelException(
        'Service rejected the request',
        code: _codeFor(map['error'] as String?),
      );
    } on DioException {
      throw const VpnChannelException(
        'Fetu service is not reachable',
        code: ServiceErrorCodes.serviceUnavailable,
      );
    }
  }

  static String _codeFor(String? serviceCode) => switch (serviceCode) {
        'core_not_found' => ServiceErrorCodes.coreNotFound,
        'invalid_config' => ServiceErrorCodes.invalidConfig,
        'already_connected' => 'ALREADY_CONNECTED',
        'not_connected' => 'NOT_CONNECTED',
        'kill_switch_active' => 'KILL_SWITCH_ACTIVE',
        'unauthorized' ||
        'forbidden' ||
        'service_stopping' =>
          ServiceErrorCodes.serviceUnavailable,
        _ => ServiceErrorCodes.startFailed,
      };
}
