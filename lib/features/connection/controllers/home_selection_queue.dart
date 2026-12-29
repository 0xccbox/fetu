part of 'home_selection_controller.dart';

/// Выбор сервера во время уже идущей попытки подключения.
///
/// Нативные операции остаются сериализованными: пока прежняя попытка не
/// завершилась, новая не запускается. Последний выбор пользователя хранится
/// здесь и применяется сразу после завершения текущей попытки:
/// успешный туннель переключается live (Zero-Drop), ошибка — новым connect.
extension _HomeSelectionConnectQueue on HomeSelectionController {
  /// Подключает сервер одним тапом: закрепляет выбор и запускает туннель.
  Future<void> connectTo(
    SubscriptionNode node, {
    bool smart = false,
    ProtocolType? protocol,
    String? relayHint,
    String? smartReason,
    List<ServerNode>? candidates,
  }) async {
    final source = sourceOf(node);
    if (source == null || !canSelect(source)) {
      connection.setPreparing(false);
      return;
    }
    if (candidates != null) {
      if (candidates.isEmpty) {
        connection.setPreparing(false);
        return;
      }
    } else if (!_resolver.hasConnectableChannel(node)) {
      connection.setPreparing(false);
      return;
    }
    _pin(source, node, smart, protocol);
    final revision = _revision;
    final cancelGen = connection.cancelGeneration;
    // Запуск закрепляет выбор, даже если подключение завершится ошибкой.
    unawaited(servers.rememberServer(node));
    if (!connection.state.isActive) {
      connection.setPreparing(true);
    }
    try {
      // Подбор канала «Авто» — сетевой зонд; если за это время пользователь
      // выбрал другой узел или нажал «Отмена», подключение отменяется.
      final resolvedCandidates = candidates ?? await candidatesFor(node);
      if (_disposed ||
          _revision != revision ||
          connection.cancelGeneration != cancelGen) {
        return;
      }
      if (resolvedCandidates.isEmpty) return;
      final state = connection.state;
      if (state.isActive) {
        // Пока подбирали канал, прежняя попытка успела подключиться:
        // переключаемся на выбранный сервер без разрыва сессии.
        if (identical(current, node) &&
            connection.isCurrentNodeSmart == smart) {
          await servers.rememberServer(node);
          return;
        }
        if (!canSelect(source)) return;
        _switchSelection(
          source,
          node,
          smart: smart,
          protocol: protocol,
          relayHint: relayHint,
          smartReason: smartReason,
          candidates: resolvedCandidates,
        );
        return;
      }
      if (state == vpn.ConnectionState.disconnecting) return;
      if (state == vpn.ConnectionState.connecting ||
          connection.isStartingConnection) {
        // Текущая попытка ещё идёт: запоминаем только последний выбор.
        // Прежняя не отменяется в нативном слое (инвариант очереди), а как
        // только она завершится — переключаемся live или подключаемся заново.
        _queuedConnect = _QueuedConnect(
          node: node,
          smart: smart,
          protocol: protocol,
          relayHint: relayHint,
          smartReason: smartReason,
          candidates: resolvedCandidates,
          source: source,
          revision: revision,
        );
        notifyListeners();
        return;
      }
      _queuedConnect = null;
      await connection.toggle(
        resolveNode: () => resolvedCandidates.first,
        resolveCandidates: () => resolvedCandidates,
        resolveRelays: () => HomeSmartSelection.relaysFor(
          source,
          node,
          relayHint: relayHint,
        ),
        origin: node,
        isSmart: smart,
        smartReason: smartReason,
      );
    } finally {
      if (!_disposed && _revision == revision) {
        connection.setPreparing(false);
      }
    }
  }

  void _onConnectionChanged() {
    if (_disposed) return;
    // Явная отмена пользователем гасит и отложенный выбор, и цепочку
    // «Умного выбора»: иначе они сами запустили бы следующий сервер.
    if (connection.cancelGeneration != _seenCancelGeneration) {
      _seenCancelGeneration = connection.cancelGeneration;
      // Отмену, которую цепочка сделала сама (узел завис), она переживает.
      if (!_selfCancelling) {
        _smartChainId++;
        _cancelQueued();
      }
    }
    final state = connection.state;
    final previous = _lastConnectionState;
    _lastConnectionState = state;
    if (_queuedConnect == null) return;
    final request = _queuedConnect!;
    if (request.revision != _revision) {
      _cancelQueued();
      return;
    }
    // Явное отключение (плитка, удаление подписки, отмена) важнее очереди:
    // выбранный ранее сервер не должен включать VPN против воли пользователя.
    if (state == vpn.ConnectionState.disconnecting) {
      _cancelQueued();
      return;
    }
    if (state == vpn.ConnectionState.connecting) return;
    if (connection.switchingNodeId != null) {
      _cancelQueued();
      return;
    }
    if (state == vpn.ConnectionState.disconnected) {
      if (previous == vpn.ConnectionState.connecting ||
          previous == vpn.ConnectionState.disconnecting) {
        _cancelQueued();
        return;
      }
      if (connection.errorCode == null) {
        // Попытка ещё ждёт освобождения очереди операций туннеля.
        return;
      }
    }
    _queuedConnect = null;
    // Даём текущей операции полностью завершиться (очистить _starting и
    // уведомить слушателей) до запуска следующей.
    Future<void>.delayed(Duration.zero, () => _applyQueued(request));
    notifyListeners();
  }

  void _cancelQueued() {
    if (_queuedConnect == null) return;
    _queuedConnect = null;
    notifyListeners();
  }

  Future<void> _applyQueued(_QueuedConnect request) async {
    if (_disposed || request.revision != _revision) return;
    final state = connection.state;
    if (state.isActive) {
      if (!canSelect(request.source)) return;
      if (identical(current, request.node) &&
          connection.isCurrentNodeSmart == request.smart) {
        return;
      }
      _switchSelection(
        request.source,
        request.node,
        smart: request.smart,
        protocol: request.protocol,
        relayHint: request.relayHint,
        smartReason: request.smartReason,
        candidates: request.candidates,
      );
      return;
    }
    if (state == vpn.ConnectionState.connecting) {
      // Пока ждали, началась другая попытка — вернём выбор в очередь,
      // если пользователь не успел выбрать ещё один сервер.
      _queuedConnect ??= request;
      return;
    }
    if (state == vpn.ConnectionState.disconnecting) return;
    if (state == vpn.ConnectionState.disconnected &&
        connection.errorCode == null) {
      return;
    }
    await connectTo(
      request.node,
      smart: request.smart,
      protocol: request.protocol,
      relayHint: request.relayHint,
      smartReason: request.smartReason,
      candidates: request.candidates,
    );
  }
}

/// Выбор, сделанный во время чужой попытки подключения.
class _QueuedConnect {
  const _QueuedConnect({
    required this.node,
    required this.smart,
    required this.protocol,
    required this.relayHint,
    required this.smartReason,
    required this.candidates,
    required this.source,
    required this.revision,
  });

  final SubscriptionNode node;
  final bool smart;
  final ProtocolType? protocol;
  final String? relayHint;
  final String? smartReason;
  final List<ServerNode> candidates;
  final Subscription source;
  final int revision;
}
