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
import 'tunnel_config_composer.dart';
import 'tunnel_module_coordinator.dart';

/// План генерации конфигурации с выбранным выходным узлом и опциональным релеем.
class RelayConnectionPlan {
  /// Создаёт план подключения.
  const RelayConnectionPlan({
    required this.exitNode,
    required this.configJson,
    this.relayNode,
  });

  /// Выбранный выходной узел.
  final ServerNode exitNode;

  /// Входной каскадный узел (если используется).
  final ServerNode? relayNode;

  /// Сгенерированная JSON-конфигурация `sing-box`.
  final String configJson;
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

  /// Асинхронно подбирает план, запуская модули для каждой пары кандидатов.
  Future<RelayConnectionPlan> buildInitialPlanAsync({
    required List<ServerNode> exitCandidates,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    RoutingSnapshot? routing,
    int? tunMtu,
    ServerNode Function(ServerNode node)? decorator,
    TunnelModuleCoordinator? modules,
  }) async {
    final hasRelayCandidates = _relayCandidates.isNotEmpty;
    final hasModuleExit = exitCandidates.any((node) => node.isModuleTransport);
    final relaysToTry = <ServerNode?>[
      if (hasRelayCandidates) ..._relayCandidates else null,
      if (hasRelayCandidates && hasModuleExit) null,
    ];
    ConfigGenerationException? lastError;

    for (final relay in relaysToTry) {
      for (final exitNode in exitCandidates) {
        if (relay == null &&
            hasRelayCandidates &&
            !exitNode.isModuleTransport) {
          continue;
        }
        try {
          final decoratedExit = decorator?.call(exitNode) ?? exitNode;
          final decoratedRelay =
              relay == null ? null : decorator?.call(relay) ?? relay;
          final preparation = modules == null
              ? const TunnelModulePreparation()
              : await modules.preparePair(decoratedExit, decoratedRelay);
          final configJson = TunnelConfigComposer.generateConfig(
            decoratedExit,
            relayNode: decoratedRelay,
            splitRules: splitRules,
            ruleSets: ruleSets,
            routing: routing,
            tunMtu: tunMtu,
            moduleEndpoints: preparation.endpoints,
            moduleDnsServers: preparation.dnsServersByModule,
          );
          return RelayConnectionPlan(
            exitNode: exitNode,
            relayNode: relay,
            configJson: configJson,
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
  ServerNode? nextBackupRelay() {
    final current = _currentRelayNode;
    if (current == null || _relayCandidates.isEmpty) return null;
    final currentSig = signature(current);
    for (final candidate in _relayCandidates) {
      if (!candidate.isAutoSelectable) continue;
      final sig = signature(candidate);
      if (sig == currentSig || _failedSignatures.contains(sig)) continue;
      if (!TunnelConfigComposer.canGenerate(candidate)) continue;
      return candidate;
    }
    return null;
  }

  /// Асинхронно строит конфигурацию для следующего резервного релея.
  Future<RelayConnectionPlan?> buildBackupPlanAsync({
    required ServerNode exitNode,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    RoutingSnapshot? routing,
    int? tunMtu,
    ServerNode Function(ServerNode node)? decorator,
    TunnelModuleCoordinator? modules,
  }) async {
    while (true) {
      final relay = nextBackupRelay();
      if (relay == null) return null;
      try {
        final decoratedExit = decorator?.call(exitNode) ?? exitNode;
        final decoratedRelay = decorator?.call(relay) ?? relay;
        final preparation = modules == null
            ? const TunnelModulePreparation()
            : await modules.preparePair(decoratedExit, decoratedRelay);
        final configJson = TunnelConfigComposer.generateConfig(
          decoratedExit,
          relayNode: decoratedRelay,
          splitRules: splitRules,
          ruleSets: ruleSets,
          routing: routing,
          tunMtu: tunMtu,
          moduleEndpoints: preparation.endpoints,
          moduleDnsServers: preparation.dnsServersByModule,
        );
        return RelayConnectionPlan(
          exitNode: exitNode,
          relayNode: relay,
          configJson: configJson,
        );
      } on ConfigGenerationException {
        markFailed(relay);
      }
    }
  }

  /// Уникальная сигнатура релея (id + адрес + протокол).
  static String signature(ServerNode relay) =>
      '${relay.id}:${relay.address}:${relay.protocol.name}';

  /// Собирает первичный план и подключается с автоматическим фолбэком релеев.
  ///
  /// [isAborted] останавливает перебор и запрещает мутацию общего состояния
  /// резолвера, если попытку уже отменили или сменили новой.
  Future<ServerNode> connectCandidates({
    required VpnMethodChannel channel,
    required ServerNode node,
    required List<ServerNode> protocolCandidates,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    RoutingSnapshot? routing,
    int? tunMtu,
    bool? killSwitchEnabled,
    ServerNode Function(ServerNode node)? decorator,
    bool Function()? isAborted,
    TunnelModuleCoordinator? modules,
  }) async {
    final candidates = [
      node,
      for (final c in protocolCandidates)
        if (!(c.id == node.id && c.candidateKey == node.candidateKey)) c,
    ];
    final plan = await buildInitialPlanAsync(
      exitCandidates: candidates,
      splitRules: splitRules,
      ruleSets: ruleSets,
      routing: routing,
      tunMtu: tunMtu,
      decorator: decorator,
      modules: modules,
    );
    return connectWithRelayFallback(
      channel: channel,
      plan: plan,
      splitRules: splitRules,
      ruleSets: ruleSets,
      routing: routing,
      tunMtu: tunMtu,
      killSwitchEnabled: killSwitchEnabled,
      decorator: decorator,
      isAborted: isAborted,
      modules: modules,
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
    ServerNode Function(ServerNode node)? decorator,
    bool Function()? isAborted,
    TunnelModuleCoordinator? modules,
  }) async {
    bool aborted() => isAborted?.call() == true;
    final snapshotRelays = List<ServerNode>.of(_relayCandidates);
    final failedSigs = <String>{};
    if (!aborted()) setCurrent(plan.relayNode);
    try {
      await channel.connect(
        plan.configJson,
        killSwitchEnabled: killSwitchEnabled,
      );
      return plan.exitNode;
    } on VpnChannelException catch (e) {
      if (aborted() || _isFatalConnectError(e.code)) rethrow;
      final failedRelay = plan.relayNode;
      if (failedRelay == null || snapshotRelays.length < 2) rethrow;
      failedSigs.add(signature(failedRelay));
      markFailed(failedRelay);
      while (true) {
        if (aborted()) rethrow;
        final next = await _buildBackupFromSnapshotAsync(
          exitNode: plan.exitNode,
          relayCandidates: snapshotRelays,
          failedSignatures: failedSigs,
          currentRelay: failedRelay,
          splitRules: splitRules,
          ruleSets: ruleSets,
          routing: routing,
          tunMtu: tunMtu,
          decorator: decorator,
          modules: modules,
        );
        if (next == null) rethrow;
        if (aborted()) rethrow;
        try {
          await channel.connect(
            next.configJson,
            killSwitchEnabled: killSwitchEnabled,
          );
          if (!aborted()) setCurrent(next.relayNode);
          return next.exitNode;
        } on VpnChannelException catch (err) {
          if (aborted() || _isFatalConnectError(err.code)) rethrow;
          if (next.relayNode != null) {
            final sig = signature(next.relayNode!);
            failedSigs.add(sig);
            markFailed(next.relayNode!);
          }
        }
      }
    }
  }

  Future<RelayConnectionPlan?> _buildBackupFromSnapshotAsync({
    required ServerNode exitNode,
    required List<ServerNode> relayCandidates,
    required Set<String> failedSignatures,
    required ServerNode currentRelay,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    RoutingSnapshot? routing,
    int? tunMtu,
    ServerNode Function(ServerNode node)? decorator,
    TunnelModuleCoordinator? modules,
  }) async {
    final currentSig = signature(currentRelay);
    for (final relay in relayCandidates) {
      if (!relay.isAutoSelectable) continue;
      final sig = signature(relay);
      if (sig == currentSig || failedSignatures.contains(sig)) continue;
      if (!TunnelConfigComposer.canGenerate(relay)) continue;
      try {
        final decoratedExit = decorator?.call(exitNode) ?? exitNode;
        final decoratedRelay = decorator?.call(relay) ?? relay;
        final preparation = modules == null
            ? const TunnelModulePreparation()
            : await modules.preparePair(decoratedExit, decoratedRelay);
        final configJson = TunnelConfigComposer.generateConfig(
          decoratedExit,
          relayNode: decoratedRelay,
          splitRules: splitRules,
          ruleSets: ruleSets,
          routing: routing,
          tunMtu: tunMtu,
          moduleEndpoints: preparation.endpoints,
          moduleDnsServers: preparation.dnsServersByModule,
        );
        return RelayConnectionPlan(
          exitNode: exitNode,
          relayNode: relay,
          configJson: configJson,
        );
      } on ConfigGenerationException {
        failedSignatures.add(sig);
      }
    }
    return null;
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
    ServerNode Function(ServerNode node)? decorator,
    TunnelModuleCoordinator? modules,
  }) async {
    final currentRelay = _currentRelayNode;
    if (currentRelay == null) return false;

    markFailed(currentRelay);
    if (isMock) {
      final nextRelay = nextBackupRelay();
      if (nextRelay == null) return false;
      setCurrent(nextRelay);
      return true;
    }
    if (channel == null) return false;

    while (true) {
      final plan = await buildBackupPlanAsync(
        exitNode: exitNode,
        splitRules: splitRules,
        ruleSets: ruleSets,
        routing: routing,
        tunMtu: tunMtu,
        decorator: decorator,
        modules: modules,
      );
      if (plan == null) return false;
      try {
        await channel.reloadConfig(
          plan.configJson,
          killSwitchEnabled: killSwitchEnabled,
        );
        setCurrent(plan.relayNode);
        return true;
      } on VpnChannelException {
        if (plan.relayNode != null) markFailed(plan.relayNode!);
      }
    }
  }
}
