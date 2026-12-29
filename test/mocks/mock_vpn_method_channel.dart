/// Мокированная реализация VPN Platform Channel для unit тестов.
library;

import 'dart:async';

import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:flutter/services.dart';

/// Mock реализация VpnMethodChannel для тестирования без нативного кода.
class MockVpnMethodChannel implements VpnMethodChannel {
  bool _isConnected = false;
  bool _inKillSwitchHold = false;
  bool _simulatedError = false;
  String? _lastError;
  String? _currentConfig;

  /// Сколько раз вызывался reloadConfig (для проверок в тестах).
  int reloadCalls = 0;

  /// Сколько раз вызывался disconnect (для Zero-Drop проверок).
  int disconnectCalls = 0;

  bool _failNextConnect = false;

  /// Заставляет следующий вызов [connect] упасть с ошибкой ядра.
  void failNextConnect() {
    _failNextConnect = true;
  }

  /// Отправляет подписчикам произвольный нативный статус (для тестов гонок,
  /// например «поздний connected после отмены»).
  void emitNativeStatus(NativeVpnStatus status) =>
      _statusController.add(status);

  final _statusController = StreamController<NativeVpnStatus>.broadcast();
  final _metricsController = StreamController<NativeVpnMetrics>.broadcast();
  final _errorController = StreamController<String>.broadcast();
  final _physicalNetworkController =
      StreamController<PhysicalNetworkChange>.broadcast();

  @override
  Stream<NativeVpnStatus> get statusStream => _statusController.stream;

  @override
  Stream<NativeVpnMetrics> get metricsStream => _metricsController.stream;

  @override
  Stream<String> get errorStream => _errorController.stream;

  @override
  Stream<PhysicalNetworkChange> get physicalNetworkStream =>
      _physicalNetworkController.stream;

  @override
  Future<bool> isVpnAvailable() async => true;

  @override
  Future<bool> requestVpnPermission() async => true;

  /// Текущее состояние Kill Switch в моке (для проверок в тестах).
  bool killSwitchEnabled = false;

  /// Счётчик вызовов `probeTcpBypass` (для проверок в тестах).
  int probeTcpBypassCalls = 0;

  /// Счётчик вызовов `resetConnections` (для проверок в тестах).
  int resetConnectionsCalls = 0;

  @override
  Future<void> connect(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    if (_failNextConnect) {
      _failNextConnect = false;
      throw PlatformException(
        code: 'CONNECT_FAILED',
        message: 'simulated connect failure',
      );
    }
    if (_isConnected) {
      throw PlatformException(
        code: 'ALREADY_CONNECTED',
        message: 'VPN already connected',
      );
    }

    if (killSwitchEnabled != null) {
      this.killSwitchEnabled = killSwitchEnabled;
    }
    _inKillSwitchHold = false;
    _simulatedError = false;
    _lastError = null;
    _currentConfig = configJson;

    // Симуляция подключения
    _statusController.add(NativeVpnStatus.connecting);
    await Future.delayed(const Duration(milliseconds: 100));
    _isConnected = true;
    _statusController.add(NativeVpnStatus.connected);
  }

  @override
  Future<void> disconnect() async {
    if (!_isConnected && !_simulatedError && !_inKillSwitchHold) {
      return;
    }

    disconnectCalls++;

    // Симуляция отключения
    _statusController.add(NativeVpnStatus.disconnecting);
    await Future.delayed(const Duration(milliseconds: 50));
    _isConnected = false;
    _inKillSwitchHold = false;
    _simulatedError = false;
    _lastError = null;
    _currentConfig = null;
    _statusController.add(NativeVpnStatus.disconnected);
  }

  @override
  Future<void> reloadConfig(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    if (!_isConnected) {
      throw PlatformException(
        code: 'NOT_CONNECTED',
        message: 'VPN not connected, nothing to reload',
      );
    }

    if (killSwitchEnabled != null) {
      this.killSwitchEnabled = killSwitchEnabled;
    }
    // Zero-Drop Live Reload: конфигурация меняется, статус не трогаем.
    _currentConfig = configJson;
    reloadCalls++;
  }

  @override
  Future<NativeVpnStatus> getStatus() async {
    if (_simulatedError) return NativeVpnStatus.error;
    return _isConnected
        ? NativeVpnStatus.connected
        : NativeVpnStatus.disconnected;
  }

