part of 'vpn_connection_service.dart';

/// Внутренние операции [VpnConnectionService]: запуск ядра, отмена и сторож
/// зависшего подключения. Публичные переопределяемые методы остаются в классе.
extension VpnConnectionServiceOps on VpnConnectionService {
  /// Текущий статус внешнего модуля (для диагностики/UI).
  TransportModuleStatus? moduleStatus(String moduleId) =>
      _config.moduleCoordinator?.controller.statusOf(moduleId);

  void _handleModuleStatus(TransportModuleStatus status) {
    if (_disposed || status.state != TransportModuleState.failed) return;
    final node = _currentNode;
    final relay = _relayResolver.currentRelayNode;
    bool affected(ServerNode? candidate) {
      if (candidate == null || !candidate.isModuleTransport) return false;
      final descriptor = candidate.protocol.transportDescriptor;
      return (descriptor.moduleId ?? descriptor.id) == status.moduleId;
    }

    if (!affected(node) && !affected(relay)) return;
    if (_status.current != ConnectionState.connected) return;
    unawaited(_config.stopAllModules());
    if (_killSwitchEnabled()) {
      unawaited(_platformBridge.engageKillSwitch());
    } else {
      _status.set(ConnectionState.error);
      // Не оставляем TUN с мёртвым loopback SOCKS5: закрываем его, сохраняя error.
      unawaited(_platformBridge.abortDeadTunnel());
    }
  }

  void _adoptNodeAndCandidates(ServerNode? node, List<ServerNode> candidates) {
    _currentNode = node;
    _protocolCandidates = candidates;
  }

  void _completeDisconnect() {
    _status.set(ConnectionState.disconnected);
    _resetTunnelState();
  }

  void _resetTunnelState({bool clearCandidates = true}) {
    unawaited(_config.stopAllModules());
    _config.resetApplied();
    _status.resetMetrics();
    _currentNode = null;
    _status.setSmartSession(isSmart: false);
    if (clearCandidates) _protocolCandidates = const <ServerNode>[];
    _relayResolver.clear();
  }

  /// Пауза сторожа, пока приложение в фоне (системный диалог разрешения VPN).
  void setConnectWatchdogSuspended(bool suspended) =>
      _status.setWatchdogSuspended(suspended);

  /// Прерывает текущее ожидание `_connectReal`, чтобы очередь операций не
  /// держалась за зависший нативный `connect()` до истечения 60 с.
  void _abortActiveConnect() {
    final abort = _activeConnectAbort;
    _activeConnectAbort = null;
    if (abort != null && !abort.isCompleted) {
      abort.complete();
    }
  }

  bool _shouldDisconnectLateAttempt(int requested, int attemptId) =>
      !_disposed &&
      attemptId == _activeConnectAttemptId &&
      requested != _connectGeneration &&
      !_status.isKillSwitchHold &&
      !_killSwitchHoldPending;

  /// Запускает ядро с перебором каналов; [requested] — штамп поколения.
  ///
  /// Если за время ожидания ядра подключение отменили или остановил сторож,
  /// очередь освобождается сразу, а туннель, который всё-таки поднялся позже,
  /// гасится только если не стартовала более новая попытка и не активен Kill Switch.
  Future<void> _connectReal(ServerNode node, int requested) async {
    final killSwitch = _killSwitchEnabled();
    final channel = _channel!;
    final abort = Completer<void>();
    final attemptId = ++_activeConnectAttemptId;
    _activeConnectAbort = abort;
    try {
      final connectFuture = _relayResolver.connectCandidates(
        channel: channel,
        node: node,
        protocolCandidates: _protocolCandidates,
        splitRules: _config.splitRules,
        ruleSets: _config.ruleSets,
        routing: _config.routing,
        tunMtu: _currentTunMtu,
        killSwitchEnabled: killSwitch,
        decorator: _config.decorateNode,
        isAborted: () => _disposed || requested != _connectGeneration,
        modules: _config.moduleCoordinator,
      );
      final race = Completer<ServerNode?>();
      unawaited(
        connectFuture.then(
          (value) {
            if (!race.isCompleted) {
              race.complete(value);
              return;
            }
            if (_shouldDisconnectLateAttempt(requested, attemptId)) {
              unawaited(_runAbortDisconnect());
            }
          },
          onError: (Object error, StackTrace stack) {
            if (!race.isCompleted) {
              race.completeError(error, stack);
            }
          },
        ),
      );
      unawaited(
        abort.future.then((_) {
          if (!race.isCompleted) race.complete(null);
        }),
      );
      final connected = await race.future;
      if (identical(_activeConnectAbort, abort)) _activeConnectAbort = null;
      // Поколение проверяем ДО присвоения узла: отмена уже обнулила состояние,
      // и поздний результат не должен вернуть его обратно.
      if (connected == null || requested != _connectGeneration) {
        if (connected != null &&
            _shouldDisconnectLateAttempt(requested, attemptId)) {
          await _runAbortDisconnect();
        }
        return;
      }
      _currentNode = connected;
      await _config.markNodeAppliedAsync(
        _currentNode,
        relayNode: _relayResolver.currentRelayNode,
        tunMtu: _currentTunMtu,
      );
      await _config.stopUnusedModules([
        _currentNode,
        _relayResolver.currentRelayNode,
      ]);
      unawaited(_notification.push(_currentNode));
    } catch (e) {
      if (identical(_activeConnectAbort, abort)) _activeConnectAbort = null;
      await _config.stopAllModules();
      // Отмена пользователем или сторож уже выставили итоговый статус.
      if (requested != _connectGeneration) return;
      if (killSwitch &&
          !TunnelPlatformBridge.isPreTunnelError(e) &&
          channel.supportsPostCrashKillSwitch &&
          await channel.enterKillSwitchHold()) {
        _status.engageKillSwitch();
      } else {
        _resetTunnelState(clearCandidates: false);
        _status.set(ConnectionState.error);
      }
      rethrow;
    }
  }

