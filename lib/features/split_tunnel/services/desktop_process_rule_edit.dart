/// Точечное редактирование и поиск правил процессов программ Windows/Linux.
///
/// Отличается от общей правки списка тем, что при сбросе или переназначении
/// процессов одной программы не переписывает и не удаляет правила чужих
/// программ, оказавшихся в той же строке через запятую.
library;

import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import '../models/split_tunnel_error.dart';
import 'process_name_list.dart';
import 'split_rule_validator.dart';

/// Операции над правилами типа [RuleType.process], заданными пользователем.
abstract final class DesktopProcessRuleEdit {
  /// Возвращает правило программы по её процессам.
  ///
  /// Сначала ищет правило основного исполняемого файла ([processNames.first]):
  /// иначе отдельное правило службы (`steamwebhelper.exe`), стоящее выше в
  /// списке, показывалось бы как действие всей программы (Steam). Если правила
  /// основного процесса нет, возвращает первое пересекающееся.
  static SplitRule? ruleFor(
    List<SplitRule> rules,
    Iterable<String> processNames,
  ) {
    final names = processNames.toList(growable: false);
    final wanted = {
      for (final name in names) name.trim().toLowerCase(),
    }..remove('');
    if (wanted.isEmpty) return null;
    final primary = names.first.trim().toLowerCase();

    SplitRule? fallback;
    for (final rule in rules) {
      if (rule.builtin || rule.type != RuleType.process) continue;
      final keys = {
        for (final name in SplitRule.splitProcessNames(rule.pattern))
          name.toLowerCase(),
      };
      if (primary.isNotEmpty && keys.contains(primary)) return rule;
      fallback ??= keys.any(wanted.contains) ? rule : null;
    }
    return fallback;
  }

  /// Назначает или удаляет (`action == null`) правило для [processNames].
  ///
  /// Чужие процессы из затронутых смешанных правил сохраняются в отдельном
  /// правиле с прежними [SplitRule.action], [SplitRule.pathRegex],
  /// [SplitRule.enabled] и позицией. `pathRegex == null` сохраняет прежнюю
  /// маску папки чистого правила программы, `''` очищает её.
  ///
  /// Возвращает `(rules, error)`: `rules == null && error == null` означает,
  /// что список менять не нужно.
  static ({List<SplitRule>? rules, SplitTunnelError? error}) apply(
    List<SplitRule> rules, {
    required List<String> processNames,
    required RuleAction? action,
    String? pathRegex,
    String? exitServerId,
  }) {
    final normalizedNames = ProcessNameList.merge(processNames);
    if (normalizedNames.isEmpty) {
      return (rules: null, error: SplitTunnelError.patternEmpty);
    }
    final wantedKeys = {
      for (final name in normalizedNames) name.toLowerCase(),
    };
    final wantedPath = pathRegex?.trim();

    final remainder = <SplitRule>[];
    final pureMatching = <SplitRule>[];
    var insertAt = -1;
    var touched = false;

    for (final rule in rules) {
      if (rule.builtin || rule.type != RuleType.process) {
        remainder.add(rule);
        continue;
      }
      final names = SplitRule.splitProcessNames(rule.pattern);
      final otherNames = [
        for (final name in names)
          if (!wantedKeys.contains(name.toLowerCase())) name,
      ];
      if (otherNames.length == names.length) {
        remainder.add(rule);
        continue;
      }
      if (!touched) {
        touched = true;
        insertAt = remainder.length;
      }
      if (otherNames.isEmpty) {
        pureMatching.add(rule);
      } else {
        remainder.add(
          rule.copyWith(
            pattern: SplitRuleValidator.normalizePattern(
              RuleType.process,
              otherNames.join(', '),
            ),
          ),
        );
      }
    }

    if (action == null) {
      return (rules: touched ? remainder : null, error: null);
    }

    final existing = pureMatching.isEmpty ? null : pureMatching.first;
    final effectivePath = pathRegex == null
        ? existing?.pathRegex
        : (wantedPath!.isEmpty ? null : wantedPath);
    final mergedNames = ProcessNameList.merge([
      if (existing != null)
        for (final rule in pureMatching)
          ...SplitRule.splitProcessNames(rule.pattern),
      ...normalizedNames,
    ]);
    final pattern = SplitRuleValidator.normalizePattern(
      RuleType.process,
      mergedNames.join(', '),
    );
    final error = SplitRuleValidator.validate(
      type: RuleType.process,
      pattern: pattern,
      existingRules: remainder,
      pathRegex: effectivePath,
      willBeEnabled: true,
    );
    if (error != null) return (rules: null, error: error);

    final takenIds = {for (final rule in remainder) rule.id};
    final baseId =
        existing?.id ?? 'user:process:${normalizedNames.first.toLowerCase()}';
    var targetId = baseId;
    var suffix = 2;
    while (takenIds.contains(targetId)) {
      targetId = '$baseId:${suffix++}';
    }

    final targetRule = SplitRule(
      id: targetId,
      type: RuleType.process,
      pattern: pattern,
      action: action,
      pathRegex: effectivePath,
      exitServerId: action == RuleAction.server
          ? (exitServerId?.trim().isNotEmpty == true
              ? exitServerId!.trim()
              : existing?.exitServerId)
          : null,
    );
    final next = <SplitRule>[...remainder]..insert(
        insertAt < 0 || insertAt > remainder.length
            ? remainder.length
            : insertAt,
        targetRule,
      );

    if (next.length == rules.length) {
      var same = true;
      for (var i = 0; i < next.length; i++) {
        if (next[i] != rules[i]) {
          same = false;
          break;
        }
      }
      if (same) return (rules: null, error: null);
    }
    return (rules: next, error: null);
  }
}