  /// Последний JSON-снимок сессии, переданный в уведомление (для тестов).
  String? lastNotificationSession;

  /// Сколько раз обновлялись данные уведомления.
  int notificationSessionCalls = 0;

  @override
  Future<void> updateNotificationSession(String sessionJson) async {
    lastNotificationSession = sessionJson;
    notificationSessionCalls++;
  }

  /// Последнее значение «трафик ещё проверяется» для системной шторки.
  bool trafficVerificationPending = false;

  /// Сколько раз сообщали Android о проверке трафика.
  int trafficVerificationCalls = 0;

  @override
  Future<void> setTrafficVerificationPending(bool pending) async {
    trafficVerificationPending = pending;
    trafficVerificationCalls++;
  }

  @override
  bool get supportsPostCrashKillSwitch => true;

  @override
  Future<bool> setKillSwitch(bool enabled) async {
    killSwitchEnabled = enabled;
    if (!enabled) {
      _simulatedError = false;
      _lastError = null;
    }
    return true;
  }

  @override
  Future<bool> enterKillSwitchHold() async {
    if (!killSwitchEnabled && !_isConnected) return false;
    _isConnected = false;
    _inKillSwitchHold = true;
    _simulatedError = true;
    _lastError = 'kill_switch_active';
    killSwitchEnabled = true;
    return true;
  }

  @override
  Future<String?> getLastError() async =>
      _lastError ??
      (killSwitchEnabled && !_isConnected ? 'kill_switch_active' : null);

  @override
  Future<bool?> probeTcpBypass({
    required String host,
    required int port,
    int timeoutMs = 2000,
  }) async {
    probeTcpBypassCalls++;
    return null;
  }

  @override
  Future<bool?> probeTlsBypass({
    required String host,
    required int port,
    required String sni,
    int timeoutMs = 2000,
  }) async =>
      null;
  @override
  Future<bool> isUnderlyingCaptivePortal() async => false;

  /// Настраиваемое состояние интернета по данным ОС (null — «не знаю»).
  bool? physicalInternetState;

  @override
  Future<bool?> getPhysicalInternetState() async => physicalInternetState;

  /// Настраиваемый статус системной блокировки (null — «платформа без неё»).
  VpnLockdownState? systemVpnLockdown;

  @override
  Future<VpnLockdownState?> getSystemVpnLockdown() async => systemVpnLockdown;

  @override
  Future<bool> openVpnSettings() async => false;

  @override
  Future<String?> getNativeLibraryDir() async => null;

  @override
  Future<List<String>> getCoreLogs() async => const <String>[];

  @override
  Future<void> onSystemSuspend() async {}

  @override
  Future<void> onSystemResume() async {}

  @override
  Future<bool> resetConnections() async {
    resetConnectionsCalls++;
    return _isConnected;
  }

  /// Эмитит нативное событие физической сети (для тестов).
  void simulatePhysicalNetwork(PhysicalNetworkChange change) {
    _physicalNetworkController.add(change);
  }

  @override
  Future<NativeVpnMetrics?> getMetrics() async {
    if (!_isConnected) {
      return null;
    }

    // Симуляция реальных метрик
    return NativeVpnMetrics(
      uploadBytes: 5 * 1024 * 1024, // 5 MB
      downloadBytes: 10 * 1024 * 1024, // 10 MB
      uploadSpeed: 512 * 1024, // 512 KB/s
      downloadSpeed: 1024 * 1024, // 1 MB/s
      ping: 50, // 50 ms
      timestamp: DateTime.now(),
    );
  }

  @override
  void dispose() {
    _statusController.close();
    _metricsController.close();
    _errorController.close();
    _physicalNetworkController.close();
  }

  // Утилитные методы для тестирования

  /// Симулирует ошибку VPN
  void simulateError(String error) {
    _simulatedError = true;
    _lastError = error;
    _errorController.add(error);
    _statusController.add(NativeVpnStatus.error);
  }

  /// Симулирует обновление метрик
  void simulateMetricsUpdate(NativeVpnMetrics metrics) {
    _metricsController.add(metrics);
  }

  /// Проверяет, была ли установлена конфигурация
  bool get hasConfig => _currentConfig != null;

  /// Получает текущую конфигурацию (для проверки в тестах)
  String? get currentConfig => _currentConfig;
}
