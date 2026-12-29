/// Чистые правила локального рейтинга «Умного выбора»: пригодность узла,
/// ориентир задержки для узлов без TCP-замера, сравнение и данные провайдера.
///
/// Вынесено из `SmartNodeScorer`, чтобы скорер занимался замером и сбором
/// сигналов, а формула сравнения проверялась отдельно.
library;

import '../../../core/constants/server_constants.dart';
import '../../connection/models/server_node.dart' show ProtocolType;
import '../../subscription/models/subscription_cascade.dart';
import '../../subscription/models/subscription_node.dart';
import '../models/network_profile.dart' show NetworkProfile;
import '../models/network_snapshot.dart';
import '../models/node_health_score.dart';
import '../models/node_reliability_stats.dart';
import '../models/server_info.dart';
import 'network_profile_memory.dart' show NetworkProfilePreference;
import 'ping_service.dart';

/// Правила ранжирования кандидатов в локальном «Умном выборе».
abstract final class SmartSelectionRanking {
  /// Бонус памяти сети за поддержку протокола/релея, работавшего здесь.
  static double memoryBonus({
    required NetworkProfilePreference? preferred,
    required SubscriptionNode node,
    required String? relayId,
  }) {
    if (preferred == null) return 0;
    final supportsPreferredProtocol =
        node.protocols.any((p) => p.protocolType == preferred.protocol);
    if (!supportsPreferredProtocol) return 0;
    if (preferred.relayId != null &&
        relayId != null &&
        preferred.relayId != relayId) {
      return ServerConstants.networkMemoryBonus * 0.5;
    }
    return ServerConstants.networkMemoryBonus;
  }

  /// Можно ли вообще рассматривать узел как рабочий кандидат.
  ///
  /// Для узла с TCP-портом нужен успешный замер. Узел только с UDP-каналами
  /// (Hysteria 2 / AmneziaWG) TCP-зондом не проверяется: его оценивают по
  /// данным провайдера, истории сети и весу, а не отбрасывают с нулём.
  static bool isEligible(ServerInfo info) {
    final health = info.healthScore;
    if (health == null) return false;
    if (!health.payloadProbePassed ||
        health.packetLossPercent > ServerConstants.maxPacketLossPercent) {
      return false;
    }
    if (info.reachable == true) return true;
    return info.latencyMs == null && !PingService.hasTcpPorts(info.node);
  }

  /// Есть ли у самого узла TCP-канал и подтверждён ли он замером.
  static bool hasReachableTcp(ServerInfo info) =>
      info.reachable == true && PingService.hasTcpPorts(info.node);

  /// Находит историю именно этого экземпляра узла (id + адрес входа).
  ///
  /// Записи с пустым адресом (ручные/тестовые вызовы) подходят узлу с тем же
  /// id. Иначе адрес должен принадлежать узлу, что отделяет одинаковые id у
  /// разных провайдеров и дублей.
  static NodeReliabilityStats? reliabilityFor(
    Map<String, NodeReliabilityStats>? stats,
    SubscriptionNode node,
  ) {
    if (stats == null || stats.isEmpty) return null;
    NodeReliabilityStats? best;
    var bestStamp = -1;
    for (final entry in stats.values) {
      if (entry.nodeId != node.id) continue;
      if (entry.nodeAddress.isNotEmpty &&
          !node.ownsAddress(entry.nodeAddress)) {
        continue;
      }
      final success = entry.lastSuccessAt?.millisecondsSinceEpoch ?? -1;
      final failure = entry.lastFailureAt?.millisecondsSinceEpoch ?? -1;
      final stamp = success > failure ? success : failure;
      if (best == null || stamp > bestStamp) {
        best = entry;
        bestStamp = stamp;
      }
    }
    return best;
  }

  /// Что сообщить API провайдера о доступности узла.
  ///
  /// `null` для узла без TCP-порта: TCP-зонд к нему неприменим, и отправлять
  /// `reachable: false` значило бы ложно объявить рабочий UDP-узел мёртвым.
  static bool? providerReachability(ServerInfo info) {
    if (info.reachable == true) return true;
    final health = info.healthScore;
    if (health != null && !health.payloadProbePassed) return false;
    if (PingService.hasTcpPorts(info.node)) return false;
    return null;
  }

  /// Сравнивает узлы по рейтингу здоровья с учётом веса провайдера.
  static int compare(ServerInfo a, ServerInfo b) {
    final scoreA = _weightedScore(a);
    final scoreB = _weightedScore(b);
    final scoreCmp = scoreB.compareTo(scoreA);
    if (scoreCmp != 0) return scoreCmp;

    final latA = a.latencyMs ?? 1 << 30;
    final latB = b.latencyMs ?? 1 << 30;
    return latA.compareTo(latB);
  }

