/// Снимок правил маршрутизации для генерации конфигурации туннеля.
///
/// Держит актуальные Split Tunneling / `.srs` / routing-данные и освобождает
/// [VpnConnectionService] от повторяющейся сборки конфига (AGENTS.md №1).
library;

import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/rule_action.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../models/local_rule_set_ref.dart';
import '../models/server_node.dart';
import 'singbox_config_generator.dart';

/// Провайдер текущих правил раздельного туннелирования.
typedef SplitRulesProvider = List<SplitRule> Function();

/// Провайдер текущих кэшированных `.srs`-наборов правил.
typedef RuleSetsProvider = List<LocalRuleSetRef> Function();

/// Провайдер полного 3-слойного снимка маршрутизации (режим, Split-DNS, пакеты).
typedef RoutingSnapshotProvider = RoutingSnapshot Function();

/// Собирает и кэширует актуальный снимок правил для генератора `sing-box`.
class TunnelConfigComposer {
  /// Создаёт композер из провайдеров правил и маршрутизации.
  TunnelConfigComposer({
    List<SplitRule> Function()? splitRulesProvider,
    List<LocalRuleSetRef> Function()? ruleSetsProvider,
    RoutingSnapshot? Function()? routingSnapshotProvider,
  })  : _splitRulesProvider = splitRulesProvider,
        _ruleSetsProvider = ruleSetsProvider,
        _routingSnapshotProvider = routingSnapshotProvider;

  final List<SplitRule> Function()? _splitRulesProvider;
  final List<LocalRuleSetRef> Function()? _ruleSetsProvider;
  final RoutingSnapshot? Function()? _routingSnapshotProvider;

  /// Актуальные инлайн-правила (если routing-снимок недоступен).
  List<SplitRule> splitRules = const <SplitRule>[];

  /// Активные локальные `.srs`-наборы.
  List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[];

  /// Полный 3-слойный снимок маршрутизации (приоритетнее инлайн-правил).
  RoutingSnapshot? routing;

  /// Узел, для которого идёт сборка правил (только во время [sync]).
  ServerNode? syncTarget;

  String? _lastAppliedConfigJson;

  /// Совпадает ли [configJson] с последней применённой в ядре конфигурацией.
  bool isUnchanged(String configJson) => _lastAppliedConfigJson == configJson;

  /// Фиксирует [configJson] как применённый в активном туннеле.
  void markApplied(String configJson) {
    _lastAppliedConfigJson = configJson;
  }

  /// Генерирует и запоминает снимок конфигурации для [node] (без броска).
  void markNodeApplied(
    ServerNode? node, {
    ServerNode? relayNode,
    int? tunMtu,
  }) {
    if (node == null) return;
    try {
      _lastAppliedConfigJson = generate(
        node,
        relayNode: relayNode,
        tunMtu: tunMtu,
      );
    } on Object {
      // Игнорируем ошибку сборки снимка; следующий reload выполнится штатно.
    }
  }

  /// Сбрасывает снимок применённой конфигурации (при отключении/сбое).
  void resetApplied() {
    _lastAppliedConfigJson = null;
  }

  /// Проверяет, поддерживается ли конфигурация [node] генератором `sing-box`.
  static bool canGenerate(ServerNode node) =>
      SingBoxConfigGenerator.canGenerate(node);

  /// Собирает JSON-конфигурацию `sing-box` из готовых списков правил.
  static String generateConfig(
    ServerNode node, {
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
    RoutingSnapshot? routing,
    ServerNode? relayNode,
    int? tunMtu,
  }) =>
      SingBoxConfigGenerator.generate(
        node,
        splitRules: splitRules,
        ruleSets: ruleSets,
        routing: routing,
        relayNode: relayNode,
        tunMtu: tunMtu,
      );

  /// Обновляет снимок из провайдеров перед генерацией конфига.
  ///
  /// [target] — узел, к которому переключаются: по нему провайдер правил
  /// выбирает список провайдера (текущий узел ещё прежний).
  void sync({ServerNode? target}) {
    syncTarget = target;
    try {
      routing = _routingSnapshotProvider?.call();
    } finally {
      syncTarget = null;
    }
    splitRules = routing == null
        ? (_splitRulesProvider?.call() ?? const <SplitRule>[])
        : const <SplitRule>[];
    final rawRuleSets = _ruleSetsProvider?.call() ?? const <LocalRuleSetRef>[];
    ruleSets = routing != null && routing!.strictIsolation
        ? List<LocalRuleSetRef>.unmodifiable([
            for (final ref in rawRuleSets)
              if (ref.action == RuleAction.block) ref,
          ])
        : rawRuleSets;
  }

  /// Генерирует JSON-конфигурацию `sing-box` для [node].
  String generate(
    ServerNode node, {
    ServerNode? relayNode,
    int? tunMtu,
  }) =>
      SingBoxConfigGenerator.generate(
        node,
        splitRules: splitRules,
        ruleSets: ruleSets,
        routing: routing,
        relayNode: relayNode,
        tunMtu: tunMtu,
      );
}
