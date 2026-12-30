part of 'home_selection_controller.dart';

/// Перебор следующих лучших узлов «Умного выбора», если лучший не прошёл
/// проверку реального трафика (а не слепой возврат на прежний сервер).
extension HomeSmartFallback on HomeSelectionController {
  Future<void> _switchToNode(
    SubscriptionNode node, {
    bool smart = false,
    String? relayHint,
    String? smartReason,
    List<ServerNode>? candidates,
  }) async {
    final revision = _revision;
    try {
      final resolvedCandidates = candidates ?? await candidatesFor(node);
      if (_disposed ||
          _revision != revision ||
          !identical(_selection?.node, node)) {
        return;
      }
      if (resolvedCandidates.isEmpty || !connection.state.isActive) return;
      final source = sourceOf(node);
      final switched = await connection.switchNode(
        resolvedCandidates.first,
        fallbackNodes: resolvedCandidates.skip(1).toList(growable: false),
        relayCandidates: source == null
            ? const []
            : HomeSmartSelection.relaysFor(source, node, relayHint: relayHint),
        origin: node,
        isSmart: smart,
        smartReason: smartReason,
      );
      if (switched) {
        await servers.rememberServer(node);
      } else if (!_disposed && _revision == revision) {
        _selection = null;
        _selectedProviderKey = null;
        notifyListeners();
      }
    } finally {
      if (!_disposed &&
          _revision == revision &&
          identical(_switchingTarget, node)) {
        _switchingTarget = null;
        notifyListeners();
      }
    }
  }

  void _pin(
    Subscription source,
    SubscriptionNode node,
    bool smart,
    ProtocolType? protocol, {
    SubscriptionNode? switchingTarget,
  }) {
    // Любое закрепление выбора останавливает идущую цепочку «Умного выбора»;
    // собственные закрепления цепочки принимают номер через `_chainPin`.
    _smartChainId++;
    _revision++;
    _smartSelectingProviderKey = null;
    _selectedProviderKey = providers.ownerOf(source)?.storageKey;
    _switchingTarget = switchingTarget;
    _selection = (
      source: source,
      node: node,
      smart: smart,
      protocol: protocol,
    );
    notifyListeners();
  }

  /// Закрепляет новый выбор и запускает live-переключение по готовым каналам.
  void _switchSelection(
    Subscription source,
    SubscriptionNode node, {
    required bool smart,
    ProtocolType? protocol,
    String? relayHint,
    String? smartReason,
    required List<ServerNode> candidates,
  }) {
    _pin(source, node, smart, protocol, switchingTarget: node);
    unawaited(
      _switchToNode(
        node,
        smart: smart,
        relayHint: relayHint,
        smartReason: smartReason,
        candidates: candidates,
      ),
    );
  }

  /// Лучшие кандидаты из последнего замера без дублей и не более лимита.
  List<SubscriptionNode> _smartChainFor(SubscriptionNode best) {
    final ranked =
        servers.lastSmartResult?.rankedServers ?? const <ServerInfo>[];
    final chain = <SubscriptionNode>[];
    final seen = <String>{};
    for (final info in ranked) {
      if (info.node.autoSelectableProtocolTypes.isEmpty) continue;
      final key = '${info.node.id}|${info.node.primaryAddress}';
      if (!seen.add(key)) continue;
      chain.add(info.node);
    }
    if (chain.isEmpty || !identical(chain.first, best)) {
      chain.removeWhere(
        (n) => n.id == best.id && n.primaryAddress == best.primaryAddress,
      );
      chain.insert(0, best);
    }
    return List.unmodifiable(
      chain.take(ProtocolConstants.smartConnectMaxNodeAttempts),
    );
  }

  /// Закрепляет выбор самой цепочки и принимает новый номер актуальности.
  ///
  /// `_pin` растёт `_smartChainId` при любом закреплении, чтобы ручной выбор
  /// (тап, быстрые действия) останавливал цепочку. Своё закрепление
  /// цепочка принимает: сразу же забирает новый номер.
  int _chainPin(
    Subscription source,
    SubscriptionNode node,
    ProtocolType? protocol, {
    SubscriptionNode? switchingTarget,
  }) {
    _pin(source, node, true, protocol, switchingTarget: switchingTarget);
    return _smartChainId;
  }

