/// Резолвер каскадных релеев и резервных конфигураций для туннеля.
///
/// Выделен из [VpnConnectionService] для соблюдения принципа SRP (AGENTS.md #1).
library;

import '../../../core/constants/diagnostics_constants.dart';
import '../../../core/platform/vpn_method_channel.dart';
import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../models/config_generation_exception.dart';
import '../models/local_rule_set_ref.dart';
import '../models/server_node.dart';
import '../models/tun_app_filters.dart';
import '../models/tunnel_core.dart';
import 'tunnel_config_router.dart';
import 'tunnel_core_selector.dart';

/// План генерации конфигурации с выбранным выходным узлом и опциональным релеем.
class RelayConnectionPlan {
  /// Создаёт план подключения.
  const RelayConnectionPlan({
    required this.exitNode,
    required this.configJson,
    this.core = TunnelCore.singBox,
    this.relayNode,
    this.appFilters = const TunAppFilters(),
  });

  /// Выбранный выходной узел.
  final ServerNode exitNode;

  /// Входной каскадный узел (если используется).
  final ServerNode? relayNode;

  /// Сгенерированная конфигурация для [core].
  final String configJson;

  /// Ядро, которому нужно передать этот конфиг.
  final TunnelCore core;

  /// Фильтры приложений Android (`VpnService.Builder`) для этого плана.
  final TunAppFilters appFilters;
}

/// Управляет кандидатами входных каскадов и историей отказавших релеев.
class CascadeRelayResolver {
  List<ServerNode> _relayCandidates = const <ServerNode>[];
  ServerNode? _currentRelayNode;
  final Set<String> _failedSignatures = <String>{};

  /// Активный входной релей (если подключён каскад).
  ServerNode? get currentRelayNode => _currentRelayNode;

  /// Все кандидаты релеев текущей сессии.
  List<ServerNode> get relayCandidates => _relayCandidates;

  /// Инициализирует список кандидатов перед новым подключением.
  void reset(List<ServerNode> relayCandidates) {
    _relayCandidates = List.unmodifiable(relayCandidates);
    _failedSignatures.clear();
    _currentRelayNode =
        _relayCandidates.isNotEmpty ? _relayCandidates.first : null;
  }

  /// Очищает состояние после отключения.
  void clear() {
    _relayCandidates = const <ServerNode>[];
    _currentRelayNode = null;
    _failedSignatures.clear();
  }

  /// Фиксирует текущий активный релей.
  void setCurrent(ServerNode? relay) {
    _currentRelayNode = relay;
  }

  /// Помечает релей как отказавший.
  void markFailed(ServerNode relay) {
    _failedSignatures.add(signature(relay));
  }

  /// Есть ли живой резервный релей, отличный от текущего.
  bool get hasBackupRelay => nextBackupRelay() != null;

  /// Подбирает первую валидную конфигурацию из кандидатов протоколов и релеев.
  ///
  /// [allowCoreFallback] — при подключении разрешено уйти на запасной sing-box,
  /// если shoes не собрал конфиг; живое переключение ядро не меняет.
  ///
  /// Throws: [ConfigGenerationException] если ни одна пара не валидна.
  RelayConnectionPlan buildInitialPlan({
    required List<ServerNode> exitCandidates,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    RoutingSnapshot? routing,
    int? tunMtu,
    TunnelCore? core,
    bool allowCoreFallback = false,
  }) {
    final selectedCore = core ?? TunnelCoreSelector.current;
    final relaysToTry = _relayCandidates.isEmpty
        ? const <ServerNode?>[null]
        : <ServerNode?>[..._relayCandidates];
    ConfigGenerationException? lastError;

    for (final relay in relaysToTry) {
      for (final exitNode in exitCandidates) {
        try {
          final generated = _generate(
            exitNode,
            core: selectedCore,
            allowCoreFallback: allowCoreFallback,
            relayNode: relay,
            splitRules: splitRules,
            ruleSets: ruleSets,
            routing: routing,
            tunMtu: tunMtu,
          );
          return RelayConnectionPlan(
            exitNode: exitNode,
            relayNode: relay,
            configJson: generated.configJson,
            core: generated.core,
            appFilters: TunnelConfigRouter.appFilters(
              core: generated.core,
              routing: routing,
              splitRules: splitRules,
            ),
          );
        } on ConfigGenerationException catch (e) {
          lastError = e;
        }
      }
    }
    throw lastError ??
        const ConfigGenerationException('Нет валидных кандидатов подключения');
  }

