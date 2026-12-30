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
  /// Возвращает фактический режим маршрутизации с учётом строгой изоляции.
  static RoutingMode effectiveMode(
    RoutingMode mode, {
    required bool strictIsolation,
  }) =>
      strictIsolation ? RoutingMode.global : mode;

  /// Возвращает правила из [rules], реально действующие в туннеле.
  ///
  /// В строгой изоляции действуют только включённые блокирующие правила.
  static List<SplitRule> effectiveActiveRules(
    List<SplitRule> rules, {
    required bool strictIsolation,
  }) =>
      List<SplitRule>.unmodifiable([
        for (final rule in rules)
          if (rule.enabled &&
              (!strictIsolation || rule.action == RuleAction.block))
            rule,
      ]);

  /// Накладывает [settings] поверх [base], возвращая итоговый снимок.
  static RoutingSnapshot apply(
    RoutingSnapshot base,
    StrictIsolationSettings settings,
  ) {
    if (!settings.enabled) {
      if (!settings.blockLanAlways) return base;
      return base.copyWith(
        bypassLocalNetwork: false,
        blockLocalNetwork: true,
      );
    }

    final blockUserRules =
        effectiveActiveRules(base.userRules, strictIsolation: true);
    final blockPackRules =
        effectiveActiveRules(base.packRules, strictIsolation: true);
    final blockRuleSets = filterRuleSets(base.ruleSets, true);

    return base.copyWith(
      mode: effectiveMode(base.mode, strictIsolation: true),
      bypassLocalNetwork: !settings.blockLan,
      blockLocalNetwork: settings.blockLan,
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
      excludePackages: const <String>[],
      pinnedExits: const [],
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
