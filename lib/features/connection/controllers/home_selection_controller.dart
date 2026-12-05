import 'dart:async';

import 'package:flutter/foundation.dart';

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
    final origin = connection.currentNodeOrigin;
    if (origin is! SubscriptionNode) return null;
    final list = nodes;
    final index = NodeLookup.indexOf(list, origin);
    return index >= 0 ? list[index] : null;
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
  /// Returns: 	rue, если туннель активен после вызова.
  Future<bool> quickConnect() async {
    if (connection.state.isActive) return true;
    if (connection.state.isTransitioning) return false;
    final node = _selection?.node ?? _defaultNode();
    if (node == null) return false;
    await connectTo(node);
    return connection.state.isActive;
  }

  /// Возвращает канал активного сервера в режим «Авто» (кнопка в шторке).
  ///
  /// Returns: 	rue, если режим применён.
  Future<bool> quickSetAuto() async {
    final node = current ?? _runningNode();
    if (node == null || protocolForNode(node) == null) return false;
    await chooseProtocol(node, null);
    return protocolForNode(node) == null;
  }

  /// Активный узел, найденный по id, когда карточка запуска неизвестна
  /// (например, после рестарта приложения при живом туннеле).
  SubscriptionNode? _runningNode() {
    final id = connection.currentNode?.id;
    if (id == null || !connection.state.isActive) return null;
    for (final node in nodes) {
      if (node.id == id) return node;
    }
    return null;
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
    SubscriptionNode? best;
    try {
      best = await servers.selectSmartServer(source);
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
      return SmartSelectOutcome.ignored;
    }
    if (best == null) return SmartSelectOutcome.unavailable;
    // Подсказка канала от бэкенда — первым кандидатом подключения.
    final hint = servers.lastSmartResult?.protocolHint;
    if (connection.state.isActive) {
      select(best, smart: true, protocol: hint);
    } else {
      unawaited(connectTo(best, smart: true, protocol: hint));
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
  }) {
    final source = sourceOf(node);
    if (source == null || !canSelect(source)) return;
    final active = connection.state.isActive;
    if (active && identical(current, node) && _selection?.smart == smart) {
      return;
    }
    _pin(source, node, smart, protocol);
    if (active) unawaited(_switchToNode(node, smart: smart));
  }

  /// Подключает сервер одним тапом: закрепляет выбор и запускает туннель.
  Future<void> connectTo(
    SubscriptionNode node, {
    bool smart = false,
    ProtocolType? protocol,
  }) async {
    final source = sourceOf(node);
    if (source == null || !canSelect(source)) return;
    _pin(source, node, smart, protocol);
    final revision = _revision;
    // Запуск закрепляет выбор, даже если подключение завершится ошибкой.
    unawaited(servers.rememberServer(node));
    // Подбор канала «Авто» — сетевой зонд; если за это время пользователь
    // выбрал другой узел, подключение отменяется.
    final candidates = await candidatesFor(node);
    if (_disposed || _revision != revision || connection.state.isActive) {
      return;
    }
    await connection.toggle(
      resolveNode:
          candidates.isNotEmpty ? () => candidates.first : node.toServerNode,
      resolveCandidates:
          candidates.isNotEmpty ? () => candidates : node.toProtocolCandidates,
      resolveRelays: () => source.resolveRelayCandidates(node),
      origin: node,
      isSmart: smart,
    );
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
    final switched = await connection.switchNode(
      candidates.first,
      fallbackNodes: candidates.skip(1).toList(growable: false),
      relayCandidates: sourceOf(node)?.resolveRelayCandidates(node) ?? const [],
      origin: node,
      isSmart: smart,
    );
    if (switched) await servers.rememberServer(node);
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