  /// Отмена, которую цепочка делает сама (узел завис): не должна гасить
  /// остальные узлы, в отличие от кнопки «Отмена» пользователя.
  Future<void> _chainSelfCancel() async {
    _selfCancelling = true;
    try {
      await connection.cancelConnecting();
    } finally {
      _selfCancelling = false;
    }
    // Нативное отключение занимает миг в `disconnecting`, и выбор в этом
    // состоянии запрещён: без ожидания цепочка не дошла бы до следующего узла.
    final deadline = DateTime.now().add(
      ProtocolConstants.smartSelfCancelSettleTimeout,
    );
    while (!_disposed &&
        connection.state == vpn.ConnectionState.disconnecting &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(ProtocolConstants.smartAttemptPollInterval);
    }
  }

  /// Старт с выключенным VPN: пробует кандидатов по очереди.
  ///
  /// Неудачный (ошибка или 25 с без результата) узел сменяется следующим.
  /// Кнопка «Отмена» и любой ручной выбор останавливают цепочку целиком. После
  /// последнего узла ошибка остаётся на экране с кнопкой «Повторить».
  Future<void> _connectSmartWithFallback(
    List<SubscriptionNode> chain,
    Subscription source, {
    required int chainId,
    ProtocolType? protocol,
    String? relayHint,
    String? smartReason,
  }) async {
    final conn = connection;
    var token = chainId;
    bool isFresh() => !_disposed && token == _smartChainId;
    conn.setPreparing(true);
    final ownerKey = providers.ownerOf(source)?.storageKey;
    try {
      for (var i = 0; i < chain.length; i++) {
        if (!isFresh() || !canSelect(source)) return;
        final node = chain[i];
        token = _chainPin(source, node, protocol);
        conn.setPreparing(true);
        final resolvedCandidates = await candidatesFor(node);
        if (!isFresh()) return;
        if (resolvedCandidates.isEmpty) continue;
        // Ошибка прошлого узла не должна выглядеть как провал этого.
        conn.clearError();
        var connectDone = false;
        // Без `await`: лимит ожидания узла покрывает и сам вызов `connect`
        // (на Windows он держит запуск ядра до `nativeConnectTimeout`).
        unawaited(
          conn
              .connect(
                resolvedCandidates.first,
                origin: node,
                isSmart: true,
                smartReason: smartReason,
                fallbackNodes: resolvedCandidates,
                relayCandidates: HomeSmartSelection.relaysFor(
                  source,
                  node,
                  relayHint: relayHint,
                ),
              )
              .catchError((Object _) {})
              .whenComplete(() => connectDone = true),
        );
        final result = await _awaitAttempt(isFresh, () => connectDone);
        if (!isFresh()) return;
        switch (result) {
          case _SmartAttempt.connected:
            await servers.rememberServer(node);
            return;
          case _SmartAttempt.aborted:
            return;
          case _SmartAttempt.failed:
            break;
        }
        if (i == chain.length - 1) return;
        // Не последний узел: зависший старт гасим своей отменой (она не
        // останавливает цепочку), ошибку просто сбрасываем.
        if (!connectDone || conn.state == vpn.ConnectionState.connecting) {
          await _chainSelfCancel();
        } else {
          conn.clearError();
        }
      }
    } finally {
      if (!_disposed &&
          ownerKey != null &&
          _smartSelectingProviderKey == ownerKey) {
        _smartSelectingProviderKey = null;
        notifyListeners();
      }
      // Выбор остаётся закреплённым и после ошибки, как при обычном запуске:
      // экран показывает, какой сервер не удалось поднять, и даёт «Повторить».
      if (!_disposed && token == _smartChainId) {
        conn.setPreparing(false);
        notifyListeners();
      }
    }
  }

