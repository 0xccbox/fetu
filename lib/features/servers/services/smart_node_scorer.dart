/// Умный скоринг узлов (SmartNodeScorer): многофакторный отбор лучшей связки
/// `(Cascade Relay -> Exit Node -> Protocol)` и интеграция с API провайдера.
///
/// См. `docs/reference/УМНЫЙ_ВЫБОР_СЕРВЕРА.md`.
library;

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:meta/meta.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/server_constants.dart';
import '../../connection/models/server_node.dart' show ProtocolType;
import '../../subscription/models/subscription_cascade.dart';
import '../../subscription/models/subscription_node.dart';
import '../../subscription/services/subscription_url_policy.dart';
import '../models/node_health_score.dart';
import '../models/server_info.dart';
import '../models/smart_select_api.dart';
import 'network_profile_memory.dart';
import 'ping_service.dart';
import 'smart_select_api_client.dart';

/// Результат умного выбора сервера.
@immutable
class SmartSelectionResult {
  /// Создаёт результат умного выбора.
  const SmartSelectionResult({
    required this.server,
    required this.fromProviderApi,
    this.scoredServers = const <ServerInfo>[],
    this.reason,
    this.reasonText,
    this.protocolHint,
    this.relayHint,
  });

  /// Выбранный сервер с оценкой качества.
  final ServerInfo server;

  /// Полный список оценённых серверов для кэширования пингов в UI.
  final List<ServerInfo> scoredServers;

  /// Был ли сервер выбран API провайдера (`true`) или локально (`false`).
  final bool fromProviderApi;

  /// Причина выбора (`lowest_load`, `lowest_ping`, `smart_score`...).
  final String? reason;

  /// Человекочитаемая причина от провайдера («Свободнее на 40%»).
  final String? reasonText;

  /// Подсказка канала от провайдера (не приказ): применяется первым
  /// кандидатом подключения, не пишется в персистентный preference.
  final ProtocolType? protocolHint;

  /// Рекомендованный входной релей каскада (`cascade.relays[].id`), если задан API.
  final String? relayHint;
}

/// Движок многофакторного скоринга узлов.
class SmartNodeScorer {
  /// Создаёт скорер.
  ///
  /// [apiClient] подменяет реальный обмен с бэкендом (тесты).
  SmartNodeScorer({
    required PingService pingService,
    NetworkProfileMemory? networkMemory,
    SmartSelectApiClient? apiClient,
  })  : _pingService = pingService,
        _networkMemory = networkMemory ?? NetworkProfileMemory(),
        _apiClient = apiClient ?? SmartSelectApiClient();

  final PingService _pingService;
  final NetworkProfileMemory _networkMemory;
  final SmartSelectApiClient _apiClient;
  final Map<String, DateTime> _failedNodes = <String, DateTime>{};

  static const double _nodeFailurePenalty = 35.0;

  /// Помечает узел как недавно сбойный (на окно [ServerConstants.nodeFailureCooldown]),
  /// чтобы умный выбор временно отдал приоритет другим узлам.
  void reportNodeFailure(String nodeId, {DateTime? at}) {
    if (nodeId.isEmpty) return;
    final now = at ?? DateTime.now();
    _pruneExpiredFailures(now);
    _failedNodes[nodeId] = now;
  }

  void _pruneExpiredFailures(DateTime now) {
    _failedNodes.removeWhere(
      (_, failedAt) =>
          now.difference(failedAt) >= ServerConstants.nodeFailureCooldown,
    );
  }

  double _failurePenaltyFor(String nodeId, DateTime now) {
    final failedAt = _failedNodes[nodeId];
    if (failedAt == null) return 0;
    if (now.difference(failedAt) >= ServerConstants.nodeFailureCooldown) {
      _failedNodes.remove(nodeId);
      return 0;
    }
    return _nodeFailurePenalty;
  }