  static double _weightedScore(ServerInfo info) {
    final rawWeight = info.node.weight;
    final weight = rawWeight != null && rawWeight.isFinite && rawWeight > 0
        ? rawWeight
        : 1.0;
    final value = (info.healthScore?.score ?? 0) * weight;
    if (value.isNaN) return 0;
    if (value.isInfinite) return double.maxFinite;
    return value;
  }

  /// Сортирует лучших первыми, сохраняя исходный порядок при равенстве.
  static List<ServerInfo> sortBestFirst(Iterable<ServerInfo> candidates) {
    final indexed = [
      for (final (index, info) in candidates.indexed)
        (index: index, info: info),
    ];
    indexed.sort((a, b) {
      final byScore = compare(a.info, b.info);
      return byScore != 0 ? byScore : a.index.compareTo(b.index);
    });
    return [for (final entry in indexed) entry.info];
  }

  /// Ориентир задержки для узлов, которые нельзя проверить TCP-рукопожатием.
  ///
  /// Медиана измеренных соседей: неизвестный узел считается «типичным», а не
  /// идеальным или мёртвым. Верхнего потолка нет: в очень медленной сети
  /// неизвестный UDP-узел не должен выглядеть быстрее измеренных соседей.
  static int referenceDelayMs(Iterable<int> measuredLatenciesMs) {
    final values = <int>[
      for (final ms in measuredLatenciesMs)
        if (ms >= 0) ms,
    ]..sort();
    if (values.isEmpty) return ServerConstants.neutralLatencyMs;
    final middle = values.length ~/ 2;
    final median = values.length.isOdd
        ? values[middle]
        : ((values[middle - 1] + values[middle]) / 2).round();
    return median < 1 ? 1 : median;
  }

  /// Применяет карту загрузки из ответа API ко всем узлам, включая чисто-UDP.
  static List<ServerInfo> applyProviderLoads(
    List<ServerInfo> scored,
    Map<String, double> nodeLoads, {
    required int referenceMs,
  }) {
    return List.unmodifiable([
      for (final info in scored)
        if (nodeLoads.containsKey(info.id))
          _withProviderLoad(info, nodeLoads[info.id]!, referenceMs)
        else
          info,
    ]);
  }

  static ServerInfo _withProviderLoad(
    ServerInfo info,
    double loadPercent,
    int referenceMs,
  ) {
    final health = info.healthScore;
    if (health == null) return info;
    return _recalculate(
      info,
      loadPercent: loadPercent,
      referenceMs: referenceMs,
      networkMemoryBonus: health.networkMemoryBonus,
      nodeReliabilityBonus: health.nodeReliabilityBonus,
      inFailureCooldown: health.inFailureCooldown,
    );
  }

  /// Пересчитывает здоровье по свежему профилю сети после ожидания API.
  ///
  /// Пока шёл запрос, в текущей сети могли записать сбой, успех или истечь
  /// трёхминутный кулдаун. Возвращает новый список, не меняя исходный.
  static List<ServerInfo> refreshFromProfile(
    List<ServerInfo> scored, {
    required Map<String, NodeReliabilityStats>? nodeStats,
    required NetworkProfilePreference? preferred,
    required DateTime now,
  }) {
    final referenceMs = referenceDelayMs([
      for (final info in scored)
        if (info.reachable == true && info.latencyMs != null) info.latencyMs!,
    ]);
    return List.unmodifiable([
      for (final info in scored)
        _recalculate(
          info,
          loadPercent: info.healthScore?.serverLoadPercent ??
              ServerConstants.unknownServerLoadPercent,
          referenceMs: referenceMs,
          networkMemoryBonus: _freshNetworkBonus(
            info,
            nodeStats: nodeStats,
            preferred: preferred,
            now: now,
          ),
          nodeReliabilityBonus: _freshReliabilityBonus(
            info,
            nodeStats: nodeStats,
            now: now,
          ),
          inFailureCooldown: _isCoolingDown(info, nodeStats, now),
        ),
    ]);
  }

  static double _freshNetworkBonus(
    ServerInfo info, {
    required Map<String, NodeReliabilityStats>? nodeStats,
    required NetworkProfilePreference? preferred,
    required DateTime now,
  }) {
    final cooldown = _isCoolingDown(info, nodeStats, now);
    return memoryBonus(
          preferred: preferred,
          node: info.node,
          relayId: info.healthScore?.recommendedRelayId,
        ) -
        (cooldown ? ServerConstants.nodeFailurePenalty : 0.0);
  }

