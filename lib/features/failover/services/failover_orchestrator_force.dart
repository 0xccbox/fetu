part of 'failover_orchestrator.dart';

extension FailoverOrchestratorForce on FailoverOrchestrator {
  void bindSwitchHandler(ProtocolSwitchHandler handler) =>
      _onSwitchProtocol = handler;

  void bindChannelSwitchHandler(ChannelSwitchHandler handler) =>
      _onSwitchChannel = handler;

  void bindRelaySwitchHandler(RelayBackupSwitchHandler handler) =>
      _onSwitchBackupRelay = handler;

  void bindDeadEndHandler(ChannelsDeadEndHandler handler) =>
      _onDeadEnd = handler;

  void bindStealthEscalationHandler(StealthEscalationHandler handler) =>
      _onEscalateStealth = handler;

  void reportCoreError(String message) {
    if (_disposed || _networkUnavailable || isNetworkStabilizing) return;
    _healthMonitor.reportLogError(message);
  }

  Future<void> forceFailover() async {
    if (!_hasActiveSession) return;
    _endNetworkGracePeriod();
    _networkUnavailable = false;
    _healthMonitor.resumeMonitoring();
    await _performFailover(
      reason: FailoverReason.manual,
      health: ProtocolHealth.healthy,
    );
  }
}
