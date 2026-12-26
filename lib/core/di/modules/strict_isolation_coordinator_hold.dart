part of 'strict_isolation_coordinator.dart';

extension _StrictIsolationCoordinatorHold on StrictIsolationCoordinator {
  Future<void> _engageIpMismatchHold({
    required ExitNetworkIdentity previous,
    required ExitNetworkIdentity current,
    required int expectedProbeGen,
    required String? nodeId,
  }) async {
    _stopRecheckTimer();
    _captureActiveSelection();
    final mismatch = ExitIpMismatch(
      previous: previous,
      current: current,
      detectedAt: DateTime.now(),
    );
    _ipMismatch = mismatch;
    _log(
      'exit_changed ${previous.countryCode}->${current.countryCode}',
      CoreLogLevel.warn,
    );
    _rebuildReadiness();
    await _failover.stop();
    if (_disposed ||
        expectedProbeGen != _probeGeneration ||
        !pinExitIp ||
        _ipMismatch != mismatch ||
        _vpnService.currentNode?.id != nodeId ||
        _vpnService.currentState != ConnectionState.connected) {
      return;
    }
    await _vpnService.engageKillSwitch();
  }

  void _captureActiveSelection() {
    final node = _vpnService.currentNode;
    if (node == null) return;
    _heldNode = node;
    _heldCandidates = List.unmodifiable(_vpnService.protocolCandidates);
    _heldRelays = List.unmodifiable(_vpnService.relayCandidates);
    _heldIsSmart = _vpnService.isSmartSession;
    _heldSmartReason = _vpnService.smartReason;
  }

  void _clearHeldSession() {
    _heldNode = null;
    _heldCandidates = const <ServerNode>[];
    _heldRelays = const <ServerNode>[];
    _heldIsSmart = false;
    _heldSmartReason = null;
  }

  Future<void> _releaseMismatchHold() async {
    if (_isHandlingMismatchAction ||
        _vpnService.currentState != ConnectionState.error ||
        !_vpnService.isKillSwitchActive) {
      return;
    }
    _isHandlingMismatchAction = true;
    try {
      await _connection.disconnect();
    } finally {
      _isHandlingMismatchAction = false;
    }
  }
}
