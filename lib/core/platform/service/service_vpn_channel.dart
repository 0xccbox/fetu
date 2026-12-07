/// Клиент системной службы Fetu: тот же контракт, что у [VpnMethodChannel].
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../../constants/service_constants.dart';
import '../../constants/windows_core_constants.dart';
import '../../network/http_connection_pool.dart';
import '../vpn_method_channel.dart';
import '../windows/windows_core_config.dart';
import 'service_endpoint.dart';
import 'service_event_stream.dart';

/// Коды [VpnChannelException], которые возвращает клиент службы.
abstract final class ServiceErrorCodes {
  /// Служба не установлена или не запущена.
  static const String serviceUnavailable = 'VPN_CORE_UNAVAILABLE';

  /// Служба не нашла ядро.
  static const String coreNotFound = 'VPN_CORE_UNAVAILABLE';

  /// Конфигурация отклонена службой.
  static const String invalidConfig = 'INVALID_CONFIG';

  /// Ядро не запустилось.
  static const String startFailed = 'CORE_START_FAILED';
}

/// VPN-канал через системную службу: приложению не нужны права администратора.
///
/// Конфигурация уходит в службу по loopback-HTTP с токеном и попадает в ядро
/// через stdin (правило 33). `reloadConfig` — быстрая замена ядра внутри
/// мьютекса службы; статус `disconnected` при этом не публикуется.
class ServiceVpnChannel implements VpnMethodChannel {
  final ServiceEndpoint? Function() _readEndpoint;
  final Dio _dio;

  final _statusController = StreamController<NativeVpnStatus>.broadcast();
  final _metricsController = StreamController<NativeVpnMetrics>.broadcast();
  final _errorController = StreamController<String>.broadcast();
  final _snapshotTracker = ServiceSnapshotTracker();

  late final ServiceEventStream _monitor = ServiceEventStream(
    dio: _dio,
    readEndpoint: _readEndpoint,
    fetchState: () => _tryRequest('GET', ServiceConstants.statePath),
    shouldSkipSnapshot: () => _activeOperations > 0,
    onSnapshot: _applySnapshot,
  );

  NativeVpnStatus _status = NativeVpnStatus.disconnected;
  int _activeOperations = 0;
  bool _killSwitchEnabled = false;
  bool _serviceReachable = false;
  bool _killSwitchSupported = false;
  bool _suspended = false;
  String? _lastGoodConfig;
  Future<void> _operationChain = Future<void>.value();

  /// Создаёт канал; параметры нужны только для тестов.
  ServiceVpnChannel({ServiceEndpoint? Function()? readEndpoint, Dio? dio})
      : _readEndpoint = readEndpoint ?? readServiceEndpoint,
        _dio = dio ?? HttpConnectionPool.instance.client;

  /// Единственный экземпляр приложения.
  static final ServiceVpnChannel instance = ServiceVpnChannel();

  @override
  Stream<NativeVpnStatus> get statusStream => _statusController.stream;

  @override
  Stream<NativeVpnMetrics> get metricsStream => _metricsController.stream;

  @override
  Stream<String> get errorStream => _errorController.stream;

  @override
  bool get supportsPostCrashKillSwitch =>
      _serviceReachable && _killSwitchSupported;

  /// Установлена ли и отвечает ли служба.
  @override
  Future<bool> isVpnAvailable() async {
    final reply = await _tryRequest('GET', ServiceConstants.pingPath);
    _serviceReachable = reply != null && reply['core'] == true;
    final ksRaw = reply?['killSwitchSupported'];
    _killSwitchSupported = ksRaw is bool ? ksRaw : Platform.isWindows;
    return _serviceReachable;
  }

  /// Права администратора не нужны: достаточно, чтобы служба была доступна.
  @override
  Future<bool> requestVpnPermission() async =>
      _readEndpoint() != null &&
      await _tryRequest('GET', ServiceConstants.pingPath) != null;

  @override
  Future<void> connect(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    _validateJson(configJson);
    await _exclusive(() async {
      if (killSwitchEnabled != null) _killSwitchEnabled = killSwitchEnabled;
      _snapshotTracker.resetAll();
      _setStatus(NativeVpnStatus.connecting);
      try {
        await _post(
          ServiceConstants.connectPath,
          configJson,
          killSwitch: _killSwitchEnabled,
        );
      } on Object {
        _setStatus(NativeVpnStatus.error);
        rethrow;
      }
      _lastGoodConfig = configJson;
      _setStatus(NativeVpnStatus.connected);
      _startMonitoring();
    });
  }

