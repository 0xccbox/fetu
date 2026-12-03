/// Контроллер правил и пакетов раздельного туннелирования.
///
/// Управляет режимом маршрутизации ([RoutingMode]), регионом, пакетами
/// провайдера и каталога, локальной сетью, Split-DNS, личными правилами
/// (высший приоритет) и Zero-Drop Live Reload туннеля (AGENTS.md, правило 8).
library;

import 'package:flutter/foundation.dart';

import '../../../core/constants/split_tunnel_constants.dart';
import '../../../core/storage/key_value_storage.dart';
import '../../connection/models/local_rule_set_ref.dart';
import '../models/route_check_result.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/routing_snapshot.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import '../models/split_tunnel_error.dart';
import '../services/preset_rule_sets.dart';
import '../services/regional_pack_catalog.dart';
import '../services/route_checker.dart';
import '../services/routing_snapshot_builder.dart';
import '../services/smart_service_catalog.dart';
import '../services/split_rule_validator.dart';
import '../services/split_tunnel_storage.dart';

/// Колбэк, вызываемый после каждого изменения правил или режима.
typedef OnSplitRulesChanged = Future<void> Function();

/// Контроллер Split Tunneling для UI (ChangeNotifier).
class SplitTunnelController extends ChangeNotifier {
  /// Создаёт контроллер.
  SplitTunnelController({
    KeyValueStorage? storage,
    OnSplitRulesChanged? onRulesChanged,
    String? initialRegionCode,
  })  : _store = storage == null ? null : SplitTunnelStorage(storage),
        _onRulesChanged = onRulesChanged,
        _regionCode = RegionalPackCatalog.detectRegion(initialRegionCode);

  final SplitTunnelStorage? _store;
  final OnSplitRulesChanged? _onRulesChanged;

  List<SplitRule> _rules = <SplitRule>[];
  RoutingMode _mode = RoutingMode.smart;
  String _regionCode;
  bool _bypassLocalNetwork = true;
  bool _splitDnsEnabled = true;
  bool _hasUserConfig = false;
  Set<String> _enabledPackIds = <String>{};
  Set<String> _disabledPackIds = <String>{};

  List<RoutingPack> _providerPacks = const <RoutingPack>[];
  Map<String, LocalRuleSetRef> _syncedRuleSets =
      const <String, LocalRuleSetRef>{};
  Map<String, PackSyncStatus> _packStatuses = const <String, PackSyncStatus>{};

  String? _errorMessage;
  SplitTunnelError? _errorCode;

  /// Все инлайн-правила в порядке применения (иммутабельный список).
  List<SplitRule> get rules => List.unmodifiable(_rules);

  /// Только активные инлайн-правила.
  List<SplitRule> get activeRules =>
      List.unmodifiable(_rules.where((rule) => rule.enabled));

  /// Личные правила пользователя (Слой 1, не затираются подпиской).
  List<SplitRule> get userRules =>
      List.unmodifiable(_rules.where((rule) => !rule.builtin));

  /// Есть ли хотя бы одно правило.
  bool get hasRules => _rules.isNotEmpty;

  /// Текущий режим маршрутизации.
  RoutingMode get mode => _mode;

  /// Выбранный код региона (`RU`, `TR`, `IR`, `CN`, `KZ`, `BY`, `AE`, `GLOBAL`).
  String get regionCode => _regionCode;

  /// Включён ли автоматический обход локальной сети (LAN).
  bool get bypassLocalNetwork => _bypassLocalNetwork;

  /// Включён ли умный Split-DNS.
  bool get splitDnsEnabled => _splitDnsEnabled;

  /// Пакеты, полученные из текущей подписки провайдера.
  List<RoutingPack> get providerPacks => _providerPacks;

  /// Все доступные пакеты (провайдера + выбранного региона + глобальные).
  List<RoutingPack> get availablePacks => List.unmodifiable([
        ..._providerPacks,
        ...RegionalPackCatalog.packsForRegion(_regionCode),
      ]);

