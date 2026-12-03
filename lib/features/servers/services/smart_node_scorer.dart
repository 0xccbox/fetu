/// Умный скоринг узлов (SmartNodeScorer): многофакторный отбор лучшей связки
/// `(Cascade Relay -> Exit Node -> Protocol)` и интеграция с API провайдера.
///
/// См. `docs/reference/УМНЫЙ_ВЫБОР_СЕРВЕРА.md`.
library;

import 'package:meta/meta.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/server_constants.dart';
import '../../connection/models/server_node.dart' show ProtocolType;
import '../../subscription/models/subscription_cascade.dart';
import '../../subscription/models/subscription_node.dart';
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

    final scored = <ServerInfo>[];
    for (final node in nodes) {
      final sample = samples[node];
      final latency = sample?.latencyMs;
      final bestProto = node.bestProtocol?.protocolType;

      String? relayId;
      if (cascade != null && cascade.enabled) {
        final relays = cascade.resolveRelaysForExitNode(node.id);
        if (relays.isNotEmpty) {
          relayId = relays.first.id;
        }
      }

      final bonus = _memoryBonus(
        preferred: preferred,
        node: node,
        relayId: relayId,
      );

      final health = latency == null
          ? NodeHealthScore(
              score: 0,
              realDelayMs: -1,
              jitterMs: 0,
              packetLossPercent: 100,
              serverLoadPercent: 0,
              payloadProbePassed: false,
              networkMemoryBonus: 0,
              recommendedProtocol: bestProto,
              recommendedRelayId: relayId,
            )
          : NodeHealthScore.calculate(
              realDelayMs: latency,
              jitterMs: sample?.jitterMs ?? 0,
              packetLossPercent: sample?.packetLossPercent ?? 0,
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
  }) async {
    bool isCurrent() => shouldContinue?.call() ?? true;
    final scored = await scoreNodes(
      nodes,
      cascade: cascade,
      forceRefresh: forceRefresh,
      shouldContinue: isCurrent,
      networkFingerprint: networkFingerprint,
    );
    if (scored.isEmpty || !isCurrent()) return null;

    final url = smartSelectionUrl?.trim();
    if (url != null && url.isNotEmpty) {
      final response = await _selectFromProvider(
        url: url,
        scored: scored,
        networkKind: networkKind,
      );
      if (!isCurrent()) return null;
      if (response != null && response.hasServer) {
        // Ответ по ID нельзя однозначно сопоставить с дубликатом в подписке.
        final match =
            scored.where((info) => info.id == response.serverId).singleOrNull;
        // Прямой TCP-замер не подтверждает и не опровергает работу каскада.
        if (match != null &&
            (_isEligible(match) ||
                (match.reachable == false &&
                    match.healthScore?.recommendedRelayId != null))) {
          return SmartSelectionResult(
            server: match,
            fromProviderApi: true,
            scoredServers: scored,
            reason: 'provider_api',
            reasonText: response.reasonText,
            protocolHint: _protocolHintFor(match, response.protocol),
          );
        }
      }
    }

    if (!isCurrent()) return null;
    final ranked = scored.where(_isEligible).toList()..sort(_compareServers);
    if (ranked.isEmpty) return null;
    return SmartSelectionResult(
      server: ranked.first,
      fromProviderApi: false,
      scoredServers: scored,
      reason: 'smart_score',
    );
  }

  /// Запрос рекомендации провайдера; любой сбой — локальный скоринг.
  Future<SmartSelectApiResponse?> _selectFromProvider({
    required String url,
    required List<ServerInfo> scored,
    String? networkKind,
  }) async {
    try {
      final kind = networkKind ?? await _networkKind();
      return await _apiClient.select(
        SmartSelectApiRequest(
          url: url,
          candidates: [
            for (final info in scored)
              SmartSelectCandidate(
                id: info.id,
                host: info.node.primaryAddress ?? '',
                country: info.country,
                protocols: [
                  for (final protocol in info.node.supportedProtocolTypes)
                    protocol.name,
                ],
                rttMs: info.latencyMs,
              ),
          ],
          networkKind: kind,
          appVersion: AppConstants.appVersion,
        ),
      );
    } catch (_) {
      // Битый URL, неожиданная ошибка — не роняем умный выбор.
      return null;
    }
  }

  static bool _isEligible(ServerInfo info) {
    final health = info.healthScore;
    return info.reachable == true &&
        health != null &&
        health.payloadProbePassed &&
        health.packetLossPercent <= ServerConstants.maxPacketLossPercent;
  }

  static int _compareServers(ServerInfo a, ServerInfo b) {
    final scoreA = a.healthScore?.score ?? 0;
    final scoreB = b.healthScore?.score ?? 0;
    final scoreCmp = scoreB.compareTo(scoreA);
    if (scoreCmp != 0) return scoreCmp;

    final latA = a.latencyMs ?? 1 << 30;
    final latB = b.latencyMs ?? 1 << 30;
    return latA.compareTo(latB);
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