  @override
  Future<void> disconnect() => _exclusive(() async {
        _setStatus(NativeVpnStatus.disconnecting);
        _stopMonitoring();
        _lastGoodConfig = null;
        try {
          await _post(ServiceConstants.disconnectPath, null);
        } on VpnChannelException catch (e) {
          // Служба недоступна: ядра, которым мы управляли, уже нет.
          if (e.code != ServiceErrorCodes.serviceUnavailable) rethrow;
        }
        _setStatus(NativeVpnStatus.disconnected);
      });

  @override
  Future<void> reloadConfig(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    _validateJson(configJson);
    await _exclusive(() async {
      if (killSwitchEnabled != null) _killSwitchEnabled = killSwitchEnabled;
      try {
        await _post(
          ServiceConstants.reloadPath,
          configJson,
          killSwitch: _killSwitchEnabled,
        );
      } on VpnChannelException catch (e) {
        if (e.code == 'NOT_CONNECTED') {
          // Ядро упало, но WFP Kill Switch мог удержаться: восстанавливаемся через connect.
          await _post(
            ServiceConstants.connectPath,
            configJson,
            killSwitch: _killSwitchEnabled,
          );
        } else {
          rethrow;
        }
      }
      _lastGoodConfig = configJson;
      _setStatus(NativeVpnStatus.connected);
      _startMonitoring();
    });
  }

  @override
  Future<NativeVpnStatus> getStatus() async {
    final reply = await _tryRequest('GET', ServiceConstants.statePath);
    if (reply != null) {
      final ksRaw = reply['killSwitchSupported'];
      if (ksRaw is bool) _killSwitchSupported = ksRaw;
      _status = NativeVpnStatus.fromString(reply['status'] as String? ?? '');
      if (_status == NativeVpnStatus.connected) _startMonitoring();
    }
    return _status;
  }

  @override
  Future<NativeVpnMetrics?> getMetrics() async => _snapshotTracker.lastMetrics;

  /// У системной службы desktop нет системного уведомления Android — no-op.
  @override
  Future<void> updateNotificationSession(String sessionJson) async {}

  @override
  Future<bool> setKillSwitch(bool enabled) async {
    _killSwitchEnabled = enabled;
    if (_readEndpoint() == null) return false;
    try {
      final reply = await _request(
        'POST',
        ServiceConstants.killSwitchPath,
        body: jsonEncode({'enabled': enabled}),
      );
      final statusRaw = reply['status'];
      if (statusRaw is String) {
        final next = NativeVpnStatus.fromString(statusRaw);
        if (next != _status) _setStatus(next);
      }
      return true;
    } on VpnChannelException {
      return false;
    }
  }

  @override
  Future<bool> enterKillSwitchHold() async {
    _killSwitchEnabled = true;
    if (_readEndpoint() == null) return false;
    try {
      final reply = await _request(
        'POST',
        ServiceConstants.killSwitchPath,
        body: jsonEncode({'enabled': true, 'hold': true}),
      );
      _serviceReachable = true;
      final active = reply['killSwitchActive'] == true ||
          reply['error'] == 'kill_switch_active';
      if (active) {
        _stopMonitoring();
        _setStatus(NativeVpnStatus.error);
      }
      return active;
    } on VpnChannelException {
      return false;
    }
  }

  @override
  Future<String?> getLastError() async {
    final reply = await _tryRequest('GET', ServiceConstants.statePath);
    if (reply == null) return null;
    if (reply['killSwitchActive'] == true ||
        reply['error'] == 'kill_switch_active') {
      return 'kill_switch_active';
    }
    return reply['error'] as String?;
  }

  @override
  Future<List<String>> getCoreLogs() async {
    final reply = await _tryRequest('GET', ServiceConstants.logsPath);
    final raw = reply?['logs'];
    if (raw is! List) return const <String>[];
    return raw.whereType<String>().toList(growable: false);
  }

  @override
  Future<bool?> probeTcpBypass({
    required String host,
    required int port,
    int timeoutMs = 2000,
  }) async {
    if (_readEndpoint() == null) return null;
    try {
      final reply = await _request(
        'POST',
        ServiceConstants.probePath,
        body: jsonEncode({
          'host': host,
          'port': port,
          'timeoutMs': timeoutMs,
        }),
      );
      if (reply['supported'] != true) return null;
      return reply['ok'] == true;
    } on VpnChannelException {
      return null;
    }
  }

  @override
  Future<bool> isUnderlyingCaptivePortal() async => false;

