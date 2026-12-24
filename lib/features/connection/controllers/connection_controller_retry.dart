part of 'connection_controller.dart';

/// Ошибки и повтор последнего подключения в [ConnectionController].
extension ConnectionControllerRetry on ConnectionController {
  /// Можно ли повторить последнее подключение одной кнопкой.
  bool get canRetryLastConnection {
    final code = _errorCode;
    return _lastConnectAttempt != null &&
        code != null &&
        code != ConnectionError.killSwitchActive &&
        !state.isActive &&
        !state.isTransitioning &&
        !_starting;
  }

  /// Снимок последней попытки подключения (нужен кнопке «Починить»).
  ConnectionRetryAttempt? get lastConnectAttempt => _lastConnectAttempt;

  /// Повторяет последнее подключение с теми же узлом, каналами и параметрами.
  Future<void> retryLastConnection() async {
    final attempt = _lastConnectAttempt;
    if (attempt == null || !canRetryLastConnection) return;
    clearError();
    await connectFromSelection(
      () => attempt.node,
      resolveCandidates: () => attempt.fallbackNodes,
      resolveRelays: () => attempt.relayCandidates,
      origin: attempt.origin,
      isSmart: attempt.isSmart,
      smartReason: attempt.smartReason,
    );
  }

  /// Можно ли предложить «Починить»: есть ошибка, нет другой операции и
  /// известен хотя бы один узел для повторной попытки.
  ///
  /// Не завязано на [lastConnectAttempt]: после live-переключения или
  /// восстановленной сессии сервис уже знает текущий узел, хотя снимок первой
  /// попытки устарел.
  bool get canStartConnectionFix {
    final code = _errorCode;
    return code != null &&
        code != ConnectionError.killSwitchActive &&
        !state.isActive &&
        !state.isTransitioning &&
        !_starting &&
        (currentNode != null || _lastConnectAttempt != null);
  }

  /// Повторяет подключение с явно заданными узлом и каналами.
  ///
  /// Нужен «Починить»: текущий узел и каналы берутся из актуальной сессии, а
  /// не из устаревшего снимка первой попытки. Сорвавшийся канал в порядок
  /// кандидатов не попадает; релеи, origin и признак умного выбора
  /// сохраняются из последней попытки.
  Future<void> retryWithSelection(
    ServerNode node,
    List<ServerNode> candidates,
  ) async {
    if (!canStartConnectionFix || candidates.isEmpty) return;
    final attempt = _lastConnectAttempt;
    clearError();
    await connectFromSelection(
      () => node,
      resolveCandidates: () => candidates,
      resolveRelays: () => attempt?.relayCandidates ?? const <ServerNode>[],
      origin: attempt?.origin,
      isSmart: attempt?.isSmart ?? false,
      smartReason: attempt?.smartReason,
    );
  }

  /// Сбрасывает ошибку последнего подключения (кроме активного Kill Switch).
  void clearError() {
    if (_errorCode == ConnectionError.killSwitchActive ||
        _service.isKillSwitchActive) {
      return;
    }
    _service.clearError();
    if (_errorCode != null || _errorMessage != null) {
      _errorCode = null;
      _errorMessage = null;
      _pendingCoreErrorCode = null;
      _notifyRetryChanged();
    }
  }
}

void _recordFailure(
  ConnectionController controller,
  String message,
  Object error,
  String debugTag,
) {
  controller._errorMessage = message;
  controller._errorCode = controller._service.isKillSwitchActive
      ? ConnectionError.killSwitchActive
      : ConnectionErrorMapper.codeFor(error);
  // Правило 16: в логи не попадают адреса/URL — только тип ошибки.
  if (kDebugMode) {
    debugPrint(
      '[ConnectionController] $debugTag: ${error.runtimeType}',
    );
  }
}
