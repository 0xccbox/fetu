/// Автоматический выбор каналов узла с учётом `autoSelectable`.
library;

import '../../connection/models/server_node.dart';
import 'subscription.dart';
import 'subscription_node.dart';

/// Расширения [SubscriptionNode] для автовыбора и ручного закрепления.
extension SubscriptionNodeAutoSelection on SubscriptionNode {
  /// Поддерживаемые протоколы, допустимые в автоматическом выборе.
  List<ProtocolType> get autoSelectableProtocolTypes =>
      List<ProtocolType>.unmodifiable([
        for (final protocol in supportedProtocolTypes)
          if (protocol.isAutoSelectable) protocol,
      ]);

  /// Кандидаты для автоматического режима.
  ///
  /// Не автоматически выбираемые модули исключаются. Явно закреплённый
  /// пользователем канал [pinnedChannelKey] сохраняется первым, даже если его
  /// протокол имеет `autoSelectable=false`.
  List<ServerNode> toAutoProtocolCandidates({
    ProtocolType? preferred,
    String? preferredChannelKey,
    String? preferredEntryId,
    String? pinnedChannelKey,
  }) {
    final pinned = pinnedChannelKey?.trim();
    final all = toProtocolCandidates(
      preferred: preferred,
      preferredChannelKey: preferredChannelKey,
      preferredEntryId: preferredEntryId,
    );
    return List<ServerNode>.unmodifiable([
      for (final candidate in all)
        if (candidate.isAutoSelectable ||
            (pinned != null &&
                pinned.isNotEmpty &&
                candidate.matchesSwitchKey(pinned)))
          candidate,
    ]);
  }
}

/// Выбор первого узла подписки, который можно подключить автоматически.
extension SubscriptionAutoSelection on Subscription {
  /// Предпочитает [preferred], но пропускает unpinned узлы без доступных
  /// автоматических каналов и ищет следующий подходящий узел подписки.
  SubscriptionNode? firstConnectableNode({
    SubscriptionNode? preferred,
    String? Function(String nodeId)? pinnedKeyFor,
  }) {
    bool canConnect(SubscriptionNode node) => node
        .toAutoProtocolCandidates(
          pinnedChannelKey: pinnedKeyFor?.call(node.id),
        )
        .isNotEmpty;

    if (preferred != null && canConnect(preferred)) return preferred;
    for (final node in selectableNodes) {
      if (canConnect(node)) return node;
    }
    return null;
  }
}