  /// Возвращает следующий резервный релей, способный сгенерировать конфиг.
  ServerNode? nextBackupRelay({TunnelCore? core}) {
    final current = _currentRelayNode;
    if (current == null || _relayCandidates.isEmpty) return null;
    final currentSig = signature(current);
    for (final candidate in _relayCandidates) {
      final sig = signature(candidate);
      if (sig == currentSig || _failedSignatures.contains(sig)) continue;
      if (!TunnelConfigRouter.canGenerate(candidate, core: core)) continue;
      return candidate;
    }
    return null;
  }

  /// Строит конфигурацию для следующего резервного релея (если доступен).
  RelayConnectionPlan? buildBackupPlan({
    required ServerNode exitNode,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    RoutingSnapshot? routing,
    int? tunMtu,
    TunnelCore? core,
    bool allowCoreFallback = false,
  }) {
    final selectedCore = core ?? TunnelCoreSelector.current;
    while (true) {
      final relay = nextBackupRelay(core: selectedCore);
      if (relay == null) return null;
      try {
        final generated = _generate(
          exitNode,
          core: selectedCore,
          allowCoreFallback: allowCoreFallback,
          relayNode: relay,
          splitRules: splitRules,
          ruleSets: ruleSets,
          routing: routing,
          tunMtu: tunMtu,
        );
        return RelayConnectionPlan(
          exitNode: exitNode,
          relayNode: relay,
          configJson: generated.configJson,
          core: generated.core,
          appFilters: TunnelConfigRouter.appFilters(
            core: generated.core,
            routing: routing,
            splitRules: splitRules,
          ),
        );
      } on ConfigGenerationException {
        markFailed(relay);
      }
    }
  }

  /// Конфиг пары (узел, релей) на [core]; с [allowCoreFallback] — с запасным ядром.
  static ({String configJson, TunnelCore core}) _generate(
    ServerNode node, {
    required TunnelCore core,
    required bool allowCoreFallback,
    required ServerNode? relayNode,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    required RoutingSnapshot? routing,
    required int? tunMtu,
  }) =>
      allowCoreFallback
          ? TunnelConfigRouter.generateWithFallback(
              node,
              core: core,
              splitRules: splitRules,
              ruleSets: ruleSets,
              routing: routing,
              relayNode: relayNode,
              tunMtu: tunMtu,
            )
          : (
              configJson: TunnelConfigRouter.generate(
                node,
                core: core,
                splitRules: splitRules,
                ruleSets: ruleSets,
                routing: routing,
                relayNode: relayNode,
                tunMtu: tunMtu,
              ),
              core: core,
            );

  /// Уникальная сигнатура релея (id + адрес + протокол).
  static String signature(ServerNode relay) =>
      '${relay.id}:${relay.address}:${relay.protocol.name}';

  /// Собирает первичный план и подключается с автоматическим фолбэком релеев.
  ///
  /// Ядро сессии приходит уже выбранным ([core]): служба не принимает reload с
  /// другим ядром, поэтому подключение — последняя точка, где ядро может
  /// смениться на запасной sing-box.
  Future<ServerNode> connectCandidates({
    required VpnMethodChannel channel,
    required ServerNode node,
    required List<ServerNode> protocolCandidates,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    RoutingSnapshot? routing,
    int? tunMtu,
    bool? killSwitchEnabled,
    TunnelCore? core,
  }) {
    final candidates = [
      node,
      for (final c in protocolCandidates)
        if (c.protocol != node.protocol) c,
    ];
    final plan = buildInitialPlan(
      exitCandidates: candidates,
      core: core,
      allowCoreFallback: true,
      splitRules: splitRules,
      ruleSets: ruleSets,
      routing: routing,
      tunMtu: tunMtu,
    );
    return connectWithRelayFallback(
      channel: channel,
      plan: plan,
      splitRules: splitRules,
      ruleSets: ruleSets,
      routing: routing,
      tunMtu: tunMtu,
      killSwitchEnabled: killSwitchEnabled,
      allowCoreFallback: true,
    );
  }