  /// Переключает узел сразу, а сетевую подсказку обновляет только после
  /// завершения операции и только если туннель остался на этом же узле.
  Future<void> _switchNodeWithDeferredHint(
    ServerNode node, {
    required List<ServerNode> fallbackNodes,
    required List<ServerNode> relayCandidates,
    required bool isSmart,
    String? smartReason,
  }) async {
    await _switchCoordinator.switchNode(
      node,
      fallbackNodes: fallbackNodes,
      relayCandidates: relayCandidates,
      isSmart: isSmart,
      smartReason: smartReason,
    );
    final appliedNode = _currentNode;
    final generation = _connectGeneration;
    if (_disposed || appliedNode == null || !_status.current.isActive) return;
    unawaited(
      refreshNetworkHintBounded(
        shouldApply: () =>
            !_disposed &&
            _connectGeneration == generation &&
            _status.current.isActive &&
            identical(_currentNode, appliedNode),
      ),
    );
  }

  /// Обновляет сетевую подсказку с жёстким лимитом времени старта.
  ///
  /// Таймаут оставляет прежнюю подсказку: сброс по таймауту обнулил бы и
  /// уровень стелса, а ошибка резолвера его не трогает. [shouldApply]
  /// запрещает фоновой проверке перетирать состояние после смены узла/сессии.
  Future<void> refreshNetworkHintBounded({
    bool Function()? shouldApply,
  }) async {
    final resolver = _networkHintResolver;
    if (resolver == null) return;
    var timedOut = false;
    try {
      // Явный `then<NetworkHintRule?>` пересоздаёт Future с реальным типом
      // `NetworkHintRule?`: резолвер мог вернуть `Future<NetworkHintRule>`, и
      // тогда `onTimeout: () => null` падал бы TypeError, а подсказка пропадала.
      final hint = await Future<NetworkHintRule?>.sync(resolver)
          .then<NetworkHintRule?>((value) => value)
          .timeout(
        _connectPreflightTimeout,
        onTimeout: () {
          timedOut = true;
          return null;
        },
      );
      if (!timedOut && (shouldApply?.call() ?? true)) setNetworkHint(hint);
    } catch (_) {}
  }

  /// Сторож: подключение слишком долго висит в `connecting`.
  ///
  /// Статус становится честной ошибкой (человек видит «Повторить»), а нативный
  /// туннель закрывается в обход очереди, которая могла зависнуть вместе с
  /// запуском. Поколение растёт, поэтому позднее завершение старта ничего не
  /// оживит.
  Future<void> _handleConnectWatchdogTimeout() async {
    if (_status.current != ConnectionState.connecting) return;
    _connectGeneration++;
    _abortActiveConnect();
    await _config.stopAllModules();
    _status.ignoreNativeConnectedUntilReset();
    _config.resetApplied();
    _status.resetMetrics();
    _relayResolver.clear();
    _status.emitConnectTimeoutError();
    final channel = _channel;
    if (mode == VpnServiceMode.mock || channel == null) {
      _status.set(ConnectionState.error);
      return;
    }
    // Kill Switch (инвариант №4): при включённой защите блокировку удерживаем,
    // как в обычной ошибке старта, а не отпускаем трафик в обход туннеля.
    if (_killSwitchEnabled() && channel.supportsPostCrashKillSwitch) {
      _killSwitchHoldPending = true;
      try {
        final held = await channel
            .enterKillSwitchHold()
            .timeout(ProtocolConstants.liveReloadTimeout);
        if (held) {
          _status.engageKillSwitch();
          return;
        }
      } on Object {
        // Не удалось удержать блокировку — закрываем туннель как обычно.
      } finally {
        _killSwitchHoldPending = false;
      }
    }
    await _status.disconnectPreservingError(_runAbortDisconnect);
  }

  /// Мгновенно отменяет подготовку или подключение, не дожидаясь очереди.
  ///
  /// Возвращает `true`, если было что отменять. Отмена «тихая»: ошибка не
  /// показывается, это осознанный выбор пользователя.
  Future<bool> cancelConnecting() async {
    final hadWork =
        _status.current == ConnectionState.connecting || _operations.isBusy;
    _connectGeneration++;
    _abortActiveConnect();
    _status.abortConnectingQuietly();
    _resetTunnelState();
    await _runAbortDisconnect();
    return hadWork;
  }

  Future<void> _runAbortDisconnect() {
    final future = _disconnectNativeBypassingQueue();
    _pendingAbortDisconnect = future;
    future.then<void>(
      (_) {
        if (identical(_pendingAbortDisconnect, future)) {
          _pendingAbortDisconnect = null;
        }
      },
      onError: (Object _) {
        if (identical(_pendingAbortDisconnect, future)) {
          _pendingAbortDisconnect = null;
        }
      },
    );
    return future;
  }

  Future<void> _disconnectNativeBypassingQueue() async {
    final channel = _channel;
    if (mode == VpnServiceMode.mock) {
      await _mock.disconnect();
      await _config.stopAllModules();
      return;
    }
    if (channel == null) {
      await _config.stopAllModules();
      return;
    }
    try {
      await channel.disconnect().timeout(ProtocolConstants.liveReloadTimeout);
    } on Object {
      // Сервис мог быть недоступен или уже отключён — отмена UI не зависает.
    } finally {
      await _config.stopAllModules();
    }
  }
}
