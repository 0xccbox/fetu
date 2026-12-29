/// Разрешение узлов и каналов для главного экрана.
///
/// Выделено из [HomeSelectionController] для соблюдения SRP и лимита строк (AGENTS.md #1).
library;

import '../../subscription/models/subscription.dart';
import '../../subscription/models/subscription_auto_selection.dart';
import '../../subscription/models/subscription_node.dart';
import '../models/node_channel.dart';
import '../models/protocol_type.dart';
import '../models/server_node.dart' show ProtocolType, ServerNode;
import 'connection_controller.dart';
import 'node_protocol_preference_controller.dart';

/// Чистые вычисления активного узла, сохранённого канала и кандидатов.
class HomeChannelResolver {
  /// Создаёт резолвер с колбэками чтения текущего состояния.
  const HomeChannelResolver({
    required this.connection,
    required this.protocolPreferences,
    required this.autoProtocolFor,
    required this.defaultNodeFor,
  });

  /// Контроллер текущего туннеля.
  final ConnectionController connection;

  /// Сохранённые предпочтения каналов.
  final NodeProtocolPreferenceController protocolPreferences;

  /// Подбор лучшего протокола под текущую сеть в режиме «Авто».
  final Future<ProtocolType?> Function(
    SubscriptionNode node,
    Subscription? subscription,
  ) autoProtocolFor;

  /// Сервер по умолчанию для провайдера (последний или первый).
  final SubscriptionNode? Function(Subscription? subscription) defaultNodeFor;

  /// Канал узла, закреплённый пользователем (null — «Авто»).
  NodeChannel? channelForNode(SubscriptionNode node) =>
      node.resolveChannelPreference(
        protocolPreferences.channelPreferenceFor(node.id),
      );

  /// Канал, которым [node] работает прямо сейчас, по ключу запущенного узла.
  NodeChannel? channelForRunning(SubscriptionNode node) {
    final running = connection.currentNode;
    if (running == null) return null;
    return node.channelForKey(running.effectiveChannelKey) ??
        node.firstChannelOf(running.protocol);
  }

  /// Кандидаты подключения узла в порядке применения.
  ///
  /// Приоритет: ручное закрепление → подсказка умного выбора → лучший канал
  /// для текущей сети («Авто») → порядок провайдера.
  Future<List<ServerNode>> candidatesFor(
    SubscriptionNode node, {
    required Subscription? source,
    required ProtocolType? smartHint,
  }) async {
    final pinned = channelForNode(node);
    final validSmartHint =
        smartHint?.isAutoSelectable == true ? smartHint : null;
    final auto = pinned == null && validSmartHint == null
        ? await autoProtocolFor(node, source)
        : null;
    final validAuto = auto?.isAutoSelectable == true ? auto : null;
    final preferred = pinned?.protocol ?? validSmartHint ?? validAuto;
    final preferredChannel = pinned?.key ??
        (preferred == null ? null : node.firstChannelOf(preferred)?.key);
    final running = connection.currentNode;
    final preferredEntry =
        running != null && running.id == node.id ? running.entryId : null;
    return node.toAutoProtocolCandidates(
      preferred: preferred,
      preferredChannelKey: preferredChannel,
      preferredEntryId: preferredEntry,
      pinnedChannelKey: pinned?.key,
    );
  }

  /// Активный узел, найденный по id/имени/стране, когда карточка запуска
  /// неизвестна (например, после пересоздания Activity при живом туннеле).
  SubscriptionNode? runningNode(
    List<SubscriptionNode> allNodes, {
    required bool showCurrent,
  }) {
    final running = connection.currentNode;
    if (running == null || !showCurrent) return null;
    SubscriptionNode? match;
    for (final node in allNodes) {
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

  /// Подписка, которой принадлежит [node] среди активных контроллеров.
  static Subscription? sourceOf(
    SubscriptionNode node,
    Iterable<
            ({
              bool isExpired,
              List<SubscriptionNode> nodes,
              Subscription? subscription
            })>
        controllers,
  ) {
    for (final c in controllers) {
      if (c.isExpired) continue;
      if (c.nodes.any((candidate) => identical(candidate, node))) {
        return c.subscription;
      }
    }
    return null;
  }

  /// Первый подходящий узел среди активных (не истёкших) подписок.
  SubscriptionNode? firstDefaultNode(Iterable<Subscription?> subscriptions) {
    for (final subscription in subscriptions) {
      if (subscription == null || subscription.isExpired) continue;
      final node = subscription.firstConnectableNode(
        preferred: defaultNodeFor(subscription),
        pinnedKeyFor: protocolPreferences.channelPreferenceFor,
      );
      if (node != null) return node;
    }
    return null;
  }

  /// Есть ли у узла автоматически доступный канал или ручное закрепление.
  bool hasConnectableChannel(SubscriptionNode node) {
    final pinned = channelForNode(node);
    return node
        .toAutoProtocolCandidates(pinnedChannelKey: pinned?.key)
        .isNotEmpty;
  }
}
