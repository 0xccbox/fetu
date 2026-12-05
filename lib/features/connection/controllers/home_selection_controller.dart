import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/notification_constants.dart';
import '../../servers/controllers/server_list_controller.dart';
import '../../subscription/controllers/providers_controller.dart';
import '../../subscription/models/subscription.dart';
import '../../subscription/models/subscription_node.dart';
import '../../subscription/services/node_lookup.dart';
import '../models/connection_state.dart' as vpn;
import '../models/server_node.dart' show ProtocolType, ServerNode;
import 'connection_controller.dart';
import 'node_protocol_chooser.dart';
import 'node_protocol_preference_controller.dart';

/// Выбор пользователя на главном экране: узел, его провайдер и режим.
typedef HomeSelection = ({
  Subscription source,
  SubscriptionNode node,
  bool smart,
  ProtocolType? protocol,
});

/// Итог «умного выбора» сервера для реакции UI.
enum SmartSelectOutcome {
  /// Выбор устарел (пользователь успел выбрать другое) или недоступен.
  ignored,

  /// Бэкенд не вернул подходящий сервер — показать подсказку.
  unavailable,

  /// Узел выбран и подключён / переключён.
  applied,
}

/// Бизнес-логика главного экрана: выбор сервера, подключение одним тапом,
/// живое переключение узла и канала, умный выбор.
///
/// Вынесена из `HomeScreen` (правило 11 AGENTS.md): экран только отображает
/// состояние и делегирует действия сюда. Каждое действие защищено счётчиком
/// ревизии: устаревший сетевой зонд не перетирает более свежий выбор.
class HomeSelectionController extends ChangeNotifier {
  /// Создаёт контроллер поверх уже существующих контроллеров приложения.
  HomeSelectionController({
    required this.providers,
    required this.servers,
    required this.protocolPreferences,
    required this.connection,
  });

  /// Основной и дополнительные провайдеры.
  final ProvidersController providers;

  /// Список серверов, пинг и умный выбор.
  final ServerListController servers;

  /// Закреплённые пользователем каналы узлов.
  final NodeProtocolPreferenceController protocolPreferences;

  /// Управление туннелем.
  final ConnectionController connection;

  HomeSelection? _selection;
  int _revision = 0;
  bool _disposed = false;

  /// Текущий выбор пользователя (null — ничего не выбрано).
  HomeSelection? get selection => _selection;

  /// Все доступные узлы всех не истёкших провайдеров.
  List<SubscriptionNode> get nodes => [
        for (final c in providers.all)
          if (!c.isExpired) ...c.nodes,
      ];

  /// Нужно ли показывать активный узел (подключён или отключается).
  bool get showCurrent =>
      connection.state.isActive ||
      connection.state == vpn.ConnectionState.disconnecting;

  /// Исходная карточка активного узла; null, если туннель не активен.
  SubscriptionNode? get current {
    if (!showCurrent) return null;
    final list = nodes;
    final origin = connection.currentNodeOrigin;
    if (origin is SubscriptionNode) {
      final index = NodeLookup.indexOf(list, origin);
      if (index >= 0) return list[index];
    }
    return _runningNode(list);
  }

  /// Активен ли режим «умного выбора».
  bool get isSmartActive =>
      showCurrent &&
      (connection.isCurrentNodeSmart || _selection?.smart == true);

  /// Подписка, которой принадлежит [node].
  Subscription? sourceOf(SubscriptionNode node) {
    for (final c in providers.all) {
      if (c.isExpired) continue;
      if (c.nodes.any((candidate) => identical(candidate, node))) {
        return c.subscription;
      }
    }
    return null;
  }

  /// Можно ли сейчас менять выбор в [source].
  bool canSelect(Subscription source) {
    final owner = providers.ownerOf(source);
    return owner != null &&
        !source.isExpired &&
        !owner.isLoading &&
        !connection.state.isTransitioning &&
        connection.switchingNodeId == null;
  }