  /// Рассчитывает [ServerInfo] и [NodeHealthScore] для каждого узла подписки.
  /// [shouldContinue] позволяет отбросить замер после смены подписки.
  Future<List<ServerInfo>> scoreNodes(
    List<SubscriptionNode> nodes, {
    SubscriptionCascade? cascade,
    bool forceRefresh = false,
    bool Function()? shouldContinue,
    String? networkFingerprint,
  }) async {
    bool isCurrent() => shouldContinue?.call() ?? true;
    if (nodes.isEmpty || !isCurrent()) return const <ServerInfo>[];

    final samples = await _pingService.measureAll(
      nodes,
      forceRefresh: forceRefresh,
      shouldContinue: isCurrent,
    );
    if (!isCurrent()) return const <ServerInfo>[];
    // Отпечаток сети уже известен вызывающему — не зондируем сеть повторно.
    final preferred = await _networkMemory.getPreferred(
      fingerprint: networkFingerprint,
    );
    if (!isCurrent()) return const <ServerInfo>[];

    final now = DateTime.now();
    _pruneExpiredFailures(now);

    final scored = <ServerInfo>[];
    for (final node in nodes) {
      final relays = cascade != null && cascade.enabled
          ? cascade.resolveRelaysForExitNode(node.id)
          : const <CascadeRelay>[];
      final relay = relays.isNotEmpty ? relays.first : null;
      final relayId = relay?.id;

      var sample = samples[node];
      if ((sample == null || !sample.isReachable) && relay != null) {
        // Если выходная нода каскада закрыта напрямую от клиента, меряем
        // доступность входного релея каскада — именно до него строится соединение.
        final relaySample = await _pingService.measureNode(
          relay.toSubscriptionNode(),
          forceRefresh: forceRefresh,
          shouldContinue: isCurrent,
        );
        if (!isCurrent()) return const <ServerInfo>[];
        if (relaySample.isReachable) {
          sample = relaySample;
        }
      }

      final latency = sample?.latencyMs;
      final bestProto = node.bestProtocol?.protocolType;
      final bonus = _memoryBonus(
            preferred: preferred,
            node: node,
            relayId: relayId,
          ) -
          _failurePenaltyFor(node.id, now);

      final health = latency == null
          ? NodeHealthScore(
              score: 0,
              realDelayMs: -1,
              jitterMs: 0,
              packetLossPercent: 100,
              serverLoadPercent: node.loadPercent ?? 0,
              payloadProbePassed: false,
              networkMemoryBonus: 0,
              recommendedProtocol: bestProto,
              recommendedRelayId: relayId,
            )
          : NodeHealthScore.calculate(
              realDelayMs: latency,
              jitterMs: sample?.jitterMs ?? 0,
              packetLossPercent: sample?.packetLossPercent ?? 0,
              serverLoadPercent: node.loadPercent ?? 0,
              payloadProbePassed: sample?.payloadProbePassed ?? true,
              networkMemoryBonus: bonus,
              recommendedProtocol: bestProto,
              recommendedRelayId: relayId,
            );

      scored.add(
        ServerInfo(
          node: node,
          latencyMs: latency,
          jitterMs: sample?.jitterMs ?? 0,
          packetLossPercent: sample?.packetLossPercent ?? 0,
          reachable: sample?.isReachable ?? false,
          healthScore: health,
          measuredAt: sample?.measuredAt,
        ),
      );
    }

    return List.unmodifiable(scored);
  }

