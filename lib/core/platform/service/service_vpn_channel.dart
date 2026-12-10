/// Клиент системной службы Fetu: тот же контракт, что у [VpnMethodChannel].
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../../constants/service_constants.dart';
import '../../network/http_connection_pool.dart';
import '../vpn_method_channel.dart';
import 'service_endpoint.dart';
import 'service_event_stream.dart';
import 'service_http_transport.dart';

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
/// Конфигурация передаётся в память ядра через loopback-HTTP с токеном.
/// Служба меняет профиль внутри мьютекса и сохраняет статус подключения.
class ServiceVpnChannel implements VpnMethodChannel {
  final ServiceEndpoint? Function() _readEndpoint;
  final Dio _dio;

  final _statusController = StreamController<NativeVpnStatus>.broadcast();
  final _metricsController = StreamController<NativeVpnMetrics>.broadcast();
  final _errorController = StreamController<String>.broadcast();
  final _snapshotTracker = ServiceSnapshotTracker();
  late final ServiceHttpTransport _transport = ServiceHttpTransport(
    dio: _dio,
    readEndpoint: _readEndpoint,
  );

  late final ServiceEventStream _monitor = ServiceEventStream(
    dio: _dio,
    readEndpoint: _readEndpoint,
    fetchState: () => _transport.tryRequest('GET', ServiceConstants.statePath),
    shouldSkipSnapshot: () => _activeOperations > 0,
    onSnapshot: _applySnapshot,
  );

