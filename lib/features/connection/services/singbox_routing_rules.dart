/// Общие фильтры и слияние правил для DNS- и route-секций sing-box.
library;

import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/rule_action.dart';
import '../../split_tunnel/models/rule_type.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../models/local_rule_set_ref.dart';

/// Общие операции над пользовательскими и пакетными правилами.
class SingBoxRoutingRules {
  const SingBoxRoutingRules._();

  /// Является ли набор `.srs` чисто IP-списком (для DNS он не применяется).
  static bool isIpOnlyRuleSet(LocalRuleSetRef ref) {
    if (ref.isIpOnly) return true;
    final lower = ref.tag.toLowerCase();
    return lower.contains('geoip') ||
        lower.contains('cidr') ||
        lower.startsWith('ip-') ||
        lower.startsWith('ip_') ||
        lower.contains('-ip') ||
        lower.contains('_ip');
  }

  /// В строгой изоляции действуют только блокировки; остальные правила
  /// пользователя не должны туда просачиваться (включая «через сервер»).
  static List<SplitRule> effectiveRules(
    List<SplitRule> rules, {
    required bool strictIsolation,
  }) =>
      strictIsolation
          ? [
              for (final rule in rules)
                if (rule.action == RuleAction.block) rule,
            ]
          : rules;

  /// Дополнительные инлайн-правила, переданные вместе с routing-снимком.
  static List<SplitRule> extraUserRules({
    required RoutingSnapshot? routing,
    required List<SplitRule> splitRules,
    required List<SplitRule> userRules,
    required List<SplitRule> packRules,
    required bool strictIsolation,
    required bool android,
    required bool desktop,
  }) {
    if (routing == null || splitRules.isEmpty) return const <SplitRule>[];
    final extra = dedupeExtraRules(
      splitRules,
      userRules,
      packRules,
      android: android,
      desktop: desktop,
    );
    return strictIsolation
        ? [
            for (final r in extra)
              if (r.action == RuleAction.block) r,
          ]
        : extra;
  }

  /// Оставляет только правила, применимые на текущей платформе.
  static List<SplitRule> platformSupportedRules(
    List<SplitRule> rules, {
    required bool android,
    required bool desktop,
  }) =>
      [
        for (final rule in rules)
          if (rule.type == RuleType.app
              ? android
              : rule.type == RuleType.process
                  ? desktop
                  : true)
            rule,
      ];

  /// Убирает из [extra] уже известные правила и неприменимые на платформе.
  static List<SplitRule> dedupeExtraRules(
    List<SplitRule> extra,
    List<SplitRule> userRules,
    List<SplitRule> packRules, {
    required bool android,
    required bool desktop,
  }) {
    final seen = {
      for (final r in userRules) r.id,
      for (final r in packRules) r.id,
    };
    return platformSupportedRules(
      [
        for (final r in extra)
          if (seen.add(r.id)) r,
      ],
      android: android,
      desktop: desktop,
    );
  }

  /// Объединяет наборы `.srs` снимка и дополнительных источников без дублей.
  static List<LocalRuleSetRef> mergeRuleSets(
    RoutingSnapshot? routing,
    List<LocalRuleSetRef> extra,
  ) {
    final strictIsolation = routing?.strictIsolation ?? false;
    final merged = <LocalRuleSetRef>[];
    final seenTags = <String>{};
    for (final ref in [
      if (routing != null) ...routing.ruleSets,
      ...extra,
    ]) {
      if (strictIsolation && ref.action != RuleAction.block) continue;
      if (ref.tag.isEmpty || ref.path.isEmpty) continue;
      if (seenTags.add(ref.tag)) {
        merged.add(ref);
      }
    }
    return merged;
  }
}
