part of 'protocol_health_monitor.dart';

extension ProtocolHealthMonitorLogs on ProtocolHealthMonitor {
  /// Подтверждает сбой канала реальной лёгкой пробой перед failover.
  ///
  /// Предупреждения ядра могут относиться к отдельному недоступному сайту,
  /// а не к самому туннелю. Если проба проходит, здоровье возвращается в
  /// `healthy`, и переключение протокола не выполняется.
  Future<bool> confirmCoreWarnFailure() async {
    final node = _monitoredNode;
    if (node == null) return true;
    if (_paused || _probesMuted) return false;
    final gen = _generation;
    try {
      final ok = await _runLightProbe(node);
      if (gen != _generation || _paused) return false;
      if (ok) {
        _coreWarnTimestamps.clear();
        _coreWarnOnlyDegraded = false;
        _coreWarnHealth = false;
        _updateHealth(ProtocolHealth.healthy);
        return false;
      }
      return true;
    } catch (_) {
      return true;
    }
  }

  /// Передаёт сообщение об ошибке ядра и обновляет здоровье при совпадении.
  ///
  /// Предупреждения ядра (`core_warn:*`) требуют минимум 2 срабатывания в
  /// коротком окне (15 с), чтобы единичный недоступный сайт не вызывал failover.
  void reportLogError(String log) {
    if (_probesMuted) return;
    final parsed = parseErrorFromLog(log);
    if (parsed == ProtocolHealth.unknown) return;
    if (log.toLowerCase().startsWith('core_warn:')) {
      final now = DateTime.now();
      _coreWarnTimestamps.removeWhere(
        (ts) => now.difference(ts) > ProtocolHealthMonitor._coreWarnWindow,
      );
      _coreWarnTimestamps.add(now);
      if (_coreWarnTimestamps.length <
          ProtocolHealthMonitor._minCoreWarnCountBeforeFail) {
        _coreWarnOnlyDegraded = true;
        _coreWarnHealth = true;
        _updateHealth(ProtocolHealth.degraded);
        return;
      }
      _coreWarnTimestamps.clear();
      _coreWarnOnlyDegraded = false;
      _coreWarnHealth = true;
      _updateHealth(parsed);
      return;
    }
    _coreWarnOnlyDegraded = false;
    _coreWarnHealth = false;
    _updateHealth(parsed);
  }

  /// Классифицирует текстовую ошибку или обезличенный код `core_warn:*` ядра.
  ProtocolHealth parseErrorFromLog(String log) {
    final lowerLog = log.toLowerCase();

    if (lowerLog == 'core_warn:handshake_timeout' ||
        lowerLog == 'core_warn:tls_error' ||
        lowerLog == 'core_warn:auth_failed' ||
        lowerLog == 'core_warn:connection_reset' ||
        lowerLog.contains('connection reset') ||
        (lowerLog.contains('timeout') && lowerLog.contains('handshake')) ||
        lowerLog.contains('tls handshake failure')) {
      return ProtocolHealth.blocked;
    }

    if (lowerLog == 'core_warn:network_unreachable' ||
        lowerLog == 'core_warn:route_failed' ||
        lowerLog.contains('connection refused') ||
        lowerLog.contains('no route to host') ||
        lowerLog.contains('network unreachable') ||
        lowerLog
            .contains(DiagnosticsConstants.trafficVerificationFailedError)) {
      return ProtocolHealth.failed;
    }

    if (lowerLog.contains('packet loss') ||
        lowerLog.contains('high latency') ||
        lowerLog.contains('unstable')) {
      return ProtocolHealth.degraded;
    }

    return ProtocolHealth.unknown;
  }
}
