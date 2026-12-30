/// Логика подбора и запуска сервера в режиме «Умный выбор».
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../servers/controllers/server_list_controller.dart';
import '../../subscription/models/subscription.dart';
import '../../subscription/models/subscription_auto_selection.dart';
import '../../subscription/models/subscription_node.dart';
import '../models/server_node.dart' show ProtocolType, ServerNode;
import 'connection_controller.dart';
import 'home_selection_controller.dart';

/// Подбирает оптимальный сервер через [ServerListController] и упорядочивает
/// каскадные релеи с учётом подсказок бэкенда.
///
/// Выделен из `HomeSelectionController` (AGENTS.md №1, SRP).
class HomeSmartSelection {
  /// Создаёт координатор умного выбора.
  const HomeSmartSelection({
    required this.servers,
    required this.connection,
  });

  /// Контроллер пингов, скоринга и API умного выбора.
  final ServerListController servers;

  /// Контроллер туннеля.
  final ConnectionController connection;

  /// Выполняет умный подбор для [source] с защитой от устаревших ответов.
  Future<SmartSelectOutcome> select({
    required Subscription source,
    required bool Function() isAllowed,
    required bool Function() isStale,
    required void Function(
      SubscriptionNode node, {
      ProtocolType? protocol,
      String? relayHint,
      String? smartReason,
    }) onConnectedSwitch,
    required Future<void> Function(
      SubscriptionNode node, {
      ProtocolType? protocol,
      String? relayHint,
      String? smartReason,
    }) onConnectNew,
  }) async {
    if (servers.isMeasuring || !isAllowed()) {
      return SmartSelectOutcome.ignored;
    }
    if (!connection.state.isActive) {
      connection.setPreparing(true);
    }
    SubscriptionNode? best;
    try {
      best = await servers.selectSmartServerWithContext(
        subscription: source,
        // Не сбрасываем 5-минутный кэш замеров и API при переключении в той же
        // сети: сбойные узлы всё равно исключает cooldown, а смена сети
        // сбрасывает кэш в `handleNetworkHandover`.
        forceRefresh: false,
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
    if (isStale() || !isAllowed()) {
      if (!isStale()) connection.setPreparing(false);
      return SmartSelectOutcome.ignored;
    }
    final result = servers.lastSmartResult;
    if (best != null && best.autoSelectableProtocolTypes.isEmpty) {
      best = result?.rankedServers
          .where((info) => info.node.autoSelectableProtocolTypes.isNotEmpty)
          .firstOrNull
          ?.node;
    }
    if (best == null) {
      connection.setPreparing(false);
      return SmartSelectOutcome.unavailable;
    }
    final hint = result?.protocolHint;
    final relayHint = result?.relayHint;
    final reason = result?.reasonText;
    if (connection.state.isActive) {
      connection.setPreparing(false);
      onConnectedSwitch(
        best,
        protocol: hint,
        relayHint: relayHint,
        smartReason: reason,
      );
    } else {
      unawaited(
        onConnectNew(
          best,
          protocol: hint,
          relayHint: relayHint,
          smartReason: reason,
        ),
      );
    }
    return SmartSelectOutcome.applied;
  }

  /// Возвращает релеи узла, переставляя [relayHint] первым кандидатом.
  static List<ServerNode> relaysFor(
    Subscription source,
    SubscriptionNode node, {
    String? relayHint,
  }) {
    final relays = List<ServerNode>.unmodifiable([
      for (final relay in source.resolveRelayCandidates(node))
        if (relay.isAutoSelectable) relay,
    ]);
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
}
