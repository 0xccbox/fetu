/// Чистые правки списка правил раздельного туннелирования.
///
/// Вынесены из `SplitTunnelController`: здесь только преобразование списка
/// и валидация, без хранилища, уведомлений и перезагрузки туннеля. Контроллер
/// применяет результат ([RuleEdit]) и отвечает за сохранение и Zero-Drop reload.
library;

import 'package:flutter/foundation.dart';

import '../../../core/utils/unique_id.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import '../models/split_tunnel_error.dart';
import 'desktop_process_rule_edit.dart';
import 'ip_matcher.dart';
import 'preset_rule_sets.dart';
import 'routing_snapshot_builder.dart';
import 'smart_service_catalog.dart';
import 'split_rule_budget.dart';
import 'split_rule_placement.dart';
import 'split_rule_validator.dart';

part 'split_rule_edits_upsert.dart';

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
    int? nowMicros,
  }) {
    final error = SplitRuleValidator.validate(
      type: type,
      pattern: pattern,
      existingRules: rules,
    );
    if (error != null) return RuleEdit.failed(error);

    return RuleEdit.changed(
      SplitRulePlacement.insert(
        rules,
        SplitRule(
          id: uniqueTimestampId(
            prefix: 'user:',
            existingIds: rules.map((r) => r.id),
            nowMicros: nowMicros,
          ),
          type: type,
          pattern: SplitRuleValidator.normalizePattern(type, pattern),
          action: action,
        ),
      ),
    );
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
    return RuleEdit.changed(SplitRulePlacement.replace(rules, id, updated));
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
    if (enabled && target.builtin && !SplitRuleBudget.userFits(rules)) {
      return const RuleEdit.failed(SplitTunnelError.limitReached);
    }
    if (enabled &&
        !target.builtin &&
        !SplitRuleBudget.userFits(rules, [target.copyWith(enabled: true)])) {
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
    if (cleanDomain != null) {
      final service = includeServiceCdn
          ? SmartServiceCatalog.findByDomain(cleanDomain)
          : null;
      if (service != null) return applyServiceGroup(rules, service, action);
      return _upsertUserDomain(rules, cleanDomain, action);
    }
    final ipValue = IpMatcher.normalizeRuleValue(rawInput);
    if (ipValue != null) return _upsertUserIp(rules, ipValue, action);
    return const RuleEdit.failed(SplitTunnelError.invalidDomain);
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
        !SplitRuleBudget.userFits(rules, [target.copyWith(enabled: true)])) {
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

  /// Назначает или удаляет личное правило для Android-пакета [packageName].
  ///
  /// Передача `action == null` удаляет правило (включая из мультипакетных правил).
  static RuleEdit setAppRule(
    List<SplitRule> rules,
    String packageName,
    RuleAction? action, {
    String? exitServerId,
  }) {
    final normalized = SplitRuleValidator.normalizePattern(
      RuleType.app,
      packageName,
    );
    final exitId = action == RuleAction.server ? exitServerId?.trim() : null;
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
      final sameExit = exactRule.exitServerId == exitId;
      if (exactRule.action == action &&
          exactRule.enabled &&
          sameExit &&
          !changed) {
        return const RuleEdit.unchanged();
      }
      if (!exactRule.enabled &&
          !SplitRuleBudget.userFits(
            cleaned,
            [
              exactRule.copyWith(
                enabled: true,
                action: action,
                exitServerId: exitId,
                clearExitServerId: exitId == null,
              ),
            ],
          )) {
        return const RuleEdit.failed(SplitTunnelError.limitReached);
      }
      return RuleEdit.changed([
        for (final rule in cleaned)
          if (identical(rule, exactRule))
            rule.copyWith(
              action: action,
              enabled: true,
              exitServerId: exitId,
              clearExitServerId: exitId == null,
            )
          else
            rule,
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
        exitServerId: exitId,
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
    String? exitServerId,
  }) {
    final result = DesktopProcessRuleEdit.apply(
      rules,
      processNames: processNames,
      action: action,
      pathRegex: pathRegex,
      exitServerId: exitServerId,
    );
    if (result.error != null) return RuleEdit.failed(result.error!);
    if (result.rules == null) return const RuleEdit.unchanged();
    return RuleEdit.changed(result.rules!);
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
    // Устаревшие geoip-правила (кроме private) ядро не применяет: не
    // добавляем их молча, а сразу объясняем причину (B42).
    if (candidates.any((rule) => rule.hasLegacyGeoIpCountries)) {
      return const RuleEdit.failed(SplitTunnelError.invalidGeoip);
    }
    final existingIds = rules.map((rule) => rule.id).toSet();
    final additions =
        candidates.where((rule) => !existingIds.contains(rule.id)).toList();
    if (additions.isEmpty && skipIfNothingNew) {
      return const RuleEdit.unchanged();
    }
    if (additions.isEmpty) return const RuleEdit.unchanged();
    // Встроенные/провайдерские правила занимают общий бюджет конфига,
    // поэтому их добавление проверяем по всем активным записям.
    if (!SplitRuleBudget.allFits(rules, additions)) {
      return const RuleEdit.failed(SplitTunnelError.limitReached);
    }
    final next = List<SplitRule>.from(rules);
    for (final addition in additions) {
      SplitRulePlacement.insertInPlace(next, addition);
    }
    return RuleEdit.changed(next);
  }
}
