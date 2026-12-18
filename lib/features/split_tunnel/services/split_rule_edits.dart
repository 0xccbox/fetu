/// Чистые правки списка правил раздельного туннелирования.
///
/// Вынесены из `SplitTunnelController`: здесь только преобразование списка
/// и валидация, без хранилища, уведомлений и перезагрузки туннеля. Контроллер
/// применяет результат ([RuleEdit]) и отвечает за сохранение и Zero-Drop reload.
library;

import 'package:flutter/foundation.dart';

import '../../../core/constants/split_tunnel_constants.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import '../models/split_tunnel_error.dart';
import 'preset_rule_sets.dart';
import 'process_name_list.dart';
import 'routing_snapshot_builder.dart';
import 'smart_service_catalog.dart';
import 'split_rule_validator.dart';

/// Результат одной правки списка правил.
@immutable
class RuleEdit {
  /// Список изменён: нужно сохранить и перезагрузить туннель.
  const RuleEdit.changed(List<SplitRule> this.rules)
      : error = null,
        isUnchanged = false;

  /// Правка отклонена по причине [error].
  const RuleEdit.failed(SplitTunnelError this.error)
      : rules = null,
        isUnchanged = false;

  /// Список менять не нужно (идемпотентная правка).
  const RuleEdit.unchanged()
      : rules = null,
        error = null,
        isUnchanged = true;

  /// Новый список правил (только для [RuleEdit.changed]).
  final List<SplitRule>? rules;

  /// Причина отказа (только для [RuleEdit.failed]).
  final SplitTunnelError? error;

  /// Правка ничего не меняет и не является ошибкой.
  final bool isUnchanged;
}

/// Набор правок пользовательских и встроенных правил.
abstract final class SplitRuleEdits {
  /// Добавляет пользовательское правило.
  static RuleEdit add(
    List<SplitRule> rules, {
    required RuleType type,
    required String pattern,
    required RuleAction action,
  }) {
    final error = SplitRuleValidator.validate(
      type: type,
      pattern: pattern,
      existingRules: rules,
    );
    if (error != null) return RuleEdit.failed(error);

    return RuleEdit.changed([
      ...rules,
      SplitRule(
        id: 'user:${DateTime.now().microsecondsSinceEpoch}',
        type: type,
        pattern: SplitRuleValidator.normalizePattern(type, pattern),
        action: action,
      ),
    ]);
  }

  /// Обновляет правило [id].
  static RuleEdit update(
    List<SplitRule> rules,
    String id, {
    required RuleType type,
    required String pattern,
    required RuleAction action,
  }) {
    if (!rules.any((rule) => rule.id == id)) {
      return const RuleEdit.failed(SplitTunnelError.ruleNotFound);
    }
    final existing = rules.firstWhere((rule) => rule.id == id);
    final error = SplitRuleValidator.validate(
      type: type,
      pattern: pattern,
      existingRules: rules,
      ignoreRuleId: id,
      willBeEnabled: existing.enabled,
    );
    if (error != null) return RuleEdit.failed(error);
    final updated = existing.copyWith(
      type: type,
      pattern: SplitRuleValidator.normalizePattern(type, pattern),
      action: action,
      clearPathRegex: type != RuleType.process,
    );
    if (updated == existing) return const RuleEdit.unchanged();
    return RuleEdit.changed([
      for (final rule in rules)
        if (rule.id == id) updated else rule,
    ]);
  }

  /// Удаляет правило [id].
  static RuleEdit remove(List<SplitRule> rules, String id) {
    if (!rules.any((rule) => rule.id == id)) {
      return const RuleEdit.unchanged();
    }
    return RuleEdit.changed(
      rules.where((rule) => rule.id != id).toList(growable: false),
    );
  }

  /// Включает или выключает правило [id].
  static RuleEdit setEnabled(List<SplitRule> rules, String id, bool enabled) {
    SplitRule? target;
    for (final rule in rules) {
      if (rule.id == id) {
        target = rule;
        break;
      }
    }
    if (target == null || target.enabled == enabled) {
      return const RuleEdit.unchanged();
    }
    if (enabled &&
        rules.where((rule) => rule.enabled).length >=
            SplitTunnelConstants.maxInlineRules) {
      return const RuleEdit.failed(SplitTunnelError.limitReached);
    }
    return RuleEdit.changed([
      for (final rule in rules)
        rule.id == id ? rule.copyWith(enabled: enabled) : rule,
    ]);
  }