  /// Активные пакеты с учётом выбранного [mode] и пользовательских тумблеров.
  List<RoutingPack> get activePacks => List.unmodifiable([
        for (final pack in availablePacks)
          if (isPackEnabled(pack) &&
              RoutingSnapshotBuilder.isActionEffectiveInMode(
                pack.action,
                _mode,
              ))
            pack,
      ]);

  /// Debug-сообщение об ошибке последней операции.
  String? get errorMessage => _errorMessage;

  /// Код ошибки последней операции (для локализации в UI).
  SplitTunnelError? get errorCode => _errorCode;

  /// Включён ли конкретный пакет с учётом явного выбора пользователя и дефолта.
  bool isPackEnabled(RoutingPack pack) {
    if (_disabledPackIds.contains(pack.id)) return false;
    if (_enabledPackIds.contains(pack.id)) return true;
    return pack.enabledByDefault;
  }

  /// Статус синхронизации `.srs` для пакета (для Advanced-режима).
  PackSyncStatus syncStatusFor(RoutingPack pack) => !pack.hasRemoteRuleSet
      ? PackSyncStatus.inlineOnly
      : (_packStatuses[pack.id] ?? PackSyncStatus.pending);

  /// Загружает правила и конфигурацию маршрутизации из хранилища.
  Future<void> initialize() async {
    final store = _store;
    if (store == null) return;

    try {
      final loaded = await store.loadRules();
      if (loaded != null) _rules = loaded;
    } catch (e) {
      _setError(SplitTunnelError.loadFailed, 'Не удалось загрузить: $e');
    }

    final cfg = await store.loadConfig();
    if (cfg != null) {
      _mode = cfg.mode;
      _regionCode = cfg.regionCode;
      _bypassLocalNetwork = cfg.bypassLocalNetwork;
      _splitDnsEnabled = cfg.splitDnsEnabled;
      _hasUserConfig = cfg.hasUserConfig;
      _enabledPackIds = cfg.enabledPackIds;
      _disabledPackIds = cfg.disabledPackIds;
    }
    notifyListeners();
  }

  /// Переключает режим маршрутизации (`global`/`smart`/`selective`).
  Future<void> setRoutingMode(RoutingMode next) async {
    if (_mode == next && _hasUserConfig) return;
    _mode = next;
    _hasUserConfig = true;
    await _commit();
  }

  /// Выбирает регион локального пакета.
  Future<void> setRegionCode(String code) async {
    final normalized = RegionalPackCatalog.detectRegion(code);
    if (_regionCode == normalized && _hasUserConfig) return;
    _regionCode = normalized;
    _hasUserConfig = true;
    await _commit();
  }

  /// Переключает обход локальной сети (роутер, принтеры, умный дом).
  Future<void> setBypassLocalNetwork(bool enabled) async {
    if (_bypassLocalNetwork == enabled) return;
    _bypassLocalNetwork = enabled;
    _hasUserConfig = true;
    await _commit();
  }

  /// Переключает умный Split-DNS.
  Future<void> setSplitDnsEnabled(bool enabled) async {
    if (_splitDnsEnabled == enabled) return;
    _splitDnsEnabled = enabled;
    _hasUserConfig = true;
    await _commit();
  }

  /// Включает или выключает пакет маршрутизации.
  Future<void> setPackEnabled(String packId, bool enabled) async {
    _hasUserConfig = true;
    if (enabled) {
      _disabledPackIds = {..._disabledPackIds}..remove(packId);
      _enabledPackIds = {..._enabledPackIds, packId};
    } else {
      _enabledPackIds = {..._enabledPackIds}..remove(packId);
      _disabledPackIds = {..._disabledPackIds, packId};
    }
    await _commit();
  }

