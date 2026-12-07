/// Применяет политику режима «Строгая изоляция» к снимку маршрутизации.
///
/// Не модифицирует сохранённые правила пользователя: при выключении режима
/// прежние настройки Split Tunneling и LAN возвращаются без потерь.
library;

import '../../connection/models/local_rule_set_ref.dart';
import '../../settings/models/strict_isolation_settings.dart';
import '../models/routing_mode.dart';
import '../models/routing_snapshot.dart';
import '../models/rule_action.dart';
import '../models/split_rule.dart';

/// Чистый резолвер строгой политики маршрутизации (AGENTS.md, правило 1).
abstract final class IsolationPolicyResolver {
  /// Накладывает [settings] поверх [base], возвращая итоговый снимок.
  static RoutingSnapshot apply(
    RoutingSnapshot base,
    StrictIsolationSettings settings,
  ) {
    if (!settings.enabled) return base;

    final blockUserRules = List<SplitRule>.unmodifiable([
      for (final rule in base.userRules)
        if (rule.enabled && rule.action == RuleAction.block) rule,
    ]);
    final blockPackRules = List<SplitRule>.unmodifiable([
      for (final rule in base.packRules)
        if (rule.enabled && rule.action == RuleAction.block) rule,
    ]);
    final blockRuleSets = filterRuleSets(base.ruleSets, true);

    return base.copyWith(
      mode: RoutingMode.global,
      bypassLocalNetwork: !settings.blockLan,
      splitDnsEnabled: false,
      userRules: blockUserRules,
      packRules: blockPackRules,
      ruleSets: blockRuleSets,
      bypassDomains: const <String>[],
      captiveBypassDomains: const <String>[],
      blockStun: true,
      blockStunPorts: true,
      strictIsolation: true,
      ipv6Enabled: false,
    );
  }

  /// Оставляет только блокирующие `.srs`-наборы, если включена строгая изоляция.
  static List<LocalRuleSetRef> filterRuleSets(
    List<LocalRuleSetRef> refs,
    bool strictIsolation,
  ) {
    if (!strictIsolation) return refs;
    return List<LocalRuleSetRef>.unmodifiable([
      for (final ref in refs)
        if (ref.action == RuleAction.block) ref,
    ]);
  }
}
