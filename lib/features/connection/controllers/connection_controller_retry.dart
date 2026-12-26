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

  /// Мгновенно отменяет идущее подключение или подготовку маршрута из UI.
  ///
  /// Сбрасывает флаги занятости сразу, останавливает нативное ядро в обход
  /// очереди и не выставляет ошибку (это осознанный выбор пользователя).
  Future<void> cancelConnecting() async {
    _cancelGeneration++;
    _startToken++;
    _preparing = false;
    _starting = false;
    _errorMessage = null;
    _errorCode = null;
    _pendingCoreErrorCode = null;
    _lastConnectAttempt = null;
    _notifyRetryChanged();
    await _service.cancelConnecting();
  }

  /// Подключает выбранный узел; [origin] используется только для индикации.
  Future<void> connectFromSelection(
    ServerNode Function() resolveNode, {
    List<ServerNode> Function()? resolveCandidates,
    List<ServerNode> Function()? resolveRelays,
    Object? origin,
    bool isSmart = false,
    String? smartReason,
  }) async {
    if (state.isActive || state.isTransitioning || _starting) return;
    final token = ++_startToken;
    _starting = true;
    try {
      final ServerNode node;
      final List<ServerNode> candidates;
      final List<ServerNode> relays;
      try {
        node = resolveNode();
        candidates = resolveCandidates?.call() ?? const <ServerNode>[];
        relays = resolveRelays?.call() ?? const <ServerNode>[];
      } catch (e) {
        _errorMessage = null;
        _errorCode = ConnectionError.connectFailed;
        if (kDebugMode) {
          debugPrint('[ConnectionController] invalid node: ${e.runtimeType}');
        }
        _notifyRetryChanged();
        return;
      }
      await connect(
        node,
        origin: origin,
        isSmart: isSmart,
        smartReason: smartReason,
        fallbackNodes: candidates,
        relayCandidates: relays,
      );
    } catch (_) {
      // connect уже выставил локализуемый код ошибки.
    } finally {
      // Токен защищает от гонки: поздний конец отменённой попытки не должен
      // снимать флаг у новой, уже начавшейся.
      if (token == _startToken) _starting = false;
    }
  }

  /// Сообщает сторожу подключения, на переднем ли плане приложение.
  ///
  /// В фоне (системный диалог разрешения VPN на Android) время ожидания не
  /// считается: иначе сторож оборвал бы подключение при открытом диалоге.
  void setAppInForeground(bool inForeground) =>
      _service.setConnectWatchdogSuspended(!inForeground);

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
