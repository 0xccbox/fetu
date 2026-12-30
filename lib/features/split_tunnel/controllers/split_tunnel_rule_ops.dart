part of 'split_tunnel_controller.dart';

/// Операции [SplitTunnelController] с пользовательскими правилами,
/// сайтами, приложениями и пресетами.
extension SplitTunnelRuleOps on SplitTunnelController {
  /// Доступные для закрепления серверы (для меню «Через сервер…»).
  List<ExitServerOption> get exitServerOptions =>
      _exitServerOptionsProvider?.call() ?? const <ExitServerOption>[];

  /// Реально доступные сейчас id закреплённых выходов.
  Set<String> get availableExitIds =>
      _availableExitIdsProvider?.call() ?? const <String>{};

  /// Вариант сервера по id (или `null`, если узел пропал из подписок).
  ExitServerOption? exitServerOption(String? id) {
    final target = id?.trim() ?? '';
    if (target.isEmpty) return null;
    for (final option in exitServerOptions) {
      if (option.id == target) return option;
    }
    return null;
  }

  /// Полное правило приложения Android по имени пакета (для UI).
  SplitRule? independentAppRuleFor(String packageName) {
    final target = packageName.trim();
    for (final rule in _rules) {
      if (rule.builtin || !rule.enabled || rule.type != RuleType.app) continue;
      if (SplitRule.splitPattern(rule.pattern).contains(target)) return rule;
    }
    return null;
  }

  /// Правило программы компьютера по её процессам (для UI).
  SplitRule? ruleForDesktopApp(Iterable<String> processNames) =>
      desktopAppRuleFor(processNames);

  /// Проверяет, куда пойдёт сайт/URL при текущих настройках («1-тап диагностика»).
  RouteCheckResult? checkRoute(String rawInput) => RouteChecker.check(
        rawInput: rawInput,
        mode: _mode,
        userRules: _rules,
        activePacks: activePacks,
        bypassDomains: _bypassDomainsProvider?.call() ?? const <String>[],
        bypassLocalNetwork: _bypassLocalNetwork,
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
  ///
  /// [exitServerId] обязателен для [RuleAction.server] и игнорируется
  /// для остальных действий (привязка очищается).
  Future<bool> setAppRule(
    String packageName,
    RuleAction? action, {
    String? exitServerId,
  }) =>
      _applyEdit(
        SplitRuleEdits.setAppRule(
          _rules,
          packageName,
          action,
          exitServerId: exitServerId,
        ),
      );

  /// Назначает или сбрасывает (`null`) правило программы компьютера.
  ///
  /// [pathRegex] — маска папки программы: `null` сохраняет прежнюю,
  /// пустая строка убирает, непустая заменяет.
  /// [exitServerId] обязателен для [RuleAction.server].
  Future<bool> setDesktopAppRule({
    required List<String> processNames,
    required RuleAction? action,
    String? pathRegex,
    String? exitServerId,
  }) =>
      _applyEdit(
        SplitRuleEdits.setDesktopAppRule(
          _rules,
          processNames: processNames,
          action: action,
          pathRegex: pathRegex,
          exitServerId: exitServerId,
        ),
      );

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

  /// Сбрасывает все правила, геобазы и пакеты провайдера к состоянию первого
  /// запуска и сохраняет сброс через общую очередь (B45).
  Future<void> resetToDefaults({String? initialRegionCode}) async {
    _geoSyncEpoch++;
    _rules = <SplitRule>[];
    _mode = RoutingMode.smart;
    _regionCode = RegionalPackCatalog.detectRegion(initialRegionCode);
    _bypassLocalNetwork = true;
    _splitDnsEnabled = true;
    _hasUserConfig = false;
    _enabledPackIds = <String>{};
    _disabledPackIds = <String>{};
    _selectedProviderId = null;
    _customRuleSets = const <CustomRuleSet>[];
    _providerPacks = const <RoutingPack>[];
    _providerProfiles = const <ProviderRoutingProfile>[];
    _providerName = null;
    _activeProviderId = null;
    _connectedProviderId = null;
    _syncedRuleSets = const <String, LocalRuleSetRef>{};
    _packStatuses = const <String, PackSyncStatus>{};
    _catalogRuleSets = const <String, LocalRuleSetRef>{};
    _catalogStatuses = const <String, PackSyncStatus>{};
    _catalogSizesKb = const <String, int>{};
    _isSyncingGeoBases = false;
    _syncingGeoPackId = null;
    _refreshingProviderId = null;
    _refreshingCustomRuleSetId = null;
    _lastHydratedRegion = null;
    _errorMessage = null;
    _errorCode = null;
    _notifySafe();
    await _commit();
  }
}
