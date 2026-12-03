/// Снимок правил маршрутизации для генерации конфигурации sing-box.
///
/// Держит актуальные Split Tunneling / `.srs` / routing-данные и освобождает
/// [VpnConnectionService] от повторяющейся сборки конфига (AGENTS.md №1).
library;

import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../models/local_rule_set_ref.dart';
import '../models/server_node.dart';
import 'singbox_config_generator.dart';

/// Собирает и кэширует актуальный снимок правил для генератора.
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

  /// Обновляет снимок из провайдеров перед генерацией конфига.
  void sync() {
    routing = _routingSnapshotProvider?.call();
    splitRules = routing == null
        ? (_splitRulesProvider?.call() ?? const <SplitRule>[])
        : const <SplitRule>[];
    ruleSets = _ruleSetsProvider?.call() ?? const <LocalRuleSetRef>[];
  }

  /// Генерирует конфигурацию sing-box для [node].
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
