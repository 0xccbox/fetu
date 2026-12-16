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