  /// Канал узла, закреплённый пользователем (null — автоматический).
  ProtocolType? protocolForNode(SubscriptionNode node) {
    final preferred = protocolPreferences.preferenceFor(node.id);
    return preferred != null && node.supportedProtocolTypes.contains(preferred)
        ? preferred
        : null;
  }

  /// Фактический канал активного узла; null, если узел не активен.
  ProtocolType? actualProtocolForNode(SubscriptionNode node) =>
      showCurrent && identical(current, node)
          ? connection.currentNode?.protocol
          : null;

  /// Кандидаты подключения узла в порядке применения.
  ///
  /// Приоритет: ручное закрепление → подсказка умного выбора → лучший канал
  /// для текущей сети («Авто») → порядок провайдера.
  Future<List<ServerNode>> candidatesFor(SubscriptionNode node) async {
    final selection = _selection;
    final smartHint =
        selection != null && selection.smart && identical(selection.node, node)
            ? selection.protocol
            : null;
    final preferred = protocolForNode(node) ??
        smartHint ??
        await servers.autoProtocolFor(node, subscription: sourceOf(node));
    return node.toProtocolCandidates(preferred: preferred);
  }

  /// Тап по серверу: подключить, переключить (с отменой) или отключить.
  void onServerTap(SubscriptionNode node) {
    final source = sourceOf(node);
    if (source == null) return;
    if (!connection.state.isActive) {
      unawaited(connectTo(node));
      return;
    }
    if (identical(current, node) && !isSmartActive) {
      unawaited(connection.toggle());
      return;
    }
    if (!canSelect(source)) return;
    select(node);
  }

  /// Выбор канала узла: активному узлу — живое переключение.
  Future<void> chooseProtocol(
    SubscriptionNode node,
    ProtocolType? protocol,
  ) async {
    if (connection.switchingNodeId != null) return;
    final origin = connection.currentNodeOrigin;
    final list = nodes;
    await NodeProtocolChooser(
      connection: connection,
      preferences: protocolPreferences,
    ).choose(
      node: node,
      protocol: protocol,
      originIndex:
          origin is SubscriptionNode ? NodeLookup.indexOf(list, origin) : -1,
      nodeIndex: list.indexWhere((c) => identical(c, node)),
      autoProtocol: () =>
          servers.autoProtocolFor(node, subscription: sourceOf(node)),
      isStale: () => _disposed || connection.switchingNodeId != null,
    );
  }

  /// Подключает последний выбранный сервер (плитка, ярлык, виджет).
  ///
  /// Берёт текущий выбор пользователя, иначе сервер по умолчанию первого
  /// доступного провайдера (последний запущенный или первый в списке).
  ///
  /// Returns: `true`, если туннель перешёл в активное состояние.
  Future<bool> quickConnect({
    Duration settleTimeout = NotificationConstants.quickActionConnectTimeout,
  }) async {
    if (connection.state.isActive) return true;
    if (connection.state.isTransitioning) {
      return _waitForConnectSettle(settleTimeout);
    }
    final node = _selection?.node ?? _defaultNode();
    if (node == null) return false;
    await connectTo(node);
    if (!_disposed && connection.state.isTransitioning) {
      return _waitForConnectSettle(settleTimeout);
    }
    return connection.state.isActive;
  }

  Future<bool> _waitForConnectSettle(Duration timeout) async {
    if (!connection.state.isTransitioning) return connection.state.isActive;
    final settled = Completer<bool>();
    void onConnectionChanged() {
      if (_disposed) {
        if (!settled.isCompleted) settled.complete(false);
        return;
      }
      if (!connection.state.isTransitioning && !settled.isCompleted) {
        settled.complete(connection.state.isActive);
      }
    }

    connection.addListener(onConnectionChanged);
    try {
      return await settled.future.timeout(timeout);
    } on TimeoutException {
      return connection.state.isActive;
    } finally {
      connection.removeListener(onConnectionChanged);
    }
  }