  /// Удаляет все правила.
  static RuleEdit clear() => const RuleEdit.changed(<SplitRule>[]);

  /// Умное добавление сайта/URL с очисткой и опциональной CDN-группой.
  static RuleEdit addQuickSite(
    List<SplitRule> rules,
    String rawInput,
    RuleAction action, {
    bool includeServiceCdn = true,
  }) {
    final cleanDomain = SmartServiceCatalog.extractCleanDomain(rawInput);
    if (cleanDomain == null) {
      return const RuleEdit.failed(SplitTunnelError.invalidDomain);
    }
    final service = includeServiceCdn
        ? SmartServiceCatalog.findByDomain(cleanDomain)
        : null;
    if (service != null) return applyServiceGroup(rules, service, action);
    return _upsertUserDomain(rules, cleanDomain, action);
  }

  /// Добавляет или обновляет всю CDN-группу популярного сервиса.
  static RuleEdit applyServiceGroup(
    List<SplitRule> rules,
    SmartService service,
    RuleAction action,
  ) {
    final updated =
        RoutingSnapshotBuilder.upsertServiceGroup(rules, service, action);
    if (updated == null) {
      return const RuleEdit.failed(SplitTunnelError.limitReached);
    }
    return _rulesEqual(rules, updated)
        ? const RuleEdit.unchanged()
        : RuleEdit.changed(updated);
  }

  /// Назначает [action] всей CDN-группе сервиса или сбрасывает её (`null`).
  static RuleEdit setServiceGroupAction(
    List<SplitRule> rules,
    SmartService service,
    RuleAction? action,
  ) {
    if (action != null) return applyServiceGroup(rules, service, action);
    final prefix = 'user:svc:${service.id}:';
    final next =
        rules.where((r) => !r.id.startsWith(prefix)).toList(growable: false);
    return next.length == rules.length
        ? const RuleEdit.unchanged()
        : RuleEdit.changed(next);
  }

  /// Назначает [action] конкретному доменному правилу или удаляет его (`null`).
  static RuleEdit setSiteAction(
    List<SplitRule> rules,
    SplitRule target,
    RuleAction? action,
  ) {
    if (action == null) return remove(rules, target.id);
    if (!target.enabled &&
        rules.where((r) => r.enabled).length >=
            SplitTunnelConstants.maxInlineRules) {
      return const RuleEdit.failed(SplitTunnelError.limitReached);
    }
    final updated = [
      for (final rule in rules)
        rule.id == target.id
            ? rule.copyWith(action: action, enabled: true)
            : rule,
    ];
    return _rulesEqual(rules, updated)
        ? const RuleEdit.unchanged()
        : RuleEdit.changed(updated);
  }

  static RuleEdit _upsertUserDomain(
    List<SplitRule> rules,
    String domain,
    RuleAction action,
  ) {
    final existingIdx = rules.indexWhere(
      (r) =>
          !r.builtin && r.type == RuleType.domainSuffix && r.pattern == domain,
    );
    if (existingIdx == -1) {
      final error = SplitRuleValidator.validate(
        type: RuleType.domainSuffix,
        pattern: domain,
        existingRules: rules,
      );
      if (error != null) return RuleEdit.failed(error);
    } else if (!rules[existingIdx].enabled &&
        rules.where((r) => r.enabled).length >=
            SplitTunnelConstants.maxInlineRules) {
      return const RuleEdit.failed(SplitTunnelError.limitReached);
    }
    final updated =
        RoutingSnapshotBuilder.upsertSingleDomain(rules, domain, action);
    return _rulesEqual(rules, updated)
        ? const RuleEdit.unchanged()
        : RuleEdit.changed(updated);
  }

