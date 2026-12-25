part of 'tunnel_status_coordinator.dart';

extension TunnelStatusCoordinatorLifecycle on TunnelStatusCoordinator {
  /// Завершает подключение мок-режима (без нативного ядра, верификации
  /// и замеров задержки: сэмплер запускает реальные таймеры).
  void completeMockConnected() {
    if (_disposed) return;
    set(ConnectionState.connected);
    _connectionStart ??= DateTime.now();
    _flushPendingRules();
  }

  /// Синхронизирует состояние при старте сервиса.
  Future<void> syncInitialState(VpnMethodChannel channel) =>
      _sessionSync.syncInitialState(channel);

  /// Повторно сверяет состояние с нативным сервисом (например, при возврате из фона).
  Future<bool> syncWithNativeState(VpnMethodChannel channel) =>
      _sessionSync.syncWithNativeState(channel);

  /// Проверяет трафик кандидата failover за заданный бюджет без смены статуса.
  Future<bool> probeCandidateTraffic(Duration timeout, int attempts) async {
    final verifier = _connectivityVerifier;
    if (verifier == null || attempts <= 0) return true;
    for (var i = 0; i < attempts; i++) {
      if (await verifier.probeOnce(timeout)) return true;
    }
    return false;
  }
}