  NativeVpnStatus _status = NativeVpnStatus.disconnected;
  int _activeOperations = 0;
  bool _killSwitchEnabled = false;
  bool _serviceReachable = false;
  bool _killSwitchSupported = false;
  bool _suspended = false;
  ({String config, String coreName})? _lastGoodSession;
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
    _serviceReachable = reply?['core'] == true || _hasShoes(reply?['cores']);
    final ksRaw = reply?['killSwitchSupported'];
    _killSwitchSupported = ksRaw is bool ? ksRaw : Platform.isWindows;
    return _serviceReachable;
  }

  /// Проверяет, объявляет ли установленная служба рабочий модуль shoes.
  Future<bool> isShoesAvailable() async {
    final reply = await _tryRequest('GET', ServiceConstants.pingPath);
    return _hasShoes(reply?['cores']);
  }

  static bool _hasShoes(Object? raw) => raw is List && raw.contains('shoes');

  /// Права администратора не нужны: достаточно, чтобы служба была доступна.
  @override
  Future<bool> requestVpnPermission() async =>
      _readEndpoint() != null &&
      await _tryRequest('GET', ServiceConstants.pingPath) != null;

  @override
  Future<void> connect(
    String configJson, {
    bool? killSwitchEnabled,
    String coreName = VpnMethodChannel.defaultCoreName,
    List<String> includePackages = const <String>[],
    List<String> excludePackages = const <String>[],
  }) async {
    _validateJson(configJson, coreName);
    await _exclusive(() async {
      if (killSwitchEnabled != null) _killSwitchEnabled = killSwitchEnabled;
      _snapshotTracker.resetAll();
      _setStatus(NativeVpnStatus.connecting);
      try {
        await _post(
          ServiceConstants.connectPath,
          configJson,
          coreName: coreName,
        );
      } on Object {
        _setStatus(NativeVpnStatus.error);
        rethrow;
      }
      _lastGoodSession = (config: configJson, coreName: coreName);
      _setStatus(NativeVpnStatus.connected);
      _startMonitoring();
    });
  }

  @override
  Future<void> disconnect() => _exclusive(() async {
        _setStatus(NativeVpnStatus.disconnecting);
        _stopMonitoring();
        _lastGoodSession = null;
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
    String coreName = VpnMethodChannel.defaultCoreName,
    List<String> includePackages = const <String>[],
    List<String> excludePackages = const <String>[],
  }) async {
    _validateJson(configJson, coreName);
    await _exclusive(() async {
      if (killSwitchEnabled != null) _killSwitchEnabled = killSwitchEnabled;
      try {
        await _post(
          ServiceConstants.reloadPath,
          configJson,
          coreName: coreName,
        );
      } on VpnChannelException catch (e) {
        if (e.code != 'NOT_CONNECTED') rethrow;
        // Ядро упало, но WFP Kill Switch мог удержаться: восстанавливаемся через connect.
        await _post(
          ServiceConstants.connectPath,
          configJson,
          coreName: coreName,
        );
      }
      _lastGoodSession = (config: configJson, coreName: coreName);
      _setStatus(NativeVpnStatus.connected);
      _startMonitoring();
    });
  }

  @override
  Future<String?> getActiveTunnelCore() async {
    final coreName =
        (await _tryRequest('GET', ServiceConstants.statePath))?['coreName'];
    return coreName == 'shoes' || coreName == VpnMethodChannel.defaultCoreName
        ? coreName as String
        : null;
  }

  @override
  Future<NativeVpnStatus> getStatus() async {
    final reply = await _tryRequest('GET', ServiceConstants.statePath);
    if (reply != null) {
      _syncFromReply(reply);
      _status = NativeVpnStatus.fromString(reply['status'] as String? ?? '');
      if (_status == NativeVpnStatus.connected) _startMonitoring();
    } else {
      _serviceReachable = false;
    }
    return _status;
  }

  @override
  Future<NativeVpnMetrics?> getMetrics() async => _snapshotTracker.lastMetrics;

  /// У системной службы desktop нет системного уведомления Android — no-op.
  @override
  Future<void> updateNotificationSession(String sessionJson) async {}

  @override
  Future<bool> setKillSwitch(bool enabled) => _exclusive(() async {
        if (_readEndpoint() == null) {
          if (!enabled) _killSwitchEnabled = false;
          return false;
        }
        try {
          final reply = await _request(
            'POST',
            ServiceConstants.killSwitchPath,
            body: jsonEncode({'enabled': enabled}),
          );
          _killSwitchEnabled = enabled;
          final statusRaw = reply['status'];
          if (statusRaw is String) {
            final next = NativeVpnStatus.fromString(statusRaw);
            if (next != _status) _setStatus(next);
          }
          return true;
        } on VpnChannelException {
          return false;
        }
      });

  @override
  Future<bool> enterKillSwitchHold() => _exclusive(() async {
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
            _killSwitchEnabled = true;
            _stopMonitoring();
            _setStatus(NativeVpnStatus.error);
          }
          return active;
        } on VpnChannelException {
          return false;
        }
      });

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
  Future<bool?> getPhysicalInternetState() async => null;

  @override
  Future<VpnLockdownState?> getSystemVpnLockdown() async => null;

  @override
  Future<bool> openVpnSettings() async => false;

  @override
  Future<bool> resetConnections() => _exclusive(() async {
        if (_readEndpoint() == null) return false;
        try {
          final reply =
              await _request('POST', ServiceConstants.resetConnectionsPath);
          return reply['ok'] == true;
        } on VpnChannelException {
          return false;
        }
      });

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
        final fallback = _lastGoodSession;
        if (fallback == null) {
          _setStatus(NativeVpnStatus.error);
          return;
        }
        try {
          await _post(
            ServiceConstants.connectPath,
            fallback.config,
            coreName: fallback.coreName,
          );
          _setStatus(NativeVpnStatus.connected);
          _startMonitoring();
        } on Object {
          if (_killSwitchEnabled &&
              supportsPostCrashKillSwitch &&
              !_errorController.isClosed) {
            _errorController.add('kill_switch_active');
          }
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

  Future<T> _exclusive<T>(Future<T> Function() action) {
    final next = _operationChain.then((_) async {
      _activeOperations++;
      try {
        return await action();
      } finally {
        _activeOperations--;
      }
    });
    _operationChain = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> _post(
    String path,
    String? configJson, {
    String coreName = VpnMethodChannel.defaultCoreName,
  }) async {
    final reply = coreName == 'shoes'
        ? await _request(
            'POST',
            path,
            body: '{"config":$configJson,"killSwitch":$_killSwitchEnabled,'
                '"coreName":"shoes"}',
          )
        : await _transport.postCommand(
            path,
            configJson,
            killSwitch: _killSwitchEnabled,
            currentKillSwitchEnabled: _killSwitchEnabled,
          );
    _syncFromReply(reply);
    final status = reply['status'];
    if (status is String) _status = NativeVpnStatus.fromString(status);
  }

  void _syncFromReply(Map<String, dynamic> reply) {
    _serviceReachable = true;
    final ksSupportedRaw = reply['killSwitchSupported'];
    if (ksSupportedRaw is bool) {
      _killSwitchSupported = ksSupportedRaw;
    } else if (Platform.isWindows) {
      // Старые/тестовые ответы без поля на Windows совместимы с WFP Kill Switch.
      _killSwitchSupported = true;
    }
    final ksEnabledRaw = reply['killSwitchEnabled'];
    if (ksEnabledRaw is bool) {
      _killSwitchEnabled = ksEnabledRaw;
    } else if (reply['killSwitchActive'] == true) {
      _killSwitchEnabled = true;
    }
  }

  Future<Map<String, dynamic>?> _tryRequest(String method, String path) =>
      _transport.tryRequest(method, path);

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    String? body,
  }) =>
      _transport.request(method, path, body: body);

  void _validateJson(String configJson, String coreName) {
    if (coreName != 'shoes') return _transport.validateJson(configJson);
    try {
      if (jsonDecode(configJson) is Map<String, dynamic>) return;
    } on FormatException {
      // Сообщение парсера может содержать часть профиля с секретами.
    }
    throw const VpnChannelException(
      'Invalid JSON configuration for shoes',
      code: ServiceErrorCodes.invalidConfig,
    );
  }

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
    _syncFromReply(reply);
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