  /// Синхронизирует пакеты провайдера и статусы `.srs` из активной подписки.
  void syncProviderState({
    required List<RoutingPack> providerPacks,
    Map<String, LocalRuleSetRef> ruleSetRefs =
        const <String, LocalRuleSetRef>{},
    Map<String, PackSyncStatus> statuses = const <String, PackSyncStatus>{},
    RoutingMode? suggestedMode,
    String? suggestedRegion,
    bool? suggestedBypassLocal,
    bool? suggestedSplitDns,
  }) {
    _providerPacks = List.unmodifiable(providerPacks);
    _syncedRuleSets = Map.unmodifiable(ruleSetRefs);
    _packStatuses = Map.unmodifiable(statuses);

    if (!_hasUserConfig) {
      if (suggestedMode != null) _mode = suggestedMode;
      if (suggestedRegion != null) {
        _regionCode = RegionalPackCatalog.detectRegion(suggestedRegion);
      }
      if (suggestedBypassLocal != null) {
        _bypassLocalNetwork = suggestedBypassLocal;
      }
      if (suggestedSplitDns != null) {
        _splitDnsEnabled = suggestedSplitDns;
      }
    }
    notifyListeners();
  }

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
  }) async {
    final cleanDomain = SmartServiceCatalog.extractCleanDomain(rawInput);
    if (cleanDomain == null) {
      _setError(SplitTunnelError.invalidDomain);
      return false;
    }

    final service = includeServiceCdn
        ? SmartServiceCatalog.findByDomain(cleanDomain)
        : null;
    if (service != null) return applyServiceGroup(service, action);
    return _upsertUserDomainRule(cleanDomain, action);
  }

  /// Добавляет или обновляет всю CDN-группу популярного сервиса.
  Future<bool> applyServiceGroup(
    SmartService service,
    RuleAction action,
  ) async {
    final updated = RoutingSnapshotBuilder.upsertServiceGroup(
      _rules,
      service,
      action,
    );
    if (updated == null) {
      _setError(SplitTunnelError.limitReached);
      return false;
    }
    _rules = updated;
    await _commit();
    return true;
  }

  Future<bool> _upsertUserDomainRule(String domain, RuleAction action) async {
    final hasExisting = _rules.any(
      (r) =>
          !r.builtin && r.type == RuleType.domainSuffix && r.pattern == domain,
    );
    if (!hasExisting) {
      final error = SplitRuleValidator.validate(
        type: RuleType.domainSuffix,
        pattern: domain,
        existingRules: _rules,
      );
      if (error != null) {
        _setError(error);
        return false;
      }
    }
    _rules = RoutingSnapshotBuilder.upsertSingleDomain(_rules, domain, action);
    await _commit();
    return true;
  }

  /// Собирает 3-слойный [RoutingSnapshot] для `SingBoxConfigGenerator`.
  RoutingSnapshot buildRoutingSnapshot({
    List<LocalRuleSetRef> fallbackRuleSets = const <LocalRuleSetRef>[],
    List<String> bypassDomains = const <String>[],
  }) =>
      RoutingSnapshotBuilder.build(
        mode: _mode,
        bypassLocalNetwork: _bypassLocalNetwork,
        splitDnsEnabled: _splitDnsEnabled,
        rules: _rules,
        activePacks: activePacks,
        syncedRuleSets: _syncedRuleSets,
        disabledPackIds: _disabledPackIds,
        fallbackRuleSets: fallbackRuleSets,
        bypassDomains: bypassDomains,
      );

  /// Добавляет пользовательское правило.
  Future<void> addRule({
    required RuleType type,
    required String pattern,
    required RuleAction action,
  }) async {
    final error = SplitRuleValidator.validate(
      type: type,
      pattern: pattern,
      existingRules: _rules,
    );
    if (error != null) return _setError(error);

    _rules = [
      ..._rules,
      SplitRule(
        id: 'user:${DateTime.now().microsecondsSinceEpoch}',
        type: type,
        pattern: SplitRuleValidator.normalizePattern(type, pattern),
        action: action,
      ),
    ];
    await _commit();
  }

  /// Обновляет существующее правило по идентификатору.
  Future<void> updateRule(
    String id, {
    required RuleType type,
    required String pattern,
    required RuleAction action,
  }) async {
    if (!_rules.any((rule) => rule.id == id)) {
      return _setError(SplitTunnelError.ruleNotFound);
    }

    final error = SplitRuleValidator.validate(
      type: type,
      pattern: pattern,
      existingRules: _rules,
      ignoreRuleId: id,
    );
    if (error != null) return _setError(error);

    _rules = [
      for (final rule in _rules)
        if (rule.id == id)
          rule.copyWith(
            type: type,
            pattern: SplitRuleValidator.normalizePattern(type, pattern),
            action: action,
          )
        else
          rule,
    ];
    await _commit();
  }

  /// Удаляет правило по идентификатору.
  Future<void> removeRule(String id) async {
    _rules = _rules.where((rule) => rule.id != id).toList();
    await _commit();
  }

  /// Включает или выключает правило.
  Future<void> setRuleEnabled(String id, bool enabled) async {
    _rules = [
      for (final rule in _rules)
        rule.id == id ? rule.copyWith(enabled: enabled) : rule,
    ];
    await _commit();
  }

  /// Применяет пресет (идемпотентно).
  Future<void> applyPreset(String presetId) async {
    final preset = PresetRuleSets.byId(presetId);
    if (preset == null) return _setError(SplitTunnelError.presetUnknown);

    final existingIds = _rules.map((rule) => rule.id).toSet();
    final additions =
        preset.rules.where((rule) => !existingIds.contains(rule.id)).toList();

    final activeCount = _rules.where((rule) => rule.enabled).length;
    if (activeCount + additions.length > SplitTunnelConstants.maxInlineRules) {
      return _setError(SplitTunnelError.limitReached);
    }

    _rules = [..._rules, ...additions];
    await _commit();
  }

  /// Удаляет все правила пресета.
  Future<void> removePreset(String presetId) async {
    final preset = PresetRuleSets.byId(presetId);
    if (preset == null) return;
    final presetIds = preset.rules.map((rule) => rule.id).toSet();
    _rules = _rules.where((rule) => !presetIds.contains(rule.id)).toList();
    await _commit();
  }

  /// Полностью ли применён пресет.
  bool isPresetApplied(String presetId) {
    final preset = PresetRuleSets.byId(presetId);
    if (preset == null) return false;
    return preset.rules.every(
      (presetRule) =>
          _rules.any((rule) => rule.id == presetRule.id && rule.enabled),
    );
  }

  /// Применяет инлайн-правила провайдера из подписки (идемпотентно).
  Future<void> applyProviderRules(List<SplitRule> rules) async {
    if (rules.isEmpty) return _setError(SplitTunnelError.noProviderRules);

    final existingIds = _rules.map((rule) => rule.id).toSet();
    final additions =
        rules.where((rule) => !existingIds.contains(rule.id)).toList();
    if (additions.isEmpty) {
      _errorMessage = null;
      _errorCode = null;
      notifyListeners();
      return;
    }

    final activeCount = _rules.where((rule) => rule.enabled).length;
    if (activeCount + additions.length > SplitTunnelConstants.maxInlineRules) {
      return _setError(SplitTunnelError.limitReached);
    }

    _rules = [..._rules, ...additions];
    await _commit();
  }

  /// Удаляет все правила.
  Future<void> clearAll() async {
    _rules = <SplitRule>[];
    await _commit();
  }

  Future<void> _commit() async {
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();

    final store = _store;
    if (store != null) {
      try {
        await store.save(
          rules: _rules,
          config: StoredRoutingConfig(
            mode: _mode,
            regionCode: _regionCode,
            bypassLocalNetwork: _bypassLocalNetwork,
            splitDnsEnabled: _splitDnsEnabled,
            hasUserConfig: _hasUserConfig,
            enabledPackIds: _enabledPackIds,
            disabledPackIds: _disabledPackIds,
          ),
        );
      } catch (e) {
        _setError(SplitTunnelError.saveFailed, 'Не удалось сохранить: $e');
      }
    }

    final callback = _onRulesChanged;
    if (callback == null) return;
    try {
      await callback();
    } catch (e) {
      _setError(
        SplitTunnelError.reloadFailed,
        'Правила сохранены, но reload не удался: $e',
      );
    }
  }

  void _setError(SplitTunnelError code, [String? debugMessage]) {
    _errorCode = code;
    _errorMessage =
        debugMessage ?? SplitRuleValidator.defaultDebugMessage(code);
    notifyListeners();
  }
}
