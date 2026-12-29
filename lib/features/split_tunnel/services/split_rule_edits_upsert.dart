part of 'split_rule_edits.dart';

/// Добавляет или обновляет одиночное доменное правило (Слой 1).
RuleEdit _upsertUserDomain(
  List<SplitRule> rules,
  String domain,
  RuleAction action,
) {
  final existingIdx = rules.indexWhere(
    (r) => !r.builtin && r.type == RuleType.domainSuffix && r.pattern == domain,
  );
  if (existingIdx == -1) {
    final error = SplitRuleValidator.validate(
      type: RuleType.domainSuffix,
      pattern: domain,
      existingRules: rules,
    );
    if (error != null) return RuleEdit.failed(error);
  } else if (!rules[existingIdx].enabled &&
      !SplitRuleBudget.userFits(
        rules,
        [rules[existingIdx].copyWith(enabled: true)],
      )) {
    return const RuleEdit.failed(SplitTunnelError.limitReached);
  }
  final updated =
      RoutingSnapshotBuilder.upsertSingleDomain(rules, domain, action);
  return _rulesEqual(rules, updated)
      ? const RuleEdit.unchanged()
      : RuleEdit.changed(updated);
}

/// Добавляет или обновляет одиночное IP/CIDR-правило (Слой 1).
RuleEdit _upsertUserIp(
  List<SplitRule> rules,
  String ipValue,
  RuleAction action,
) {
  final normalized = SplitRuleValidator.normalizePattern(
    RuleType.ipCidr,
    ipValue,
  );
  final existingIdx = rules.indexWhere(
    (r) =>
        !r.builtin &&
        r.type == RuleType.ipCidr &&
        SplitRule.splitPattern(r.pattern).length == 1 &&
        r.pattern.trim().toLowerCase() == normalized,
  );
  if (existingIdx != -1) {
    final existing = rules[existingIdx];
    if (existing.action == action && existing.enabled) {
      return const RuleEdit.unchanged();
    }
    if (!existing.enabled &&
        !SplitRuleBudget.userFits(
          rules,
          [existing.copyWith(action: action, enabled: true)],
        )) {
      return const RuleEdit.failed(SplitTunnelError.limitReached);
    }
    final updated = [
      for (final rule in rules)
        rule.id == existing.id
            ? rule.copyWith(action: action, enabled: true)
            : rule,
    ];
    return RuleEdit.changed(updated);
  }
  final groupIdx = rules.indexWhere(
    (r) =>
        !r.builtin &&
        r.type == RuleType.ipCidr &&
        SplitRule.splitPattern(r.pattern).any(
          (value) => value.trim().toLowerCase() == normalized,
        ),
  );
  if (groupIdx != -1) {
    final existing = rules[groupIdx];
    if (!SplitRuleBudget.userFits(
      rules,
      [
        SplitRule(
          id: '__candidate__',
          type: RuleType.ipCidr,
          pattern: normalized,
          action: action,
        ),
      ],
    )) {
      return const RuleEdit.failed(SplitTunnelError.limitReached);
    }
    final remaining = [
      for (final value in SplitRule.splitPattern(existing.pattern))
        if (value.trim().toLowerCase() != normalized) value,
    ];
    final updated = <SplitRule>[
      for (final rule in rules)
        rule.id == existing.id && remaining.isNotEmpty
            ? rule.copyWith(pattern: remaining.join(', '))
            : rule,
    ]..removeWhere((rule) => rule.id == existing.id && remaining.isEmpty);
    SplitRulePlacement.insertInPlace(
      updated,
      SplitRule(
        id: uniqueTimestampId(
          prefix: 'user:ip:',
          existingIds: rules.map((r) => r.id),
        ),
        type: RuleType.ipCidr,
        pattern: normalized,
        action: action,
      ),
    );
    return RuleEdit.changed(updated);
  }
  final error = SplitRuleValidator.validate(
    type: RuleType.ipCidr,
    pattern: normalized,
    existingRules: rules,
  );
  if (error != null) return RuleEdit.failed(error);
  return RuleEdit.changed(
    SplitRulePlacement.insert(
      rules,
      SplitRule(
        id: uniqueTimestampId(
          prefix: 'user:ip:',
          existingIds: rules.map((r) => r.id),
        ),
        type: RuleType.ipCidr,
        pattern: normalized,
        action: action,
      ),
    ),
  );
}

bool _rulesEqual(List<SplitRule> a, List<SplitRule> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
