part of 'split_tunnel_controller.dart';

/// Операции [SplitTunnelController] с пользовательскими правилами,
/// сайтами, приложениями и пресетами.
extension SplitTunnelRuleOps on SplitTunnelController {
  /// Проверяет, куда пойдёт сайт/URL при текущих настройках («1-тап диагностика»).
  RouteCheckResult? checkRoute(String rawInput) => RouteChecker.check(
        rawInput: rawInput,
        mode: _mode,
        userRules: _rules,
        activePacks: activePacks,
      );

  /// Умное добавление сайта/URL с очисткой и опциональной CDN-группой.
  Future<bool> addQuickSite(
    String rawInput,
    RuleAction action, {
    bool includeServiceCdn = true,
  }) =>
      _applyEdit(
        SplitRuleEdits.addQuickSite(
          _rules,
          rawInput,
          action,
          includeServiceCdn: includeServiceCdn,
        ),
      );

  /// Добавляет или обновляет всю CDN-группу популярного сервиса.
  Future<bool> applyServiceGroup(SmartService service, RuleAction action) =>
      _applyEdit(SplitRuleEdits.applyServiceGroup(_rules, service, action));

  /// Меняет действие всей CDN-группы сервиса или сбрасывает (`null`) к режиму.
  Future<bool> setServiceGroupAction(
    SmartService service,
    RuleAction? action,
  ) =>
      _applyEdit(SplitRuleEdits.setServiceGroupAction(_rules, service, action));

  /// Меняет действие отдельного правила сайта или удаляет (`null`).
  Future<bool> setSiteAction(SplitRule rule, RuleAction? action) =>
      _applyEdit(SplitRuleEdits.setSiteAction(_rules, rule, action));

  /// Назначает или сбрасывает (`null`) правило для пакета [packageName].
  Future<bool> setAppRule(String packageName, RuleAction? action) =>
      _applyEdit(SplitRuleEdits.setAppRule(_rules, packageName, action));

  /// Добавляет пользовательское правило.
  Future<void> addRule({
    required RuleType type,
    required String pattern,
    required RuleAction action,
  }) =>
      _applyEdit(
        SplitRuleEdits.add(
          _rules,
          type: type,
          pattern: pattern,
          action: action,
        ),
      );

  /// Обновляет существующее правило по идентификатору.
  Future<void> updateRule(
    String id, {
    required RuleType type,
    required String pattern,
    required RuleAction action,
  }) =>
      _applyEdit(
        SplitRuleEdits.update(
          _rules,
          id,
          type: type,
          pattern: pattern,
          action: action,
        ),
      );

  Future<void> removeRule(String id) =>
      _applyEdit(SplitRuleEdits.remove(_rules, id));

  Future<void> setRuleEnabled(String id, bool enabled) =>
      _applyEdit(SplitRuleEdits.setEnabled(_rules, id, enabled));

  Future<void> applyPreset(String presetId) =>
      _applyEdit(SplitRuleEdits.applyPreset(_rules, presetId));

  Future<void> removePreset(String presetId) =>
      _applyEdit(SplitRuleEdits.removePreset(_rules, presetId));

  bool isPresetApplied(String presetId) =>
      SplitRuleEdits.isPresetApplied(_rules, presetId);

  Future<void> applyProviderRules(List<SplitRule> rules) =>
      _applyEdit(SplitRuleEdits.applyProviderRules(_rules, rules));

  Future<void> clearAll() => _applyEdit(SplitRuleEdits.clear());
}