  /// Выбирает узел по ответу провайдера ([smartSelectionUrl]) или по замерам.
  /// Возвращает null, если нет подходящего узла или [shouldContinue] отменил выбор.
  Future<SmartSelectionResult?> selectBestNode(
    List<SubscriptionNode> nodes, {
    String? smartSelectionUrl,
    SubscriptionCascade? cascade,
    bool forceRefresh = false,
    bool Function()? shouldContinue,
    String? networkFingerprint,
    String? networkKind,
    String? currentServerId,
    ProtocolType? currentProtocol,
    String? currentRelayId,
    Duration? smartSelectionTimeout,
    Duration? smartSelectionCacheTtl,
    bool bypassApiCache = false,
  }) async {
    bool isCurrent() => shouldContinue?.call() ?? true;
    var scored = await scoreNodes(
      nodes,
      cascade: cascade,
      forceRefresh: forceRefresh,
      shouldContinue: isCurrent,
      networkFingerprint: networkFingerprint,
    );
    if (scored.isEmpty || !isCurrent()) return null;

    final url = smartSelectionUrl?.trim();
    // Запросы узлов и RTT уходят на URL провайдера: только по TLS (аудит M-7).
    if (url != null && SubscriptionUrlPolicy.isSecureHttps(url)) {
      final response = await _selectFromProvider(
        url: url,
        scored: scored,
        cascade: cascade,
        networkFingerprint: networkFingerprint,
        networkKind: networkKind,
        currentServerId: currentServerId,
        currentProtocol: currentProtocol,
        currentRelayId: currentRelayId,
        timeout: smartSelectionTimeout,
        cacheTtl: smartSelectionCacheTtl,
        bypassCache: bypassApiCache || forceRefresh,
      );
      if (!isCurrent()) return null;
      if (response != null) {
        if (response.nodeLoads.isNotEmpty) {
          scored = _applyProviderLoads(scored, response.nodeLoads);
        }
        if (response.hasServer) {
          // Ответ по ID нельзя однозначно сопоставить с дубликатом в подписке.
          final match =
              scored.where((info) => info.id == response.serverId).singleOrNull;
          // Прямой TCP-замер не опровергает каскад или чисто-UDP узел.
          if (match != null &&
              (_isEligible(match) ||
                  (match.reachable == false &&
                      (match.healthScore?.recommendedRelayId != null ||
                          !PingService.hasTcpPorts(match.node))))) {
            return SmartSelectionResult(
              server: match,
              fromProviderApi: true,
              scoredServers: scored,
              reason: 'provider_api',
              reasonText: response.reasonText,
              protocolHint: _protocolHintFor(match, response.protocol),
              relayHint: _relayHintFor(match.node, response.relayId, cascade),
            );
          }
        }
      }
    }

    if (!isCurrent()) return null;
    final ranked = scored.where(_isEligible).toList()..sort(_compareServers);
    if (ranked.isNotEmpty) {
      return SmartSelectionResult(
        server: ranked.first,
        fromProviderApi: false,
        scoredServers: scored,
        reason: 'smart_score',
      );
    }

    // Если TCP-узлов нет или все доступные маршруты чисто-UDP (Hysteria2/AWG),
    // не блокируем подбор пустым TCP-портом.
    final udpOnly = scored
        .where((info) => !PingService.hasTcpPorts(info.node))
        .toList()
      ..sort(_compareServers);
    if (udpOnly.isEmpty) return null;
    return SmartSelectionResult(
      server: udpOnly.first,
      fromProviderApi: false,
      scoredServers: scored,
      reason: 'smart_score',
    );
  }

  /// Запрос рекомендации провайдера; любой сбой — локальный скоринг.
  Future<SmartSelectApiResponse?> _selectFromProvider({
    required String url,
    required List<ServerInfo> scored,
    SubscriptionCascade? cascade,
    String? networkFingerprint,
    String? networkKind,
    String? currentServerId,
    ProtocolType? currentProtocol,
    String? currentRelayId,
    Duration? timeout,
    Duration? cacheTtl,
    bool bypassCache = false,
  }) async {
    try {
      final kind = networkKind ?? await _networkKind();
      final profile = networkFingerprint == null
          ? null
          : await _networkMemory.getProfile(fingerprint: networkFingerprint);
      final blocked = profile == null
          ? const <String>[]
          : [
              for (final entry in profile.stats.entries)
                if (entry.value.consecutiveFailures > 0) entry.key.name,
            ];
      final protocolRtts = await _pingService.measureProtocolsAll([
        for (final info in scored) info.node,
      ]);
      final relayRtts = <String, int>{};
      if (cascade != null && cascade.enabled) {
        final seenRelays = <String, CascadeRelay>{};
        for (final info in scored) {
          for (final r in cascade.resolveRelaysForExitNode(info.id)) {
            seenRelays.putIfAbsent(r.id, () => r);
          }
        }
        final relaySamples = await _pingService.measureAll(
          [for (final relay in seenRelays.values) relay.toSubscriptionNode()],
        );
        for (final entry in relaySamples.entries) {
          final ms = entry.value.latencyMs;
          if (entry.value.isReachable && ms != null) {
            relayRtts[entry.key.id] = ms;
          }
        }
      }
      return await _apiClient.select(
        SmartSelectApiRequest(
          url: url,
          candidates: [
            for (var i = 0; i < scored.length; i++)
              SmartSelectCandidate(
                id: scored[i].id,
                host: scored[i].node.primaryAddress ?? '',
                country: scored[i].country,
                protocols: [
                  for (final protocol in scored[i].node.supportedProtocolTypes)
                    protocol.name,
                ],
                rttMs: scored[i].latencyMs,
                protocolRttsMs: {
                  for (final entry in protocolRtts[i].entries)
                    entry.key.name: entry.value,
                },
                relayId: scored[i].healthScore?.recommendedRelayId,
                relayRttMs: scored[i].healthScore?.recommendedRelayId != null
                    ? relayRtts[scored[i].healthScore!.recommendedRelayId!]
                    : null,
                loadPercent: scored[i].node.loadPercent,
                reachable: scored[i].reachable,
              ),
          ],
          networkKind: kind,
          appVersion: AppConstants.appVersion,
          currentServerId: currentServerId,
          currentProtocol: currentProtocol?.name,
          currentRelayId: currentRelayId,
          blockedProtocols: blocked,
          platform: kIsWeb ? 'web' : Platform.operatingSystem,
          timeout: timeout,
          cacheTtl: cacheTtl,
          bypassCache: bypassCache,
        ),
      );
    } catch (_) {
      // Битый URL, неожиданная ошибка — не роняем умный выбор.
      return null;
    }
  }