  /// Возвращает канал активного сервера в режим «Авто» (кнопка в шторке).
  ///
  /// Returns: `true`, если режим применён.
  Future<bool> quickSetAuto() async {
    final node = current ?? _runningNode();
    if (node == null || protocolForNode(node) == null) return false;
    await chooseProtocol(node, null);
    return protocolForNode(node) == null;
  }

  /// Переключает канал активного сервера по быстрому действию из шторки.
  ///
  /// [protocolName] — `'auto'` (или `null`) для автовыбора, либо имя
  /// значения [ProtocolType]. Returns: `true`, если выбор применён.
  Future<bool> quickSetProtocol(String? protocolName) async {
    final node = current ?? _runningNode();
    if (node == null) return false;
    final isAuto =
        protocolName == null || protocolName.isEmpty || protocolName == 'auto';
    if (isAuto) return protocolForNode(node) == null || await quickSetAuto();
    final matches =
        node.supportedProtocolTypes.where((p) => p.name == protocolName);
    if (matches.isEmpty) return false;
    final target = matches.first;
    if (protocolForNode(node) == target &&
        connection.currentNode?.protocol == target) {
      return true;
    }
    await chooseProtocol(node, target);
    return protocolForNode(node) == target;
  }

  /// Активный узел, найденный по id/имени/стране, когда карточка запуска
  /// неизвестна (например, после пересоздания Activity при живом туннеле).
  SubscriptionNode? _runningNode([List<SubscriptionNode>? allNodes]) {
    final running = connection.currentNode;
    if (running == null || !showCurrent) return null;
    SubscriptionNode? match;
    for (final node in allNodes ?? nodes) {
      if (node.id != running.id ||
          node.name != running.name ||
          (node.country ?? '??') != running.countryCode) {
        continue;
      }
      if (match != null) return null;
      match = node;
    }
    return match;
  }

  SubscriptionNode? _defaultNode() {
    for (final c in providers.all) {
      if (c.isExpired) continue;
      final node = servers.defaultNode(c.subscription);
      if (node != null) return node;
    }
    return null;
  }

