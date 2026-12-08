/// Live-переключение работающего туннеля (Zero-Drop Live Reload).
///
/// Выделено из [VpnConnectionService] (AGENTS.md №1): сервис владеет
/// состоянием туннеля, а этот класс собирает новый конфиг sing-box,
/// вызывает `reloadConfig()` и при сбое возвращает прежний узел.
library;

import 'dart:convert';

import '../../../core/platform/vpn_method_channel.dart';
import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../models/local_rule_set_ref.dart';
import '../models/server_node.dart';
import '../models/tun_app_filters.dart';
import '../models/tunnel_core.dart';
import 'cascade_relay_resolver.dart';
import 'tunnel_config_composer.dart';
import 'tunnel_config_router.dart';
import 'tunnel_core_selector.dart';
import 'tunnel_reload_with_filters.dart';

/// Результат успешного live-переключения.
typedef LiveSwitchResult = ({
  ServerNode node,
  List<ServerNode> candidates,
});

/// Ошибка переключения с информацией, удалось ли вернуть прежний конфиг.
class LiveSwitchFailure implements Exception {
  /// Создаёт ошибку переключения.
  const LiveSwitchFailure(this.cause, {required this.rolledBack});

  /// Исходная ошибка генерации или reload.
  final Object cause;

  /// Удалось ли восстановить прежнюю конфигурацию туннеля.
  final bool rolledBack;

  @override
  String toString() => 'LiveSwitchFailure(rolledBack: $rolledBack)';
}

/// Выполняет смену узла и протокола без `disconnect()`.
class TunnelLiveSwitcher {
  /// Создаёт переключатель.
  const TunnelLiveSwitcher();

  /// Собирает упорядоченный список каналов: [node] первым, затем резервные
  /// без повторов (одинаковые узел и протокол).
  static List<ServerNode> mergeCandidates(
    ServerNode node,
    List<ServerNode> fallbackNodes,
  ) =>
      List<ServerNode>.unmodifiable([
        node,
        for (final fallback in fallbackNodes)
          if (!(fallback.id == node.id && fallback.protocol == node.protocol))
            fallback,
      ]);

  /// Переключает выходной узел через `reloadConfig`.
  ///
  /// [target] — новый узел (первый в [candidates]); [candidates] — все
  /// протоколы узла в порядке предпочтения. При ошибке возвращает прежний
  /// узел и конфиг, чтобы туннель не остался разорванным.
  ///
  /// Throws: [LiveSwitchFailure] если переключение не удалось.
  Future<LiveSwitchResult> switchNode({
    required VpnMethodChannel? channel,
    required bool isMock,
    required ServerNode target,
    required List<ServerNode> candidates,
    required CascadeRelayResolver relayResolver,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    required RoutingSnapshot? routing,
    required int? tunMtu,
    required ServerNode? previousNode,
    required List<ServerNode> previousRelays,
    required ServerNode? previousRelay,
    bool? killSwitchEnabled,
    TunnelCore? core,
  }) async {
    final selectedCore = core ?? TunnelCoreSelector.current;
    final ordered = List<ServerNode>.unmodifiable(candidates);
    if (isMock || channel == null) {
      return (node: target, candidates: ordered);
    }

    var reloadAttempted = false;
    try {
      final plan = relayResolver.buildInitialPlan(
        exitCandidates: ordered,
        core: selectedCore,
        splitRules: splitRules,
        ruleSets: ruleSets,
        routing: routing,
        tunMtu: tunMtu,
      );
      reloadAttempted = true;
      await channel.reloadWithFilters(
        plan.configJson,
        coreName: plan.core.name,
        killSwitchEnabled: killSwitchEnabled,
        appFilters: plan.appFilters,
      );
      relayResolver.setCurrent(plan.relayNode);
      return (node: plan.exitNode, candidates: ordered);
    } catch (error) {
      if (!reloadAttempted) {
        // Конфиг даже не дошёл до ядра — откатывать нечего.
        relayResolver.reset(previousRelays);
        relayResolver.setCurrent(previousRelay);
        throw LiveSwitchFailure(error, rolledBack: true);
      }
      final rolledBack = await _rollback(
        channel: channel,
        relayResolver: relayResolver,
        previousNode: previousNode,
        core: selectedCore,
        previousRelays: previousRelays,
        previousRelay: previousRelay,
        splitRules: splitRules,
        ruleSets: ruleSets,
        routing: routing,
        tunMtu: tunMtu,
        killSwitchEnabled: killSwitchEnabled,
      );
      throw LiveSwitchFailure(error, rolledBack: rolledBack);
    }
  }

