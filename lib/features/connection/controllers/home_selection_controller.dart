import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/notification_constants.dart';
import '../../../core/constants/protocol_constants.dart';
import '../../servers/controllers/server_list_controller.dart';
import '../../servers/models/server_info.dart';
import '../../subscription/controllers/providers_controller.dart';
import '../../subscription/models/subscription.dart';
import '../../subscription/models/subscription_auto_selection.dart';
import '../../subscription/models/subscription_node.dart';
import '../../subscription/services/node_lookup.dart';
import '../models/connection_state.dart' as vpn;
import '../models/node_channel.dart';
import '../models/server_node.dart' show ProtocolType, ServerNode;
import 'connection_controller.dart';
import 'home_channel_resolver.dart';
import 'home_nodes_cache.dart';
import 'home_quick_actions.dart';
import 'home_smart_selection.dart';
import 'node_protocol_chooser.dart';
import 'node_protocol_preference_controller.dart';

part 'home_selection_queue.dart';
part 'home_smart_fallback.dart';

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
    @visibleForTesting Duration? smartAttemptTimeout,
  })  : smartAttemptTimeout = smartAttemptTimeout ??
            ProtocolConstants.smartNodeAttemptConnectTimeout,
        _resolver = HomeChannelResolver(
          connection: connection,
          protocolPreferences: protocolPreferences,
          autoProtocolFor: (node, sub) =>
              servers.autoProtocolFor(node, subscription: sub),
          defaultNodeFor: servers.defaultNode,
        ) {
    _lastConnectionState = connection.state;
    _connectionListener = _onConnectionChanged;
    connection.addListener(_connectionListener);
  }

  /// Сколько ждать один узел в цепочке «Умного выбора» до перехода к следующему.
  final Duration smartAttemptTimeout;

  final HomeChannelResolver _resolver;
  late final HomeNodesCache _nodesCache = HomeNodesCache(providers);

  /// Основной и дополнительные провайдеры.
  final ProvidersController providers;

  /// Список серверов, пинг и умный выбор.
  final ServerListController servers;

  /// Закреплённые пользователем каналы узлов.
  final NodeProtocolPreferenceController protocolPreferences;

  /// Управление туннелем.
  final ConnectionController connection;

  HomeSelection? _selection;
  SubscriptionNode? _switchingTarget;
  _QueuedConnect? _queuedConnect;
  late final VoidCallback _connectionListener;
  vpn.ConnectionState? _lastConnectionState;
  String? _selectedProviderKey;
  String? _smartSelectingProviderKey;
  int _revision = 0;
  int _smartChainId = 0;
  int _seenCancelGeneration = 0;
  bool _selfCancelling = false;
  bool _disposed = false;

  /// Текущий выбор пользователя (null — ничего не выбрано).
  HomeSelection? get selection => _selection;

  /// Узел, на который прямо сейчас идёт ручное переключение активного туннеля.
  SubscriptionNode? get manualSwitchingNode =>
      _selection?.smart == true ? null : _switchingTarget;

  /// Идёт переключение активного туннеля на умный выбор.
  bool get isSwitchingToSmart =>
      _selection?.smart == true &&
      (_switchingTarget != null || connection.switchingNodeId != null);

  /// Идёт ли переключение активного туннеля в умном режиме для [storageKey].
  bool isSwitchingToSmartFor(String storageKey, Subscription? subscription) {
    if (!isSwitchingToSmart) return false;
    return _selectedProviderKey != null
        ? _selectedProviderKey == storageKey
        : identical(subscription, _selection?.source);
  }

  /// Идёт ручное переключение активного туннеля на выбранный сервер.
  bool get isSwitchingManually =>
      _selection?.smart != true &&
      (_switchingTarget != null || connection.switchingNodeId != null);

  /// Все доступные узлы всех не истёкших провайдеров.
  List<SubscriptionNode> get nodes => _nodesCache.nodes;

  /// Текущее состояние `HomeChannelResolver` — пока только для чтения.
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
  bool get isSmartActive {
    if (!showCurrent) return false;
    final selection = _selection;
    if (selection != null && !selection.smart && isSwitchingManually) {
      return false;
    }
    return connection.isCurrentNodeSmart || selection?.smart == true;
  }

  /// Причина последнего выбора в активном умном режиме.
  String? get activeSmartReason =>
      servers.lastSmartResult?.reasonText ?? connection.currentSmartReason;

  /// Принадлежит ли активный умный режим провайдеру [storageKey] / [subscription].
  bool isSmartOwner(String storageKey, Subscription? subscription) {
    if (!isSmartActive) return false;
    final activeNode = current;
    if (activeNode != null) {
      return identical(sourceOf(activeNode), subscription);
    }
    if (_selectedProviderKey != null) return _selectedProviderKey == storageKey;
    final smartOwners = providers.all
        .where(
          (c) =>
              !c.isExpired &&
              (c.subscription?.isSmartSelectionEnabled ?? false),
        )
        .toList(growable: false);
    return smartOwners.length == 1 &&
        smartOwners.single.storageKey == storageKey;
  }

  /// Запущен ли сейчас умный подбор именно для провайдера [storageKey].
  bool isSmartSelectingFor(String storageKey) =>
      _smartSelectingProviderKey == storageKey;

  /// Идёт ли подключение в умном режиме именно для этого провайдера.
  bool isSmartConnectingFor(String storageKey, Subscription? subscription) {
    if (_smartSelectingProviderKey != null &&
        _smartSelectingProviderKey != storageKey) {
      return false;
    }
    final chosen = _selection;
    if (chosen == null || !chosen.smart) return false;
    return _selectedProviderKey != null
        ? _selectedProviderKey == storageKey
        : identical(subscription, chosen.source);
  }

  /// Подписка, которой принадлежит [node].
  Subscription? sourceOf(SubscriptionNode node) => _nodesCache.sourceOf(node);

  /// Можно ли сейчас менять выбор в [source].
  ///
  /// Фоновое обновление подписки не блокирует выбор: до применения нового
  /// снимка в списке остаются прежние узлы, ими можно пользоваться.
  /// Во время долгой попытки подключения выбор тоже доступен: последний
  /// выбранный сервер заменит цель, как только попытка завершится.
  bool canSelect(Subscription source) {
    final owner = providers.ownerOf(source);
    if (owner == null || source.isExpired) return false;
    switch (connection.state) {
      case vpn.ConnectionState.disconnecting:
        return false;
      case vpn.ConnectionState.connecting || vpn.ConnectionState.connected:
        return connection.switchingNodeId == null;
      case vpn.ConnectionState.disconnected || vpn.ConnectionState.error:
        return true;
    }
  }

  /// Канал узла, закреплённый пользователем (null — автоматический).
  ///
  /// Новые записи хранят точный ключ (протокол + транспорт). Старые значения
  /// (`anytls`, `vlessReality`) трактуются как первый канал этого типа.
  NodeChannel? channelForNode(SubscriptionNode node) =>
      _resolver.channelForNode(node);

  /// Тип протокола закреплённого канала (legacy-представление).
  ProtocolType? protocolForNode(SubscriptionNode node) =>
      channelForNode(node)?.protocol;

  /// Фактический канал активного узла; null, если узел не активен.
  NodeChannel? actualChannelForNode(SubscriptionNode node) =>
      showCurrent && identical(current, node) ? channelForRunning(node) : null;

  /// Канал, которым [node] работает прямо сейчас, по ключу запущенного узла.
  ///
  /// Используется секцией провайдера, чтобы не пересчитывать `current` на
  /// каждую строку списка.
  NodeChannel? channelForRunning(SubscriptionNode node) =>
      _resolver.channelForRunning(node);

  /// Кандидаты подключения узла в порядке применения.
  Future<List<ServerNode>> candidatesFor(SubscriptionNode node) {
    final selection = _selection;
    final smartHint =
        selection != null && selection.smart && identical(selection.node, node)
            ? selection.protocol
            : null;
    return _resolver.candidatesFor(
      node,
      source: sourceOf(node),
      smartHint: smartHint,
    );
  }

  /// Тап по серверу: подключить, переключить (с отменой) или отключить.
  void onServerTap(SubscriptionNode node) {
    _smartChainId++;
    final source = sourceOf(node);
    if (source == null) return;
    if (!connection.state.isActive) {
      unawaited(connectTo(node));
    } else if (identical(current, node) && !isSmartActive) {
      unawaited(connection.toggle());
    } else if (canSelect(source)) {
      select(node);
    }
  }

  /// Выбор канала узла: активному узлу — живое переключение.
  Future<void> chooseProtocol(
    SubscriptionNode node,
    NodeChannel? channel,
  ) async {
    if (connection.switchingNodeId != null) return;
    final origin = connection.currentNodeOrigin;
    final list = nodes;
    await NodeProtocolChooser(
      connection: connection,
      preferences: protocolPreferences,
    ).choose(
      node: node,
      channel: channel,
      originIndex:
          origin is SubscriptionNode ? NodeLookup.indexOf(list, origin) : -1,
      nodeIndex: list.indexWhere((c) => identical(c, node)),
      autoProtocol: () =>
          servers.autoProtocolFor(node, subscription: sourceOf(node)),
      isStale: () => _disposed || connection.switchingNodeId != null,
    );
  }

  /// Подключает последний выбранный сервер (плитка, ярлык, виджет).
  Future<bool> quickConnect({
    Future<bool> Function()? confirmConnection,
    Duration settleTimeout = NotificationConstants.quickActionConnectTimeout,
  }) =>
      HomeQuickActions(connection: connection).quickConnect(
        resolveNode: () => _selection?.node ?? _defaultNode(),
        connectTo: connectTo,
        isDisposed: () => _disposed,
        confirmConnection: confirmConnection,
        settleTimeout: settleTimeout,
      );

  /// Возвращает канал активного сервера в режим «Авто» (кнопка в шторке).
  Future<bool> quickSetAuto() =>
      HomeQuickActions(connection: connection).quickSetAuto(
        node: current ?? _runningNode(),
        currentPreference: (n) =>
            protocolPreferences.channelPreferenceFor(n.id),
        chooseProtocol: chooseProtocol,
      );

  /// Переключает канал активного сервера по быстрому действию из шторки.
  Future<bool> quickSetProtocol(String? protocolName) =>
      HomeQuickActions(connection: connection).quickSetProtocol(
        protocolName: protocolName,
        node: current ?? _runningNode(),
        currentPreference: (n) =>
            protocolPreferences.channelPreferenceFor(n.id),
        chooseProtocol: chooseProtocol,
        setAuto: quickSetAuto,
      );

  /// Активный узел, найденный по id/имени/стране, когда карточка запуска
  /// неизвестна (например, после пересоздания Activity при живом туннеле).
  SubscriptionNode? _runningNode([List<SubscriptionNode>? allNodes]) =>
      _resolver.runningNode(allNodes ?? nodes, showCurrent: showCurrent);

  SubscriptionNode? _defaultNode() => _resolver.firstDefaultNode([
        for (final c in providers.all)
          if (!c.isExpired) c.subscription,
      ]);

  /// Кнопка «Умный выбор»: отключает текущий умный выбор или подбирает сервер.
  Future<SmartSelectOutcome> smartSelect(Subscription source) async {
    final revision = _revision;
    final ownerKey = providers.ownerOf(source)?.storageKey;
    final previousKey = _smartSelectingProviderKey;
    final startedHere =
        !servers.isMeasuring && canSelect(source) && ownerKey != null;
    if (startedHere) {
      _smartSelectingProviderKey = ownerKey;
      notifyListeners();
    }
    var handedOffToChain = false;
    try {
      return await HomeSmartSelection(servers: servers, connection: connection)
          .select(
        source: source,
        isAllowed: () => canSelect(source),
        isStale: () => _disposed || _revision != revision,
        onConnectedSwitch: (best, {protocol, relayHint, smartReason}) async {
          final chain = _smartChainFor(best);
          if (chain.length <= 1) {
            select(
              best,
              smart: true,
              protocol: protocol,
              relayHint: relayHint,
              smartReason: smartReason,
            );
            return;
          }
          handedOffToChain = true;
          unawaited(
            _switchSmartWithFallback(
              chain,
              source,
              chainId: ++_smartChainId,
              protocol: protocol,
              relayHint: relayHint,
              smartReason: smartReason,
            ),
          );
        },
        onConnectNew: (best, {protocol, relayHint, smartReason}) async {
          final chain = _smartChainFor(best);
          if (chain.length <= 1) {
            unawaited(
              connectTo(
                best,
                smart: true,
                protocol: protocol,
                relayHint: relayHint,
                smartReason: smartReason,
              ),
            );
            return;
          }
          handedOffToChain = true;
          unawaited(
            _connectSmartWithFallback(
              chain,
              source,
              chainId: ++_smartChainId,
              protocol: protocol,
              relayHint: relayHint,
              smartReason: smartReason,
            ),
          );
        },
      );
    } finally {
      if (startedHere &&
          !handedOffToChain &&
          _smartSelectingProviderKey == ownerKey) {
        _smartSelectingProviderKey = previousKey;
        notifyListeners();
      }
    }
  }

  /// Нажатие на карточку умного выбора провайдера.
  ///
  /// Если умный выбор уже активен для этого провайдера — отключает туннель.
  Future<SmartSelectOutcome> onSmartTap(Subscription source) async {
    final ownerKey = providers.ownerOf(source)?.storageKey ?? '';
    if (isSmartOwner(ownerKey, source)) {
      _smartChainId++;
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
    String? smartReason,
  }) {
    final source = sourceOf(node);
    if (source == null || !canSelect(source)) return;
    final active = connection.state.isActive;
    if (active && identical(current, node) && _selection?.smart == smart) {
      return;
    }
    _pin(source, node, smart, protocol, switchingTarget: active ? node : null);
    if (active) {
      unawaited(
        _switchToNode(
          node,
          smart: smart,
          relayHint: relayHint,
          smartReason: smartReason,
        ),
      );
    }
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    connection.removeListener(_connectionListener);
    super.dispose();
  }
}
