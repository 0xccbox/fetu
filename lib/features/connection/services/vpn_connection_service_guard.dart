part of 'vpn_connection_service.dart';

extension VpnConnectionServiceGuard on VpnConnectionService {
  Future<void> engageKillSwitch() =>
      _operations.run(_platformBridge.engageKillSwitch);

  Future<void> suspendNativeKillSwitch(bool enabled) =>
      _operations.run(() => _platformBridge.suspendKillSwitch(enabled));

  Future<void> setKillSwitchEnabled(bool enabled) =>
      _operations.run(() => _platformBridge.setKillSwitchEnabled(enabled));

  Future<void> abortDeadTunnel() =>
      _operations.run(_platformBridge.abortDeadTunnel);

  Future<void> handleChannelsExhausted() => _operations.run(
        () => _platformBridge.handleChannelsExhausted(_killSwitchEnabled()),
      );

  Future<void> notifySystemSuspend() => _platformBridge.notifySystemSuspend();

  Future<void> notifySystemResume() => _platformBridge.notifySystemResume();

  Future<void> applyStrictIsolation({required bool enabled}) => _operations.run(
        () => _rulesSync.applyStrictIsolation(
          effectiveKillSwitch: _killSwitchEnabled(),
          enabled: enabled,
        ),
      );

  Future<void> applySplitRules({bool forceReload = false}) => _operations.run(
        () => _rulesSync.applyIfChanged(
          killSwitchEnabled: _killSwitchEnabled(),
          forceReload: forceReload,
        ),
      );
}
