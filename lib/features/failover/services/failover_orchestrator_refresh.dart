part of 'failover_orchestrator.dart';

/// Готовит монитор, беря порт canary из цели, а не из чужого списка кандидатов.
void _prepareInitialHealthSession({
  required ProtocolHealthMonitor monitor,
  required ServerNode initialNode,
  required List<ServerNode>? availableCandidates,
  required int? canaryTcpPort,
  required bool startTimer,
}) {
  final target = FailoverChannelSelector.resolveCanaryTarget(
    availableCandidates,
    entryId: initialNode.entryId,
  );
  monitor.prepareSession(
    initialNode,
    canaryTcpPort: target == null ? canaryTcpPort : null,
    canaryTarget: target,
    startTimer: startTimer,
  );
}

/// Точечное обновление сессии после синхронизации подписки.
extension FailoverOrchestratorRefresh on FailoverOrchestrator {
  /// Актуальна ли ещё сессия, для которой захвачено поколение [generation].
  bool _isSessionCurrent(int generation) =>
      !_disposed && generation == _startGeneration && _hasActiveSession;

  /// Применяет новые кандидаты, не перезапуская монитор и не сбрасывая паузу сети.
  ///
  /// Возвращает `false`, если прямо сейчас идёт failover: вызывающий код должен
  /// дождаться его завершения и повторить обновление. Иначе старый failover мог бы
  /// перезаписать уже обновлённую сессию.
  bool refreshSessionIfIdle({
    required ServerNode node,
    required List<ProtocolType> availableProtocols,
    required List<ServerNode> availableCandidates,
  }) {
    if (_disposed) return true;
    if (_isFailoverInProgress) return false;
    _currentNode = node;
    _currentProtocol = node.protocol;
    _currentChannelKey = node.candidateKey;
    _availableProtocols = availableProtocols;
    _availableCandidates = availableCandidates;
    _healthMonitor.updateMonitoredNode(node);
    _healthMonitor.updateCanaryTarget(
      FailoverChannelSelector.resolveCanaryTarget(
        availableCandidates,
        entryId: node.entryId,
      ),
    );
    return true;
  }
}