  /// Переключает протокол активного узла; null — автоматический порядок.
  ///
  /// Throws: [LiveSwitchFailure] если переключение не удалось.
  Future<LiveSwitchResult> switchProtocol({
    required VpnMethodChannel? channel,
    required bool isMock,
    required ProtocolType? protocol,
    required ServerNode current,
    required List<ServerNode> candidates,
    required ServerNode? currentRelay,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    required RoutingSnapshot? routing,
    required int? tunMtu,
    bool forceReload = false,
    bool? killSwitchEnabled,
    TunnelCore? core,
  }) async {
    final selectedCore = core ?? TunnelCoreSelector.current;
    final target = _resolveTarget(
      protocol: protocol,
      candidates: candidates,
      core: selectedCore,
    );
    if (target == null) {
      throw LiveSwitchFailure(
        StateError('protocol_unavailable'),
        rolledBack: true,
      );
    }
    final reordered = List<ServerNode>.unmodifiable([
      target,
      for (final candidate in candidates)
        if (!(candidate.id == target.id &&
            candidate.protocol == target.protocol))
          candidate,
    ]);
    if (isMock || channel == null) {
      return (node: target, candidates: reordered);
    }
    // Тот же канал с тем же конфигом: перезагрузка ядра ничего не изменит,
    // но оборвёт соединения — обновляем только порядок резервных каналов.
    if (!forceReload && _isSameTunnel(current, target)) {
      return (node: target, candidates: reordered);
    }

    var reloadAttempted = false;
    try {
      final config = _generateConfig(
        target,
        core: selectedCore,
        relayNode: currentRelay,
        splitRules: splitRules,
        ruleSets: ruleSets,
        routing: routing,
        tunMtu: tunMtu,
      );
      reloadAttempted = true;
      await channel.reloadWithFilters(
        config,
        coreName: selectedCore.name,
        killSwitchEnabled: killSwitchEnabled,
        appFilters: _appFilters(selectedCore, routing, splitRules),
      );
    } catch (error) {
      if (!reloadAttempted) {
        throw LiveSwitchFailure(error, rolledBack: true);
      }
      var rolledBack = false;
      try {
        await channel.reloadWithFilters(
          _generateConfig(
            current,
            core: selectedCore,
            relayNode: currentRelay,
            splitRules: splitRules,
            ruleSets: ruleSets,
            routing: routing,
            tunMtu: tunMtu,
          ),
          coreName: selectedCore.name,
          killSwitchEnabled: killSwitchEnabled,
          appFilters: _appFilters(selectedCore, routing, splitRules),
        );
        rolledBack = true;
      } catch (_) {
        // Туннель останется в состоянии ошибки — сообщит вызывающий.
      }
      throw LiveSwitchFailure(error, rolledBack: rolledBack);
    }
    return (node: target, candidates: reordered);
  }

  /// Пробует переключиться на резервный входной релей.
  Future<bool> switchBackupRelay({
    required VpnMethodChannel? channel,
    required bool isMock,
    required ServerNode exitNode,
    required CascadeRelayResolver relayResolver,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    required RoutingSnapshot? routing,
    required int? tunMtu,
    bool? killSwitchEnabled,
    TunnelCore? core,
  }) =>
      relayResolver.switchToBackupRelay(
        channel: channel,
        isMock: isMock,
        exitNode: exitNode,
        core: core,
        splitRules: splitRules,
        ruleSets: ruleSets,
        routing: routing,
        tunMtu: tunMtu,
        killSwitchEnabled: killSwitchEnabled,
      );

  /// Совпадают ли узлы по каналу, адресу и параметрам подключения.
  static bool _isSameTunnel(ServerNode a, ServerNode b) =>
      a.id == b.id &&
      a.protocol == b.protocol &&
      a.address == b.address &&
      jsonEncode(a.config) == jsonEncode(b.config);

  /// Выбирает протокол по явному запросу или порядку провайдера.
  static ServerNode? _resolveTarget({
    required ProtocolType? protocol,
    required List<ServerNode> candidates,
    required TunnelCore core,
  }) {
    final supported = candidates
        .where(
          (candidate) => TunnelConfigRouter.canGenerate(candidate, core: core),
        )
        .toList();
    if (supported.isEmpty) return null;

    if (protocol != null) {
      for (final candidate in supported) {
        if (candidate.protocol == protocol) return candidate;
      }
      return null;
    }

    // Кандидаты уже упорядочены провайдером или выбором пользователя.
    return supported.first;
  }