  /// Выполняет первичное подключение по [plan], переключаясь на резервные релеи при сбое.
  Future<ServerNode> connectWithRelayFallback({
    required VpnMethodChannel channel,
    required RelayConnectionPlan plan,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    RoutingSnapshot? routing,
    int? tunMtu,
    bool? killSwitchEnabled,
    bool allowCoreFallback = false,
  }) async {
    setCurrent(plan.relayNode);
    try {
      await channel.connect(
        plan.configJson,
        coreName: plan.core.name,
        killSwitchEnabled: killSwitchEnabled,
        includePackages: plan.appFilters.includePackages,
        excludePackages: plan.appFilters.excludePackages,
      );
      return plan.exitNode;
    } on VpnChannelException catch (e) {
      if (_isFatalConnectError(e.code)) rethrow;
      final failedRelay = plan.relayNode;
      if (failedRelay == null || _relayCandidates.length < 2) rethrow;
      markFailed(failedRelay);
      while (true) {
        final next = buildBackupPlan(
          exitNode: plan.exitNode,
          core: plan.core,
          allowCoreFallback: allowCoreFallback,
          splitRules: splitRules,
          ruleSets: ruleSets,
          routing: routing,
          tunMtu: tunMtu,
        );
        if (next == null) rethrow;
        try {
          await channel.connect(
            next.configJson,
            coreName: next.core.name,
            killSwitchEnabled: killSwitchEnabled,
            includePackages: next.appFilters.includePackages,
            excludePackages: next.appFilters.excludePackages,
          );
          setCurrent(next.relayNode);
          return next.exitNode;
        } on VpnChannelException catch (err) {
          if (_isFatalConnectError(err.code)) rethrow;
          if (next.relayNode != null) markFailed(next.relayNode!);
        }
      }
    }
  }

  static bool _isFatalConnectError(String? code) => const {
        'VPN_PERMISSION_DENIED',
        'PERMISSION_TIMEOUT',
        'CONNECT_TIMEOUT',
        'VPN_CORE_UNAVAILABLE',
        DiagnosticsConstants.windowsCoreIntegrityError,
        'VPN_ELEVATION_REQUIRED',
      }.contains(code);

  /// Переключает активный туннель на следующий резервный релей через `reloadConfig`.
  Future<bool> switchToBackupRelay({
    required VpnMethodChannel? channel,
    required bool isMock,
    required ServerNode exitNode,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    RoutingSnapshot? routing,
    int? tunMtu,
    bool? killSwitchEnabled,
    TunnelCore? core,
  }) async {
    final selectedCore = core ?? TunnelCoreSelector.current;
    final currentRelay = _currentRelayNode;
    if (currentRelay == null) return false;

    markFailed(currentRelay);
    if (isMock) {
      final nextRelay = nextBackupRelay(core: selectedCore);
      if (nextRelay == null) return false;
      setCurrent(nextRelay);
      return true;
    }
    if (channel == null) return false;

    while (true) {
      final plan = buildBackupPlan(
        exitNode: exitNode,
        core: selectedCore,
        splitRules: splitRules,
        ruleSets: ruleSets,
        routing: routing,
        tunMtu: tunMtu,
      );
      if (plan == null) return false;
      try {
        await channel.reloadConfig(
          plan.configJson,
          coreName: plan.core.name,
          killSwitchEnabled: killSwitchEnabled,
          includePackages: plan.appFilters.includePackages,
          excludePackages: plan.appFilters.excludePackages,
        );
        setCurrent(plan.relayNode);
        return true;
      } on VpnChannelException {
        if (plan.relayNode != null) markFailed(plan.relayNode!);
      }
    }
  }
}
