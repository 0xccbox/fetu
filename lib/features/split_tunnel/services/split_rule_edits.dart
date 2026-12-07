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
    final error = SplitRuleValidator.validate(
      type: type,
      pattern: pattern,
      existingRules: rules,
      ignoreRuleId: id,
    );
    if (error != null) return RuleEdit.failed(error);

    return RuleEdit.changed([
      for (final rule in rules)
        if (rule.id == id)
          rule.copyWith(
            type: type,
            pattern: SplitRuleValidator.normalizePattern(type, pattern),
            action: action,
          )
        else
          rule,
    ]);
  }

  /// Удаляет правило [id].
  static RuleEdit remove(List<SplitRule> rules, String id) =>
      RuleEdit.changed(rules.where((rule) => rule.id != id).toList());

  /// Включает или выключает правило [id].
  static RuleEdit setEnabled(List<SplitRule> rules, String id, bool enabled) =>
      RuleEdit.changed([
        for (final rule in rules)
          rule.id == id ? rule.copyWith(enabled: enabled) : rule,
      ]);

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
    return updated == null
        ? const RuleEdit.failed(SplitTunnelError.limitReached)
        : RuleEdit.changed(updated);
  }

  static RuleEdit _upsertUserDomain(
    List<SplitRule> rules,
    String domain,
    RuleAction action,
  ) {
    final hasExisting = rules.any(
      (r) =>
          !r.builtin && r.type == RuleType.domainSuffix && r.pattern == domain,
    );
    if (!hasExisting) {
      final error = SplitRuleValidator.validate(
        type: RuleType.domainSuffix,
        pattern: domain,
        existingRules: rules,
      );
      if (error != null) return RuleEdit.failed(error);
    }
    return RuleEdit.changed(
      RoutingSnapshotBuilder.upsertSingleDomain(rules, domain, action),
    );
  }

  /// Назначает или удаляет личное правило для Android-пакета [packageName].
  ///
  /// Передача `action == null` удаляет правило для указанного пакета.
  static RuleEdit setAppRule(
    List<SplitRule> rules,
    String packageName,
    RuleAction? action,
  ) {
    final normalized = SplitRuleValidator.normalizePattern(
      RuleType.app,
      packageName,
    );
    if (action == null) {
      final filtered = rules
          .where(
            (r) =>
                r.builtin || r.type != RuleType.app || r.pattern != normalized,
          )
          .toList();
      return filtered.length == rules.length
          ? const RuleEdit.unchanged()
          : RuleEdit.changed(filtered);
    }

    final existingIdx = rules.indexWhere(
      (r) => !r.builtin && r.type == RuleType.app && r.pattern == normalized,
    );
    if (existingIdx >= 0) {
      final existing = rules[existingIdx];
      if (existing.action == action && existing.enabled) {
        return const RuleEdit.unchanged();
      }
      return RuleEdit.changed([
        for (var i = 0; i < rules.length; i++)
          i == existingIdx
              ? existing.copyWith(action: action, enabled: true)
              : rules[i],
      ]);
    }

    final error = SplitRuleValidator.validate(
      type: RuleType.app,
      pattern: normalized,
      existingRules: rules,
    );
    if (error != null) return RuleEdit.failed(error);

    return RuleEdit.changed([
      ...rules,
      SplitRule(
        id: 'user:app:$normalized',
        type: RuleType.app,
        pattern: normalized,
        action: action,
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
    return RuleEdit.changed(
      rules.where((rule) => !presetIds.contains(rule.id)).toList(),
    );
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
    final activeCount = rules.where((rule) => rule.enabled).length;
    if (activeCount + additions.length > SplitTunnelConstants.maxInlineRules) {
      return const RuleEdit.failed(SplitTunnelError.limitReached);
    }
    return RuleEdit.changed([...rules, ...additions]);
  }
}