  /// Восстанавливает прежний конфиг после неудачного reload.
  static Future<bool> _rollback({
    required VpnMethodChannel channel,
    required CascadeRelayResolver relayResolver,
    required ServerNode? previousNode,
    required TunnelCore core,
    required List<ServerNode> previousRelays,
    required ServerNode? previousRelay,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    required RoutingSnapshot? routing,
    required int? tunMtu,
    bool? killSwitchEnabled,
  }) async {
    relayResolver.reset(previousRelays);
    relayResolver.setCurrent(previousRelay);
    final node = previousNode;
    if (node == null) return false;
    try {
      await channel.reloadWithFilters(
        _generateConfig(
          node,
          core: core,
          relayNode: previousRelay,
          splitRules: splitRules,
          ruleSets: ruleSets,
          routing: routing,
          tunMtu: tunMtu,
        ),
        coreName: core.name,
        killSwitchEnabled: killSwitchEnabled,
        appFilters: _appFilters(core, routing, splitRules),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Результат синхронизации активного узла с обновлённой подпиской.
  ///
  /// Возвращает новый узел, кандидаты и релей; `reloaded == true`, если ядро
  /// действительно получило новый конфиг (при неизменном конфиге `reloadConfig`
  /// не вызывается, чтобы не рвать текущие сокеты).
  Future<
      ({
        ServerNode node,
        List<ServerNode> candidates,
        ServerNode? relay,
        bool reloaded
      })> syncUpdatedNode({
    required VpnMethodChannel? channel,
    required bool isMock,
    required ServerNode updatedNode,
    required List<ServerNode> updatedCandidates,
    required List<ServerNode> updatedRelays,
    required ServerNode? currentNode,
    required ServerNode? currentRelay,
    required TunnelConfigComposer config,
    required int? tunMtu,
    bool? killSwitchEnabled,
  }) async {
    final candidates = mergeCandidates(updatedNode, updatedCandidates);
    final target = currentNode == null
        ? updatedNode
        : candidates.firstWhere(
            (c) => c.protocol == currentNode.protocol,
            orElse: () => updatedNode,
          );
    final nextRelay = _matchRelay(currentRelay, updatedRelays);
    config.sync(target: target);

    if (isMock || channel == null) {
      return (
        node: target,
        candidates: candidates,
        relay: nextRelay,
        reloaded: false,
      );
    }

    final core = config.core;
    final configJson = config.generate(
      target,
      relayNode: nextRelay,
      tunMtu: tunMtu,
    );
    if (config.isUnchanged(configJson)) {
      return (
        node: target,
        candidates: candidates,
        relay: nextRelay,
        reloaded: false,
      );
    }

    await channel.reloadWithFilters(
      configJson,
      coreName: core.name,
      killSwitchEnabled: killSwitchEnabled,
      appFilters: config.appFilters,
    );
    config.markApplied(configJson);
    return (
      node: target,
      candidates: candidates,
      relay: nextRelay,
      reloaded: true,
    );
  }

  /// Перезагружает конфиг правил при изменении JSON либо по явному запросу.
  ///
  /// Возвращает `true`, если выполнялся живой `reloadConfig` (который уже
  /// атомарно передал `killSwitchEnabled` в нативный слой).
  Future<bool> applyRulesIfChanged({
    required VpnMethodChannel? channel,
    required bool isMock,
    required ServerNode? node,
    required ServerNode? relayNode,
    required TunnelConfigComposer config,
    required int? tunMtu,
    bool? killSwitchEnabled,
    bool forceReload = false,
    bool resetConnectionsOnUnchanged = false,
  }) async {
    if (isMock || node == null || channel == null) return false;
    config.sync();
    final core = config.core;
    final configJson = config.generate(
      node,
      relayNode: relayNode,
      tunMtu: tunMtu,
    );
    if (config.isUnchanged(configJson) && !forceReload) {
      if (resetConnectionsOnUnchanged) {
        final resetOk = await channel.resetConnections();
        if (!resetOk) {
          await channel.reloadWithFilters(
            configJson,
            coreName: core.name,
            killSwitchEnabled: killSwitchEnabled,
            appFilters: config.appFilters,
          );
          config.markApplied(configJson);
          return true;
        }
      }
      return false;
    }
    await channel.reloadWithFilters(
      configJson,
      coreName: core.name,
      killSwitchEnabled: killSwitchEnabled,
      appFilters: config.appFilters,
    );
    config.markApplied(configJson);
    return true;
  }

  static ServerNode? _matchRelay(
    ServerNode? current,
    List<ServerNode> updatedRelays,
  ) {
    if (updatedRelays.isEmpty) return null;
    if (current != null) {
      for (final relay in updatedRelays) {
        if (relay.id == current.id && relay.protocol == current.protocol) {
          return relay;
        }
      }
      for (final relay in updatedRelays) {
        if (relay.id == current.id) return relay;
      }
    }
    return updatedRelays.first;
  }

  static String _generateConfig(
    ServerNode node, {
    required TunnelCore core,
    required ServerNode? relayNode,
    required List<SplitRule> splitRules,
    required List<LocalRuleSetRef> ruleSets,
    required RoutingSnapshot? routing,
    required int? tunMtu,
  }) =>
      TunnelConfigRouter.generate(
        node,
        core: core,
        splitRules: splitRules,
        ruleSets: ruleSets,
        routing: routing,
        relayNode: relayNode,
        tunMtu: tunMtu,
      );

  /// Фильтры приложений для reload на ядре [core] (в YAML shoes их нет —
  /// применяет ОС, поэтому фильтры идут отдельно от конфига).
  static TunAppFilters _appFilters(
    TunnelCore core,
    RoutingSnapshot? routing,
    List<SplitRule> splitRules,
  ) =>
      TunnelConfigRouter.appFilters(
        core: core,
        routing: routing,
        splitRules: splitRules,
      );
}