  /// Кнопка «Умный выбор»: отключает текущий умный выбор или подбирает сервер.
  Future<SmartSelectOutcome> smartSelect(Subscription source) async {
    if (servers.isMeasuring || !canSelect(source)) {
      return SmartSelectOutcome.ignored;
    }
    final revision = _revision;
    if (!connection.state.isActive) {
      connection.setPreparing(true);
    }
    SubscriptionNode? best;
    try {
      best = await servers.selectSmartServerWithContext(
        subscription: source,
        forceRefresh: connection.state.isActive,
        currentServerId: connection.currentNode?.id,
        currentProtocol: connection.currentNode?.protocol,
        currentRelayId: connection.currentRelayNode?.id,
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[HomeSelectionController] Smart selection failed: '
          '${error.runtimeType}',
        );
      }
    }
    // Сетевой замер не должен переопределять более свежий ручной выбор.
    if (_disposed || _revision != revision || !canSelect(source)) {
      if (!_disposed && _revision == revision) {
        connection.setPreparing(false);
      }
      return SmartSelectOutcome.ignored;
    }
    if (best == null) {
      connection.setPreparing(false);
      return SmartSelectOutcome.unavailable;
    }
    // Подсказки канала и релея от бэкенда — первыми кандидатами подключения.
    final result = servers.lastSmartResult;
    final hint = result?.protocolHint;
    final relayHint = result?.relayHint;
    if (connection.state.isActive) {
      connection.setPreparing(false);
      select(best, smart: true, protocol: hint, relayHint: relayHint);
    } else {
      unawaited(
        connectTo(best, smart: true, protocol: hint, relayHint: relayHint),
      );
    }
    return SmartSelectOutcome.applied;
  }

  /// Нажатие на карточку умного выбора провайдера.
  ///
  /// Если умный выбор уже активен для этого провайдера — отключает туннель.
  Future<SmartSelectOutcome> onSmartTap(Subscription source) async {
    final active = current;
    if (active != null && sourceOf(active) == source && isSmartActive) {
      await connection.toggle();
      return SmartSelectOutcome.ignored;
    }
    return smartSelect(source);
  }

  /// Закрепляет выбор [node]; активному туннелю — живое переключение.
  void select(
    SubscriptionNode node, {
    bool smart = false,
    ProtocolType? protocol,
    String? relayHint,
  }) {
    final source = sourceOf(node);
    if (source == null || !canSelect(source)) return;
    final active = connection.state.isActive;
    if (active && identical(current, node) && _selection?.smart == smart) {
      return;
    }
    _pin(source, node, smart, protocol);
    if (active) {
      unawaited(_switchToNode(node, smart: smart, relayHint: relayHint));
    }
  }

  /// Подключает сервер одним тапом: закрепляет выбор и запускает туннель.
  Future<void> connectTo(
    SubscriptionNode node, {
    bool smart = false,
    ProtocolType? protocol,
    String? relayHint,
  }) async {
    final source = sourceOf(node);
    if (source == null || !canSelect(source)) {
      connection.setPreparing(false);
      return;
    }
    _pin(source, node, smart, protocol);
    final revision = _revision;
    // Запуск закрепляет выбор, даже если подключение завершится ошибкой.
    unawaited(servers.rememberServer(node));
    if (!connection.state.isActive) {
      connection.setPreparing(true);
    }
    try {
      // Подбор канала «Авто» — сетевой зонд; если за это время пользователь
      // выбрал другой узел, подключение отменяется.
      final candidates = await candidatesFor(node);
      if (_disposed || _revision != revision || connection.state.isActive) {
        return;
      }
      await connection.toggle(
        resolveNode:
            candidates.isNotEmpty ? () => candidates.first : node.toServerNode,
        resolveCandidates: candidates.isNotEmpty
            ? () => candidates
            : node.toProtocolCandidates,
        resolveRelays: () => _relaysFor(source, node, relayHint: relayHint),
        origin: node,
        isSmart: smart,
      );
    } finally {
      if (!_disposed && _revision == revision) {
        connection.setPreparing(false);
      }
    }
  }

  void _pin(
    Subscription source,
    SubscriptionNode node,
    bool smart,
    ProtocolType? protocol,
  ) {
    _revision++;
    _selection = (
      source: source,
      node: node,
      smart: smart,
      protocol: protocol,
    );
    notifyListeners();
  }

  Future<void> _switchToNode(
    SubscriptionNode node, {
    bool smart = false,
    String? relayHint,
  }) async {
    // Ревизия фиксируется до сетевого зонда «Авто»: если пользователь успел
    // выбрать другой узел, устаревшее переключение отменяется.
    final revision = _revision;
    final candidates = await candidatesFor(node);
    if (_disposed ||
        _revision != revision ||
        !identical(_selection?.node, node)) {
      return;
    }
    if (candidates.isEmpty || !connection.state.isActive) return;
    final source = sourceOf(node);
    final switched = await connection.switchNode(
      candidates.first,
      fallbackNodes: candidates.skip(1).toList(growable: false),
      relayCandidates: source == null
          ? const []
          : _relaysFor(source, node, relayHint: relayHint),
      origin: node,
      isSmart: smart,
    );
    if (switched) await servers.rememberServer(node);
  }

  static List<ServerNode> _relaysFor(
    Subscription source,
    SubscriptionNode node, {
    String? relayHint,
  }) {
    final relays = source.resolveRelayCandidates(node);
    if (relayHint == null || relayHint.isEmpty || relays.length < 2) {
      return relays;
    }
    final index = relays.indexWhere((relay) => relay.id == relayHint);
    if (index <= 0) return relays;
    return List.unmodifiable([
      relays[index],
      for (var i = 0; i < relays.length; i++)
        if (i != index) relays[i],
    ]);
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
