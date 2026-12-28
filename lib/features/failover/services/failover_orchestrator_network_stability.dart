part of 'failover_orchestrator.dart';

/// Окно устаканивания сети при переходе между сетями и после перезагрузки конфига.
extension FailoverOrchestratorNetworkStability on FailoverOrchestrator {
  bool get _isNetworkStabilizing =>
      _handoverGraceUntil != null &&
      DateTime.now().isBefore(_handoverGraceUntil!);

  void _beginNetworkGracePeriod() {
    final grace = _networkHandoverGrace;
    _handoverGraceUntil = DateTime.now().add(grace);
    _healthMonitor.resumeMonitoring();
    _healthMonitor.deferProbes(grace);
    _graceTimer?.cancel();
    _graceTimer = Timer(grace, () {
      if (_disposed) return;
      _handoverGraceUntil = null;
      _graceTimer = null;
      if (!_hasActiveSession || _networkUnavailable) return;
      _healthMonitor.clearDeferredProbes();
      unawaited(_healthMonitor.checkNow());
    });
  }

  void _endNetworkGracePeriod() {
    _graceTimer?.cancel();
    _graceTimer = null;
    _handoverGraceUntil = null;
    _healthMonitor.clearDeferredProbes();
  }

  /// Снимает флаг потери сети и запускает проверку здоровья после окна
  /// устаканивания — когда мост уже перебиндил сокеты и сделал `resetNetwork`.
  void onNetworkRestored({bool triggerImmediateCheck = true}) {
    if (_disposed) return;
    _networkUnavailable = false;
    _deadEnd.reset();
    _failedProtocols.clear();
    _failedChannelKeys.clear();
    _canWrapAfterRelaySwitch = false;
    _safeNotify();
    if (_currentProtocol == null || _currentNode == null) return;
    if (_isNetworkStabilizing) return;
    if (triggerImmediateCheck) {
      _beginNetworkGracePeriod();
    } else {
      _endNetworkGracePeriod();
      _healthMonitor.resumeMonitoring();
    }
  }

  /// Сообщает, что мост сменил физический путь (Wi-Fi ↔ LTE): открывает окно
  /// стабилизации, чтобы перебор протоколов не сработал на старых сокетах.
  void notifyPhysicalPathChanged() {
    if (_disposed || !_hasActiveSession) return;
    _failedProtocols.clear();
    _failedChannelKeys.clear();
    _beginNetworkGracePeriod();
  }

  Future<void> handleNetworkChange({
    ProtocolType? preferredProtocol,
    String? preferredChannelKey,
    bool forceTcp = false,
  }) async {
    if (!_hasActiveSession || _isFailoverInProgress) return;
    final target = FailoverChannelSelector.resolveNetworkTarget(
      currentProtocol: _currentProtocol!,
      currentChannelKey: _currentChannelKey,
      availableCandidates: _availableCandidates,
      availableProtocols: _availableProtocols,
      preferredProtocol: preferredProtocol,
      preferredChannelKey: preferredChannelKey,
      currentEntryId: _currentNode?.entryId,
    );
    if (target != null) {
      final gen = _startGeneration;
      Future<bool> action() async {
        try {
          final key = await FailoverChannelSelector.switchDirectly(
            target: target.protocol,
            channelKey: target.channelKey,
            availableCandidates: _availableCandidates,
            onSwitchProtocol: _onSwitchProtocol,
            onSwitchChannel: _onSwitchChannel,
          );
          if (!_isSessionCurrent(gen) || key == null || _networkUnavailable) {
            return false;
          }
          _applyChannelSwitch(
            from: _currentProtocol!,
            to: target.protocol,
            channelKey: key,
            reason: FailoverReason.networkChange,
            health: ProtocolHealth.healthy,
          );
          return true;
        } catch (_) {
          return false;
        }
      }

      final switcher = _batchRunner;
      if (switcher != null) {
        await switcher(action);
      } else {
        await _runFailoverGuard<bool>(false, action);
      }
    } else if (forceTcp && _strategy.isUdpProtocol(_currentProtocol!)) {
      await _performFailover(
        reason: FailoverReason.networkChange,
        health: ProtocolHealth.degraded,
        forceTcp: true,
      );
    }
  }
}