  List<ServerInfo> _applyProviderLoads(
    List<ServerInfo> scored,
    Map<String, double> nodeLoads,
  ) {
    return List.unmodifiable([
      for (final info in scored)
        if (nodeLoads.containsKey(info.id) && info.reachable == true)
          ServerInfo(
            node: info.node,
            latencyMs: info.latencyMs,
            jitterMs: info.jitterMs,
            packetLossPercent: info.packetLossPercent,
            reachable: info.reachable,
            measuredAt: info.measuredAt,
            healthScore: NodeHealthScore.calculate(
              realDelayMs: info.latencyMs ?? -1,
              jitterMs: info.jitterMs,
              packetLossPercent: info.packetLossPercent,
              serverLoadPercent: nodeLoads[info.id]!,
              payloadProbePassed: info.healthScore?.payloadProbePassed ?? true,
              networkMemoryBonus: info.healthScore?.networkMemoryBonus ?? 0,
              recommendedProtocol: info.healthScore?.recommendedProtocol,
              recommendedRelayId: info.healthScore?.recommendedRelayId,
            ),
          )
        else
          info,
    ]);
  }

  static bool _isEligible(ServerInfo info) {
    final health = info.healthScore;
    return info.reachable == true &&
        health != null &&
        health.payloadProbePassed &&
        health.packetLossPercent <= ServerConstants.maxPacketLossPercent;
  }

  static int _compareServers(ServerInfo a, ServerInfo b) {
    final scoreA = (a.healthScore?.score ?? 0) * (a.node.weight ?? 1.0);
    final scoreB = (b.healthScore?.score ?? 0) * (b.node.weight ?? 1.0);
    final scoreCmp = scoreB.compareTo(scoreA);
    if (scoreCmp != 0) return scoreCmp;

    final latA = a.latencyMs ?? 1 << 30;
    final latB = b.latencyMs ?? 1 << 30;
    return latA.compareTo(latB);
  }

  static String? _relayHintFor(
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

  static double _memoryBonus({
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

  /// Обезличенный тип текущей сети по префиксу отпечатка
  /// (`wifi:`/`cell:`/`eth:`) — для запроса умного выбора.
  Future<String> _networkKind() async {
    final fingerprint = await _networkMemory.currentFingerprint();
    final prefix = fingerprint.split(':').first.toLowerCase();
    return switch (prefix) {
      'wifi' => 'wifi',
      'cell' => 'cellular',
      'eth' => 'ethernet',
      _ => 'other',
    };
  }

  /// Подсказка протокола ответа, если узел её поддерживает.
  static ProtocolType? _protocolHintFor(ServerInfo match, String? name) {
    if (name == null || name.isEmpty) return null;
    final type = ProtocolType.values
        .where((protocol) => protocol.name == name)
        .firstOrNull;
    if (type == null) return null;
    return match.node.supportedProtocolTypes.contains(type) ? type : null;
  }
}
