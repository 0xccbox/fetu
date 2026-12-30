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
import 'smart_selection_ranking.dart';

part 'smart_provider_node_matcher.dart';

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
    this.rankedServers = const <ServerInfo>[],
  });

  /// Выбранный сервер с оценкой качества.
  final ServerInfo server;

  /// Лучшие пригодные кандидаты по убыванию рейтинга (первый обычно равен
  /// [server]); нужен «Умному выбору», чтобы при смерти каналов первого узла
  /// перейти к следующему серверу, а не откатываться к старому.
  final List<ServerInfo> rankedServers;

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

  /// Сбрасывает кэш рекомендаций API провайдера (при смене физической сети).
  void clearApiCache() => _apiClient.clearCache();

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
    // Сначала разрешаем фактические маршруты (прямой узел или входной релей),
    // чтобы ориентир задержки для UDP считался по уже измеренным соседям.
    final resolved =
        <({PingSample? sample, String? relayId, bool unmeasuredUdp})>[];
    for (final node in nodes) {
      final relays = cascade != null && cascade.enabled
          ? cascade.resolveRelaysForExitNode(node.id)
          : const <CascadeRelay>[];
      final relay = relays.isNotEmpty ? relays.first : null;
      var sample = samples[node];
      var probeApplicable = PingService.hasTcpPorts(node);
      if ((sample == null || !sample.isReachable) && relay != null) {
        // Если выходная нода каскада закрыта напрямую от клиента, меряем
        // доступность входного релея — именно до него строится соединение.
        final relayNode = relay.toSubscriptionNode();
        probeApplicable = probeApplicable || PingService.hasTcpPorts(relayNode);
        final relaySample = await _pingService.measureNode(
          relayNode,
          forceRefresh: forceRefresh,
          shouldContinue: isCurrent,
        );
        if (!isCurrent()) return const <ServerInfo>[];
        if (relaySample.isReachable) sample = relaySample;
      }
      final reachable = sample?.isReachable ?? false;
      final route = (
        sample: sample,
        relayId: relay?.id,
        // Неизвестность только если TCP-зонд действительно неприменим.
        // Проваленный замер релея — это проверенная недоступность, не нейтраль.
        unmeasuredUdp: !reachable && !probeApplicable,
      );
      resolved.add(route);
    }

    final referenceMs = SmartSelectionRanking.referenceDelayMs([
      for (final entry in resolved)
        if (entry.sample?.isReachable ?? false) entry.sample!.latencyMs!,
    ]);
    // Профиль читаем после всех сетевых ожиданий: пока шли замеры, история
    // сбоев/успехов в этой сети могла измениться.
    final profile = await _networkMemory.getProfile(
      fingerprint: networkFingerprint,
    );
    if (!isCurrent()) return const <ServerInfo>[];
    final preferred = profile?.toPreference();
    final nodeReliability = profile?.nodeReliability;
    final now = DateTime.now();
    final scored = <ServerInfo>[];
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      final route = resolved[i];
      final sample = route.sample;
      final relayId = route.relayId;
      final latency = sample?.latencyMs;
      final bestProto = node.bestProtocol?.protocolType;
      final stats = SmartSelectionRanking.reliabilityFor(nodeReliability, node);
      final inCooldown = stats?.isInCooldown(now: now) ?? false;
      final bonus = SmartSelectionRanking.memoryBonus(
            preferred: preferred,
            node: node,
            relayId: relayId,
          ) -
          (inCooldown ? ServerConstants.nodeFailurePenalty : 0.0);
      final reliability = stats?.reliabilityBonus(now: now) ?? 0.0;

      final health = route.unmeasuredUdp
          ? NodeHealthScore.calculate(
              realDelayMs: -1,
              latencyMeasured: false,
              assumedDelayMs: referenceMs,
              serverLoadPercent: node.loadPercent,
              networkMemoryBonus: bonus,
              nodeReliabilityBonus: reliability,
              inFailureCooldown: inCooldown,
              recommendedProtocol: bestProto,
              recommendedRelayId: relayId,
            )
          : NodeHealthScore.calculate(
              realDelayMs: latency ?? -1,
              jitterMs: sample?.jitterMs ?? 0,
              packetLossPercent: sample?.packetLossPercent ?? 100,
              serverLoadPercent: node.loadPercent,
              payloadProbePassed: sample?.payloadProbePassed ?? false,
              networkMemoryBonus: bonus,
              nodeReliabilityBonus: reliability,
              inFailureCooldown: inCooldown,
              recommendedProtocol: bestProto,
              recommendedRelayId: relayId,
            );

      scored.add(
        ServerInfo(
          node: node,
          latencyMs: latency,
          jitterMs: route.unmeasuredUdp ? 0 : (sample?.jitterMs ?? 0),
          packetLossPercent:
              route.unmeasuredUdp ? 0 : (sample?.packetLossPercent ?? 0),
          loadPercent: health.serverLoadPercent,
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
  ///
  /// [preferTcpTransport] — сотовая сеть в стелс-режиме: при наличии рабочего
  /// TCP-маршрута не выбираем чисто-UDP узлы и не применяем UDP-подсказку API.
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
    bool preferTcpTransport = false,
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
      // Пока запрос API выполнялся, в профиле сети могли появиться сбой,
      // успех или истёк кулдаун — пересчитываем рейтинг перед выбором.
      final freshProfile = await _networkMemory.getProfile(
        fingerprint: networkFingerprint,
      );
      if (!isCurrent()) return null;
      scored = SmartSelectionRanking.refreshFromProfile(
        scored,
        nodeStats: freshProfile?.nodeReliability,
        preferred: freshProfile?.toPreference(),
        now: DateTime.now(),
      );
      if (response != null) {
        if (response.nodeLoads.isNotEmpty) {
          final referenceMs = SmartSelectionRanking.referenceDelayMs([
            for (final info in scored)
              if (info.reachable == true && info.latencyMs != null)
                info.latencyMs!,
          ]);
          scored = SmartSelectionRanking.applyProviderLoads(
            scored,
            response.nodeLoads,
            referenceMs: referenceMs,
          );
        }
        if (response.hasServer) {
          // При дубликатах id выбираем лучший из них детерминированно,
          // а не игнорируем ответ провайдера целиком (C13).
          final match = _matchProviderNode(scored, response.serverId);
          final health = match?.healthScore;
          final isStealthUdp = preferTcpTransport &&
              match != null &&
              !PingService.hasTcpPorts(match.node);
          final hasTcpAlternative = isStealthUdp &&
              scored.any(
                (info) =>
                    !identical(info, match) &&
                    SmartSelectionRanking.hasReachableTcp(info) &&
                    info.healthScore?.inFailureCooldown != true &&
                    SmartSelectionRanking.isEligible(info),
              );
          // Свежий локальный сбой важнее ответа API. Прямой TCP-замер не
          // опровергает каскад с TCP-выходом (его может подтвердить провайдер),
          // но проваленный замер релея чисто-UDP узла — уже проверенная смерть.
          final cascadeOverride = match != null &&
              match.reachable == false &&
              health?.recommendedRelayId != null &&
              PingService.hasTcpPorts(match.node);
          final blockedProtocols =
              SmartSelectionRanking.blockedProtocolNames(freshProfile);
          if (match != null &&
              health?.inFailureCooldown != true &&
              !hasTcpAlternative &&
              (SmartSelectionRanking.isEligible(match) || cascadeOverride)) {
            final localPool = _rankLocalPool(
              scored,
              preferTcpTransport: preferTcpTransport,
            );
            return SmartSelectionResult(
              server: match,
              rankedServers: List.unmodifiable([
                match,
                for (final info in localPool)
                  if (!identical(info, match)) info,
              ]),
              fromProviderApi: true,
              scoredServers: scored,
              reason: 'provider_api',
              reasonText: response.reasonText,
              protocolHint: SmartSelectionRanking.protocolHintFor(
                match,
                response.protocol,
                allowUdp: !preferTcpTransport,
                blockedProtocols: blockedProtocols,
              ),
              relayHint: SmartSelectionRanking.relayHintFor(
                match.node,
                response.relayId,
                cascade,
              ),
            );
          }
        }
      }
    }

    if (!isCurrent()) return null;
    final pool = _rankLocalPool(scored, preferTcpTransport: preferTcpTransport);
    if (pool.isEmpty) return null;
    return SmartSelectionResult(
      server: pool.first,
      rankedServers: List.unmodifiable(pool),
      fromProviderApi: false,
      scoredServers: scored,
      reason: 'smart_score',
    );
  }

  /// Локальный порядок пригодных кандидатов с учётом кулдауна и TCP на сотовой.
  static List<ServerInfo> _rankLocalPool(
    List<ServerInfo> scored, {
    required bool preferTcpTransport,
  }) {
    final ranked = SmartSelectionRanking.sortBestFirst(
      scored.where(SmartSelectionRanking.isEligible),
    );
    final healthyRanked = [
      for (final info in ranked)
        if (info.healthScore?.inFailureCooldown != true) info,
    ];
    var pool = healthyRanked.isNotEmpty ? healthyRanked : ranked;
    if (preferTcpTransport) {
      final tcpPool = [
        for (final info in pool)
          if (SmartSelectionRanking.hasReachableTcp(info)) info,
      ];
      if (tcpPool.isNotEmpty) pool = tcpPool;
    }
    return pool;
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
                reachable:
                    SmartSelectionRanking.providerReachability(scored[i]),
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
}