  static bool _rulesEqual(List<SplitRule> a, List<SplitRule> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Назначает или удаляет личное правило для Android-пакета [packageName].
  ///
  /// Передача `action == null` удаляет правило (включая из мультипакетных правил).
  static RuleEdit setAppRule(
    List<SplitRule> rules,
    String packageName,
    RuleAction? action,
  ) {
    final normalized = SplitRuleValidator.normalizePattern(
      RuleType.app,
      packageName,
    );
    var changed = false;
    final cleaned = <SplitRule>[];
    SplitRule? exactRule;

    for (final rule in rules) {
      if (rule.builtin || rule.type != RuleType.app) {
        cleaned.add(rule);
        continue;
      }
      final pkgs = SplitRule.splitPattern(rule.pattern);
      if (!pkgs.contains(normalized)) {
        cleaned.add(rule);
        continue;
      }
      if (pkgs.length == 1 && exactRule == null && action != null) {
        exactRule = rule;
        cleaned.add(rule);
        continue;
      }
      changed = true;
      final remaining = pkgs.where((p) => p != normalized).toList();
      if (remaining.isNotEmpty) {
        cleaned.add(rule.copyWith(pattern: remaining.join(', ')));
      }
    }

    if (action == null) {
      return changed ? RuleEdit.changed(cleaned) : const RuleEdit.unchanged();
    }

    if (exactRule != null) {
      if (exactRule.action == action && exactRule.enabled && !changed) {
        return const RuleEdit.unchanged();
      }
      if (!exactRule.enabled &&
          cleaned.where((rule) => rule.enabled).length >=
              SplitTunnelConstants.maxInlineRules) {
        return const RuleEdit.failed(SplitTunnelError.limitReached);
      }
      return RuleEdit.changed([
        for (final rule in cleaned)
          identical(rule, exactRule)
              ? rule.copyWith(action: action, enabled: true)
              : rule,
      ]);
    }

    final error = SplitRuleValidator.validate(
      type: RuleType.app,
      pattern: normalized,
      existingRules: cleaned,
    );
    if (error != null) return RuleEdit.failed(error);

    return RuleEdit.changed([
      ...cleaned,
      SplitRule(
        id: 'user:app:$normalized',
        type: RuleType.app,
        pattern: normalized,
        action: action,
      ),
    ]);
  }

  /// Назначает или удаляет правило программы на компьютере (Windows/Linux).
  ///
  /// [processNames] — основное имя процесса и связанные службы. [pathRegex] —
  /// маска папки программы: `null` сохраняет прежнюю маску, пустая строка
  /// убирает её, непустая — заменяет. Передача `action == null` удаляет
  /// правило вместе с маской.
  static RuleEdit setDesktopAppRule(
    List<SplitRule> rules, {
    required List<String> processNames,
    required RuleAction? action,
    String? pathRegex,
  }) {
    final normalizedNames = ProcessNameList.merge(processNames);
    if (normalizedNames.isEmpty) {
      return const RuleEdit.failed(SplitTunnelError.patternEmpty);
    }
    final wantedKeys = {for (final name in normalizedNames) name.toLowerCase()};
    final wantedPath = pathRegex?.trim();
    final matching = <SplitRule>[];
    final cleaned = <SplitRule>[];

    for (final rule in rules) {
      if (rule.builtin || rule.type != RuleType.process) {
        cleaned.add(rule);
        continue;
      }
      final keys = {
        for (final name in SplitRule.splitProcessNames(rule.pattern))
          name.toLowerCase(),
      };
      if (keys.any(wantedKeys.contains)) {
        matching.add(rule);
      } else {
        cleaned.add(rule);
      }
    }

    if (action == null) {
      return matching.isEmpty
          ? const RuleEdit.unchanged()
          : RuleEdit.changed(cleaned);
    }

    final existing = matching.isEmpty ? null : matching.first;
    final mergedNames = ProcessNameList.merge([
      if (existing != null) ...SplitRule.splitProcessNames(existing.pattern),
      for (final rule in matching.skip(existing == null ? 0 : 1))
        ...SplitRule.splitProcessNames(rule.pattern),
      ...normalizedNames,
    ]);
    final pattern = SplitRuleValidator.normalizePattern(
      RuleType.process,
      mergedNames.join(', '),
    );
    final effectivePath = pathRegex == null
        ? existing?.pathRegex
        : (wantedPath!.isEmpty ? null : wantedPath);
    final error = SplitRuleValidator.validate(
      type: RuleType.process,
      pattern: pattern,
      existingRules: cleaned,
      ignoreRuleId: existing?.id,
      pathRegex: effectivePath,
      willBeEnabled: true,
    );
    if (error != null) return RuleEdit.failed(error);

    if (existing != null) {
      final updatedRule = existing.copyWith(
        pattern: pattern,
        action: action,
        enabled: true,
        pathRegex: effectivePath,
        clearPathRegex: effectivePath == null,
      );
      final matchingIds = {for (final rule in matching) rule.id};
      final updated = [
        for (final rule in rules)
          if (rule.id == existing.id)
            updatedRule
          else if (!matchingIds.contains(rule.id))
            rule,
      ];
      return matching.length == 1 && updatedRule == existing
          ? const RuleEdit.unchanged()
          : RuleEdit.changed(updated);
    }

    return RuleEdit.changed([
      ...cleaned,
      SplitRule(
        id: 'user:process:${normalizedNames.first.toLowerCase()}',
        type: RuleType.process,
        pattern: pattern,
        action: action,
        pathRegex: effectivePath,
      ),
    ]);
  }

  /// Применяет пресет [presetId] (идемпотентно).
  static RuleEdit applyPreset(List<SplitRule> rules, String presetId) {
    final preset = PresetRuleSets.byId(presetId);
    if (preset == null) {
      return const RuleEdit.failed(SplitTunnelError.presetUnknown);
    }
    return _append(rules, preset.rules, skipIfNothingNew: false);
  }

  /// Удаляет все правила пресета [presetId].
  static RuleEdit removePreset(List<SplitRule> rules, String presetId) {
    final preset = PresetRuleSets.byId(presetId);
    if (preset == null) return const RuleEdit.unchanged();
    final presetIds = preset.rules.map((rule) => rule.id).toSet();
    final next = rules.where((rule) => !presetIds.contains(rule.id)).toList();
    return next.length == rules.length
        ? const RuleEdit.unchanged()
        : RuleEdit.changed(next);
  }

  /// Полностью ли применён пресет [presetId].
  static bool isPresetApplied(List<SplitRule> rules, String presetId) {
    final preset = PresetRuleSets.byId(presetId);
    if (preset == null) return false;
    return preset.rules.every(
      (presetRule) =>
          rules.any((rule) => rule.id == presetRule.id && rule.enabled),
    );
  }

  /// Применяет инлайн-правила провайдера из подписки (идемпотентно).
  static RuleEdit applyProviderRules(
    List<SplitRule> rules,
    List<SplitRule> providerRules,
  ) {
    if (providerRules.isEmpty) {
      return const RuleEdit.failed(SplitTunnelError.noProviderRules);
    }
    return _append(rules, providerRules, skipIfNothingNew: true);
  }

  /// Добавляет в конец только правила, которых ещё нет, с учётом лимита.
  ///
  /// [skipIfNothingNew] — вернуть [RuleEdit.unchanged], если все уже есть
  /// (правила провайдера); пресеты в этом случае всё равно перезагружают
  /// туннель.
  static RuleEdit _append(
    List<SplitRule> rules,
    List<SplitRule> candidates, {
    required bool skipIfNothingNew,
  }) {
    final existingIds = rules.map((rule) => rule.id).toSet();
    final additions =
        candidates.where((rule) => !existingIds.contains(rule.id)).toList();
    if (additions.isEmpty && skipIfNothingNew) {
      return const RuleEdit.unchanged();
    }
    if (additions.isEmpty) return const RuleEdit.unchanged();
    final activeCount = rules.where((rule) => rule.enabled).length;
    final activeAdditions = additions.where((rule) => rule.enabled).length;
    if (activeCount + activeAdditions > SplitTunnelConstants.maxInlineRules) {
      return const RuleEdit.failed(SplitTunnelError.limitReached);
    }
    return RuleEdit.changed([...rules, ...additions]);
  }
}
