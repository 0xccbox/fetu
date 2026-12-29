/// Единый подсчёт бюджета inline-правил.
///
/// Лимит [SplitTunnelConstants.maxInlineRules] считается по числу JSON-записей,
/// которые правило даёт в конфиге ядра (process-правило с `pathRegex` — две), а
/// не по числу правил. Пользовательские правки не должны блокироваться
/// встроенными правилами пресетов и провайдера (аудит A16, B44).
library;

import '../../../core/constants/split_tunnel_constants.dart';
import '../models/split_rule.dart';
import 'rule_engine.dart';

/// Операции с бюджетом inline-правил.
abstract final class SplitRuleBudget {
  /// Максимальное число JSON-записей inline-правил.
  static const int limit = SplitTunnelConstants.maxInlineRules;

  /// Число JSON-записей активных правил.
  ///
  /// При [editableOnly] учитываются только пользовательские правила
  /// (`!builtin`), чтобы пресеты и провайдер не занимали личный бюджет.
  static int entries(
    Iterable<SplitRule> rules, {
    bool editableOnly = false,
  }) =>
      RuleEngine.entryCount(
        rules.where((rule) => !editableOnly || !rule.builtin),
      );

  /// Поместятся ли пользовательские правила после добавления [extra].
  static bool userFits(
    Iterable<SplitRule> rules, [
    Iterable<SplitRule> extra = const <SplitRule>[],
  ]) =>
      entries([...rules, ...extra], editableOnly: true) <= limit;

  /// Поместятся ли все правила (включая встроенные) после [extra].
  static bool allFits(
    Iterable<SplitRule> rules, [
    Iterable<SplitRule> extra = const <SplitRule>[],
  ]) =>
      entries([...rules, ...extra]) <= limit;

  /// Активные пользовательские правила не помещаются в лимит целиком.
  static bool userOverflow(Iterable<SplitRule> rules) =>
      entries(rules, editableOnly: true) > limit;
}