  /// Ждёт исхода запуска одного узла не дольше лимита.
  ///
  /// `disconnected` без ошибки после завершения `connect` — запуск не начался
  /// или его отменили: это не провал узла, цепочка останавливается.
  Future<_SmartAttempt> _awaitAttempt(
    bool Function() isFresh,
    bool Function() connectDone,
  ) async {
    final deadline = DateTime.now().add(smartAttemptTimeout);
    while (DateTime.now().isBefore(deadline)) {
      if (!isFresh()) return _SmartAttempt.aborted;
      final state = connection.state;
      if (state.isActive) return _SmartAttempt.connected;
      if (state == vpn.ConnectionState.error) return _SmartAttempt.failed;
      if (connectDone() &&
          state == vpn.ConnectionState.disconnected &&
          connection.errorCode == null) {
        return _SmartAttempt.aborted;
      }
      await Future<void>.delayed(ProtocolConstants.smartAttemptPollInterval);
    }
    return connection.state.isActive
        ? _SmartAttempt.connected
        : _SmartAttempt.failed;
  }

  /// После отката переключения ждёт, пока туннель вернётся на прежний узел.
  ///
  /// Провал проверки трафика даёт `error`, и штатное восстановление само
  /// возвращает рабочий канал; цепочка не должна выходить, не дождавшись.
  Future<bool> _awaitTunnelRestored(bool Function() isFresh) async {
    final deadline = DateTime.now().add(smartAttemptTimeout);
    while (DateTime.now().isBefore(deadline)) {
      if (!isFresh()) return false;
      final state = connection.state;
      if (state.isActive) return true;
      if (state == vpn.ConnectionState.disconnected) return false;
      await Future<void>.delayed(ProtocolConstants.smartAttemptPollInterval);
    }
    return connection.state.isActive;
  }

  /// Переключение работающего VPN: идёт по следующим лучшим узлам, если
  /// предыдущий не прошёл проверку трафика и откатился. Если все провалились,
  /// туннель остаётся на прежнем рабочем узле (Zero-Drop сохранён).
  Future<void> _switchSmartWithFallback(
    List<SubscriptionNode> chain,
    Subscription source, {
    required int chainId,
    ProtocolType? protocol,
    String? relayHint,
    String? smartReason,
  }) async {
    final conn = connection;
    final ownerKey = providers.ownerOf(source)?.storageKey;
    var token = chainId;
    bool isFresh() => !_disposed && token == _smartChainId;
    try {
      for (final node in chain) {
        if (!isFresh() || !conn.state.isActive || !canSelect(source)) return;
        final resolvedCandidates = await candidatesFor(node);
        if (!isFresh() || !conn.state.isActive || resolvedCandidates.isEmpty) {
          return;
        }
        token = _chainPin(source, node, protocol, switchingTarget: node);
        final switched = await conn.switchNode(
          resolvedCandidates.first,
          fallbackNodes: resolvedCandidates.skip(1).toList(growable: false),
          relayCandidates: HomeSmartSelection.relaysFor(
            source,
            node,
            relayHint: relayHint,
          ),
          origin: node,
          isSmart: true,
          smartReason: smartReason,
        );
        if (!isFresh()) return;
        if (switched) {
          await servers.rememberServer(node);
          return;
        }
        // Провал проверки трафика, а не только `reloadConfig`: статус `error`,
        // и штатное восстановление возвращает прежний узел. Ждём его.
        if (!conn.state.isActive && !await _awaitTunnelRestored(isFresh)) {
          if (isFresh()) _resetSelectionAfterFailure();
          return;
        }
      }
      if (isFresh()) _resetSelectionAfterFailure();
    } finally {
      if (!_disposed &&
          ownerKey != null &&
          _smartSelectingProviderKey == ownerKey) {
        _smartSelectingProviderKey = null;
        notifyListeners();
      }
      if (isFresh() && _switchingTarget != null) {
        _switchingTarget = null;
        notifyListeners();
      }
    }
  }

  void _resetSelectionAfterFailure() {
    _selection = null;
    _selectedProviderKey = null;
    notifyListeners();
  }
}

/// Исход попытки запустить один узел в цепочке «Умного выбора».
enum _SmartAttempt {
  /// Туннель поднят и подтверждён.
  connected,

  /// Ошибка или таймаут узла: можно пробовать следующий.
  failed,

  /// Запуск не начался или его отменили: цепочку останавливаем.
  aborted,
}