  @override
  Future<void> onSystemSuspend() async {
    _suspended = true;
    _stopMonitoring(clearMetrics: false);
  }

  @override
  Future<void> onSystemResume() => _exclusive(() async {
        _suspended = false;
        if (_status != NativeVpnStatus.connected) return;
        try {
          final reply = await _request('POST', ServiceConstants.wakePath);
          _applySnapshot(reply);
          if (_status == NativeVpnStatus.connected) _startMonitoring();
          return;
        } on VpnChannelException {
          // Старая версия службы без /v1/wake или ядро зависло: проверяем ниже.
        }
        final state = await _tryRequest('GET', ServiceConstants.statePath);
        if (state != null) {
          final status =
              NativeVpnStatus.fromString(state['status'] as String? ?? '');
          if (status == NativeVpnStatus.connected) {
            _applySnapshot(state);
            _startMonitoring();
            return;
          }
        }
        final fallback = _lastGoodConfig;
        if (fallback == null) {
          _setStatus(NativeVpnStatus.error);
          return;
        }
        try {
          await _post(
            ServiceConstants.connectPath,
            fallback,
            killSwitch: _killSwitchEnabled,
          );
          _setStatus(NativeVpnStatus.connected);
          _startMonitoring();
        } on Object {
          _setStatus(NativeVpnStatus.error);
        }
      });

  @override
  void dispose() {
    _stopMonitoring();
    _statusController.close();
    _metricsController.close();
    _errorController.close();
  }

  Future<void> _exclusive(Future<void> Function() action) {
    final next = _operationChain.then((_) async {
      _activeOperations++;
      try {
        await action();
      } finally {
        _activeOperations--;
      }
    });
    _operationChain = next.catchError((Object _) {});
    return next;
  }

  /// Применяет desktop-настройки TUN (имя, подсеть, маршруты `/1`):
  /// Android-значения конфликтуют с другими VPN-клиентами на ПК.
  String _forDesktop(String configJson) {
    try {
      return WindowsCoreConfig.adapt(
        configJson,
        strictRoute: _killSwitchEnabled ? true : null,
        tunInterfaceName: Platform.isMacOS ? '' : null,
      );
    } on FormatException catch (e) {
      throw VpnChannelException(
        'Invalid JSON configuration: ${e.message}',
        code: ServiceErrorCodes.invalidConfig,
      );
    }
  }

  void _validateJson(String configJson) {
    try {
      jsonDecode(configJson);
    } on FormatException catch (e) {
      throw VpnChannelException(
        'Invalid JSON configuration: ${e.message}',
        code: ServiceErrorCodes.invalidConfig,
      );
    }
  }

  Future<void> _post(
    String path,
    String? configJson, {
    bool? killSwitch,
  }) async {
    final String? body;
    if (configJson == null) {
      body = null;
    } else {
      final adapted = _forDesktop(configJson);
      body = killSwitch == null
          ? '{"config":$adapted}'
          : '{"config":$adapted,"killSwitch":$killSwitch}';
    }
    final reply = await _request('POST', path, body: body);
    final status = reply['status'];
    if (status is String) {
      _status = NativeVpnStatus.fromString(status);
    }
  }

  Future<Map<String, dynamic>?> _tryRequest(String method, String path) async {
    try {
      return await _request(method, path);
    } on VpnChannelException {
      return null;
    }
  }

  Future<Map<String, dynamic>> _request(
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
        'unauthorized' || 'forbidden' => ServiceErrorCodes.serviceUnavailable,
        _ => ServiceErrorCodes.startFailed,
      };

  void _startMonitoring() {
    if (_suspended) return;
    _snapshotTracker.resetMetrics(clearLast: false);
    _monitor.start();
  }

  void _stopMonitoring({bool clearMetrics = true}) {
    _monitor.stop();
    _snapshotTracker.resetMetrics(clearLast: clearMetrics);
  }

  void _applySnapshot(Map<String, dynamic> reply) {
    _snapshotTracker.processSnapshot(
      reply,
      currentStatus: _status,
      onKillSwitchSupported: (supported) => _killSwitchSupported = supported,
      onStatus: _setStatus,
      onError: (msg) {
        if (!_errorController.isClosed) _errorController.add(msg);
      },
      onMetrics: (metrics) {
        if (!_metricsController.isClosed) _metricsController.add(metrics);
      },
      onTerminalState: () => _stopMonitoring(),
    );
  }

  void _setStatus(NativeVpnStatus next) {
    _status = next;
    if (!_statusController.isClosed) _statusController.add(next);
  }
}