  static double _freshReliabilityBonus(
    ServerInfo info, {
    required Map<String, NodeReliabilityStats>? nodeStats,
    required DateTime now,
  }) {
    if (nodeStats == null) return 0.0;
    return reliabilityFor(nodeStats, info.node)?.reliabilityBonus(now: now) ??
        0.0;
  }

  static bool _isCoolingDown(
    ServerInfo info,
    Map<String, NodeReliabilityStats>? nodeStats,
    DateTime now,
  ) {
    if (nodeStats == null) return false;
    return reliabilityFor(nodeStats, info.node)?.isInCooldown(now: now) ??
        false;
  }

  static ServerInfo _recalculate(
    ServerInfo info, {
    required double loadPercent,
    required int referenceMs,
    required double networkMemoryBonus,
    required double nodeReliabilityBonus,
    required bool inFailureCooldown,
  }) {
    final health = info.healthScore;
    if (health == null) return info;
    final latency = info.latencyMs;
    final unmeasuredUdp = latency == null &&
        !PingService.hasTcpPorts(info.node) &&
        health.payloadProbePassed &&
        health.packetLossPercent <= ServerConstants.maxPacketLossPercent;
    return ServerInfo(
      node: info.node,
      latencyMs: info.latencyMs,
      jitterMs: health.jitterMs,
      packetLossPercent: health.packetLossPercent,
      loadPercent: loadPercent,
      reachable: info.reachable,
      measuredAt: info.measuredAt,
      healthScore: NodeHealthScore.calculate(
        realDelayMs: latency ?? -1,
        latencyMeasured: latency != null || !unmeasuredUdp,
        assumedDelayMs: referenceMs,
        jitterMs: health.jitterMs,
        packetLossPercent: health.packetLossPercent,
        serverLoadPercent: loadPercent,
        payloadProbePassed: health.payloadProbePassed,
        networkMemoryBonus: networkMemoryBonus,
        nodeReliabilityBonus: nodeReliabilityBonus,
        inFailureCooldown: inFailureCooldown,
        recommendedProtocol: health.recommendedProtocol,
        recommendedRelayId: health.recommendedRelayId,
      ),
    );
  }

  /// Подсказка входного релея, только если он допустим для узла.
  static String? relayHintFor(
    SubscriptionNode node,
    String? relayId,
    SubscriptionCascade? cascade,
  ) {
    if (relayId == null ||
        relayId.isEmpty ||
        cascade == null ||
        !cascade.enabled) {
      return null;
    }
    final relays = cascade.resolveRelaysForExitNode(node.id);
    for (final relay in relays) {
      if (relay.id == relayId) return relayId;
    }
    return null;
  }

  /// Тип сети для API умного выбора; null — пусть клиент определит сам.
  static String? networkKindName(NetworkSnapshot? snapshot) {
    if (snapshot == null || !snapshot.kind.isConnected) return null;
    return snapshot.kind.wireName;
  }

  /// Подсказка протокола из ответа API, если узел её поддерживает.
  ///
  /// [allowUdp] = false (сотовая сеть в стелс-режиме) отбрасывает UDP-канал:
  /// рекомендация провайдера не должна обходить защиту от глушения UDP.
  /// [blockedProtocols] — протоколы с недавними сбоями в этой сети: такая
  /// подсказка не применяется, даже если провайдер вернул её из кэша или не
  /// учёл `network.blocked_protocols`.
  static ProtocolType? protocolHintFor(
    ServerInfo match,
    String? name, {
    bool allowUdp = true,
    Iterable<String> blockedProtocols = const <String>[],
  }) {
    if (name == null || name.isEmpty) return null;
    final type = ProtocolType.values
        .where((protocol) => protocol.name == name)
        .firstOrNull;
    if (type == null) return null;
    if (!allowUdp) {
      final matching = match.node.protocols.where(
        (protocol) => protocol.protocolType == type,
      );
      final udpOnly = type.isUdp ||
          (matching.isNotEmpty && matching.every((p) => p.isUdpOnly));
      if (udpOnly) return null;
    }
    if (blockedProtocols.contains(type.name)) return null;
    return match.node.supportedProtocolTypes.contains(type) ? type : null;
  }

  /// Имена протоколов с недавними сбоями в профиле сети (передаются API и
  /// отсекают устаревшие подсказки протокола на клиенте).
  static Set<String> blockedProtocolNames(NetworkProfile? profile) {
    if (profile == null) return const <String>{};
    return {
      for (final entry in profile.stats.entries)
        if (entry.value.consecutiveFailures > 0) entry.key.name,
    };
  }
}
