/// Клиент системной службы Fetu: тот же контракт, что у [VpnMethodChannel].
library;

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../../constants/service_constants.dart';
import '../../constants/windows_core_constants.dart';
import '../../network/http_connection_pool.dart';
import '../vpn_method_channel.dart';
import '../windows/windows_core_config.dart';
import 'service_endpoint.dart';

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

  Timer? _poller;
  NativeVpnStatus _status = NativeVpnStatus.disconnected;
  NativeVpnMetrics? _lastMetrics;
  int? _lastDown;
  int? _lastUp;
  DateTime? _lastAt;
  bool _polling = false;
  int _activeOperations = 0;
  int _lastCoreErrorSeq = 0;
  bool _killSwitchEnabled = false;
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

  bool _serviceReachable = false;

  @override
  bool get supportsPostCrashKillSwitch => _serviceReachable;

  /// Установлена ли и отвечает ли служба.
  @override
  Future<bool> isVpnAvailable() async {
    final reply = await _tryRequest('GET', ServiceConstants.pingPath);
    _serviceReachable = reply != null && reply['core'] == true;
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
      _lastCoreErrorSeq = 0;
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
      _setStatus(NativeVpnStatus.connected);
      _startPolling();
    });
  }

  @override
  Future<void> disconnect() => _exclusive(() async {
        _setStatus(NativeVpnStatus.disconnecting);
        _stopPolling();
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
      _setStatus(NativeVpnStatus.connected);
      _startPolling();
    });
  }

  @override
  Future<NativeVpnStatus> getStatus() async {
    final reply = await _tryRequest('GET', ServiceConstants.statePath);
    if (reply != null) {
      _status = NativeVpnStatus.fromString(reply['status'] as String? ?? '');
      if (_status == NativeVpnStatus.connected) _startPolling();
    }
    return _status;
  }

  @override
  Future<NativeVpnMetrics?> getMetrics() async => _lastMetrics;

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
        _stopPolling();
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
  void dispose() {
    _stopPolling();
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
      return WindowsCoreConfig.adapt(configJson);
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

  void _startPolling() {
    if (_poller != null) return;
    _lastDown = null;
    _poller = Timer.periodic(
      ServiceConstants.pollInterval,
      (_) => unawaited(_poll()),
    );
  }

  void _stopPolling() {
    _poller?.cancel();
    _poller = null;
    _lastMetrics = null;
  }

  Future<void> _poll() async {
    if (_polling || _activeOperations > 0) return;
    _polling = true;
    try {
      final reply = await _tryRequest('GET', ServiceConstants.statePath);
      if (reply == null) return;
      final status =
          NativeVpnStatus.fromString(reply['status'] as String? ?? '');
      if (status == NativeVpnStatus.disconnected &&
          _status != NativeVpnStatus.disconnected) {
        _stopPolling();
        _setStatus(NativeVpnStatus.disconnected);
        return;
      }
      final coreSeq = (reply['coreErrorSeq'] as num?)?.toInt() ?? 0;
      final coreError = reply['coreError'] as String?;
      if (coreSeq > _lastCoreErrorSeq) {
        _lastCoreErrorSeq = coreSeq;
        if (coreError != null &&
            coreError.isNotEmpty &&
            !_errorController.isClosed) {
          _errorController.add(coreError);
        }
      }
      if (status == NativeVpnStatus.error && _status != NativeVpnStatus.error) {
        _stopPolling();
        if (!_errorController.isClosed) {
          final ksActive = reply['killSwitchActive'] == true ||
              reply['error'] == 'kill_switch_active';
          _errorController.add(
            ksActive
                ? 'kill_switch_active'
                : (reply['error'] as String? ?? 'core exited'),
          );
        }
        _setStatus(NativeVpnStatus.error);
        return;
      }
      _publishMetrics(reply);
    } finally {
      _polling = false;
    }
  }

  void _publishMetrics(Map<String, dynamic> reply) {
    final down = (reply['downloadBytes'] as num?)?.toInt() ?? 0;
    final up = (reply['uploadBytes'] as num?)?.toInt() ?? 0;
    final now = DateTime.now();
    var downSpeed = 0;
    var upSpeed = 0;
    final previousDown = _lastDown;
    final previousUp = _lastUp;
    final previousAt = _lastAt;
    if (previousDown != null && previousUp != null && previousAt != null) {
      final seconds =
          (now.difference(previousAt).inMilliseconds.clamp(1, 1 << 30)) / 1000;
      downSpeed = ((down - previousDown) / seconds).round().clamp(0, 1 << 40);
      upSpeed = ((up - previousUp) / seconds).round().clamp(0, 1 << 40);
    }
    _lastDown = down;
    _lastUp = up;
    _lastAt = now;
    final metrics = NativeVpnMetrics(
      uploadBytes: up,
      downloadBytes: down,
      uploadSpeed: upSpeed,
      downloadSpeed: downSpeed,
      ping: 0,
      timestamp: now,
    );
    _lastMetrics = metrics;
    if (!_metricsController.isClosed) _metricsController.add(metrics);
  }

  void _setStatus(NativeVpnStatus next) {
    _status = next;
    if (!_statusController.isClosed) _statusController.add(next);
  }
}
