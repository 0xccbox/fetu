/// Контроллер правил и пакетов раздельного туннелирования.
///
/// Управляет режимом маршрутизации ([RoutingMode]), регионом, пакетами
/// провайдера и каталога, локальной сетью, Split-DNS, личными правилами
/// (высший приоритет) и Zero-Drop Live Reload туннеля (AGENTS.md, правило 8).
library;

import 'package:flutter/foundation.dart';

import '../../../core/storage/key_value_storage.dart';
import '../../connection/models/config_generation_exception.dart';
import '../../connection/models/local_rule_set_ref.dart';
import '../../settings/models/dns_settings.dart';
import '../models/route_check_result.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/routing_snapshot.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import '../models/split_tunnel_error.dart';
import '../services/regional_pack_catalog.dart';
import '../services/route_checker.dart';
import '../services/routing_snapshot_builder.dart';
import '../services/smart_service_catalog.dart';
import '../services/split_rule_edits.dart';
import '../services/split_rule_validator.dart';
import '../services/split_tunnel_storage.dart';

/// Колбэк, вызываемый после каждого изменения правил или режима.
typedef OnSplitRulesChanged = Future<void> Function();

/// Верно, когда пользователь закрепил ядро вручную: тогда правила, которых
/// это ядро не умеет, не заработают и после переподключения.
typedef CorePinnedByUser = bool Function();

/// Контроллер Split Tunneling для UI (ChangeNotifier).
class SplitTunnelController extends ChangeNotifier {
  /// Создаёт контроллер.
  SplitTunnelController({
    KeyValueStorage? storage,
    OnSplitRulesChanged? onRulesChanged,
    CorePinnedByUser? corePinnedByUser,
    String? initialRegionCode,
  })  : _store = storage == null ? null : SplitTunnelStorage(storage),
        _onRulesChanged = onRulesChanged,
        _corePinnedByUser = corePinnedByUser,
        _regionCode = RegionalPackCatalog.detectRegion(initialRegionCode);

  final SplitTunnelStorage? _store;
  final OnSplitRulesChanged? _onRulesChanged;
  final CorePinnedByUser? _corePinnedByUser;

  List<SplitRule> _rules = <SplitRule>[];
  RoutingMode _mode = RoutingMode.smart;
  String _regionCode;
  bool _bypassLocalNetwork = true;
  bool _splitDnsEnabled = true;
  bool _hasUserConfig = false;
  Set<String> _enabledPackIds = <String>{};
  Set<String> _disabledPackIds = <String>{};

  List<RoutingPack> _providerPacks = const <RoutingPack>[];
  String? _providerName; // провайдер загруженных списков (заголовок в UI)
  Map<String, LocalRuleSetRef> _syncedRuleSets =
      const <String, LocalRuleSetRef>{};
  Map<String, PackSyncStatus> _packStatuses = const <String, PackSyncStatus>{};

  String? _errorMessage;
  SplitTunnelError? _errorCode;
  Future<void> _commitQueue = Future<void>.value();

  /// Все инлайн-правила в порядке применения (иммутабельный список).
  List<SplitRule> get rules => List.unmodifiable(_rules);

  /// Только активные инлайн-правила.
  List<SplitRule> get activeRules =>
      List.unmodifiable(_rules.where((rule) => rule.enabled));

  /// Личные правила пользователя (Слой 1, не затираются подпиской).
  List<SplitRule> get userRules =>
      List.unmodifiable(_rules.where((rule) => !rule.builtin));

  /// Личные правила для Android-приложений (`RuleType.app`).
  List<SplitRule> get appRules => List.unmodifiable(
        _rules.where((rule) => !rule.builtin && rule.type == RuleType.app),
      );

  /// Возвращает выбранное действие для пакета [packageName] (null — не задано).
  RuleAction? actionForApp(String packageName) {
    final target = packageName.trim();
    for (final rule in _rules) {
      if (rule.builtin || !rule.enabled || rule.type != RuleType.app) continue;
      if (rule.pattern.split(RegExp(r'[,\s]+')).contains(target)) {
        return rule.action;
      }
    }
    return null;
  }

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

  /// Название провайдера, чьи пакеты показаны (null — неизвестно).
  String? get providerName => _providerName;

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
    String? providerName,
    Map<String, LocalRuleSetRef> ruleSetRefs =
        const <String, LocalRuleSetRef>{},
    Map<String, PackSyncStatus> statuses = const <String, PackSyncStatus>{},
    RoutingMode? suggestedMode,
    String? suggestedRegion,
    bool? suggestedBypassLocal,
    bool? suggestedSplitDns,
  }) {
    _providerPacks = List.unmodifiable(providerPacks);
    _providerName = providerName;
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

  /// Назначает или сбрасывает (`null`) правило для пакета [packageName].
  Future<bool> setAppRule(String packageName, RuleAction? action) =>
      _applyEdit(SplitRuleEdits.setAppRule(_rules, packageName, action));

  /// Собирает 3-слойный [RoutingSnapshot] для `SingBoxConfigGenerator`.
  RoutingSnapshot buildRoutingSnapshot({
    List<LocalRuleSetRef> fallbackRuleSets = const <LocalRuleSetRef>[],
    List<String> bypassDomains = const <String>[],
    List<String> captiveBypassDomains = const <String>[],
    DnsEndpoint? primaryDns,
    DnsEndpoint? fallbackDns,
    bool ipv6Enabled = false,
    bool blockStun = true,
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
        captiveBypassDomains: captiveBypassDomains,
        primaryDns: primaryDns,
        fallbackDns: fallbackDns,
        ipv6Enabled: ipv6Enabled,
        blockStun: blockStun,
      );

  /// Добавляет пользовательское правило.
  Future<void> addRule({
    required RuleType type,
    required String pattern,
    required RuleAction action,
  }) async {
    await _applyEdit(
      SplitRuleEdits.add(_rules, type: type, pattern: pattern, action: action),
    );
  }

  /// Обновляет существующее правило по идентификатору.
  Future<void> updateRule(
    String id, {
    required RuleType type,
    required String pattern,
    required RuleAction action,
  }) async {
    await _applyEdit(
      SplitRuleEdits.update(
        _rules,
        id,
        type: type,
        pattern: pattern,
        action: action,
      ),
    );
  }

  /// Удаляет правило по идентификатору.
  Future<void> removeRule(String id) async {
    await _applyEdit(SplitRuleEdits.remove(_rules, id));
  }

  /// Включает или выключает правило.
  Future<void> setRuleEnabled(String id, bool enabled) async {
    await _applyEdit(SplitRuleEdits.setEnabled(_rules, id, enabled));
  }

  /// Применяет пресет (идемпотентно).
  Future<void> applyPreset(String presetId) async {
    await _applyEdit(SplitRuleEdits.applyPreset(_rules, presetId));
  }

  /// Удаляет все правила пресета.
  Future<void> removePreset(String presetId) async {
    await _applyEdit(SplitRuleEdits.removePreset(_rules, presetId));
  }

  /// Полностью ли применён пресет.
  bool isPresetApplied(String presetId) =>
      SplitRuleEdits.isPresetApplied(_rules, presetId);

  /// Применяет инлайн-правила провайдера из подписки (идемпотентно).
  Future<void> applyProviderRules(List<SplitRule> rules) async {
    await _applyEdit(SplitRuleEdits.applyProviderRules(_rules, rules));
  }

  /// Удаляет все правила.
  Future<void> clearAll() async {
    await _applyEdit(SplitRuleEdits.clear());
  }

  /// Применяет результат правки: ошибка → код ошибки, изменение → сохранение
  /// и Zero-Drop reload. Возвращает `false`, только если правка отклонена.
  Future<bool> _applyEdit(RuleEdit edit) async {
    final error = edit.error;
    if (error != null) {
      _setError(error);
      return false;
    }
    final next = edit.rules;
    if (next == null) {
      // Идемпотентная правка: правила не меняются, прошлая ошибка снимается.
      _errorMessage = null;
      _errorCode = null;
      notifyListeners();
      return true;
    }
    _rules = next;
    await _commit();
    return true;
  }

  Future<void> _commit() {
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();

    final snapshotRules = List<SplitRule>.unmodifiable(_rules);
    final snapshotConfig = StoredRoutingConfig(
      mode: _mode,
      regionCode: _regionCode,
      bypassLocalNetwork: _bypassLocalNetwork,
      splitDnsEnabled: _splitDnsEnabled,
      hasUserConfig: _hasUserConfig,
      enabledPackIds: Set<String>.unmodifiable(_enabledPackIds),
      disabledPackIds: Set<String>.unmodifiable(_disabledPackIds),
    );
    final next = _commitQueue.then(
      (_) => _flushCommit(snapshotRules, snapshotConfig),
    );
    _commitQueue = next.catchError((Object _) {});
    return next;
  }

  Future<void> _flushCommit(
    List<SplitRule> rules,
    StoredRoutingConfig config,
  ) async {
    final store = _store;
    if (store != null) {
      try {
        await store.save(rules: rules, config: config);
      } catch (e) {
        _setError(SplitTunnelError.saveFailed, 'Не удалось сохранить: $e');
      }
    }

    final callback = _onRulesChanged;
    if (callback == null) return;
    Object? failure;
    try {
      await callback();
    } catch (e) {
      failure = e;
    }
    if (failure == null) return;
    // Ядро активной сессии не умеет новые правила (например, shoes на
    // компьютере умеет только «весь трафик»). Это не сбой reload: правило
    // сохранено, и пользователю нужен честный следующий шаг.
    if (failure is ConfigGenerationException &&
        failure.failure == ConfigGenerationFailure.unsupportedRouting) {
      // Ядро выбралось автоматически — после переподключения правила возьмёт
      // sing-box. Выбрано вручную — останется тем же, и переподключение
      // не поможет: обещать его нельзя.
      final code = (_corePinnedByUser?.call() ?? false)
          ? SplitTunnelError.rulesUnsupportedByCore
          : SplitTunnelError.rulesAfterReconnect;
      // Что именно не принято (режим, правило, `.srs`, портал), знает только
      // генератор: его текст остаётся в отладочном сообщении. Пользователь
      // видит перевод по коду, а не этот текст.
      _setError(
        code,
        '${SplitRuleValidator.defaultDebugMessage(code)}: ${failure.message}',
      );
      return;
    }
    _setError(
      SplitTunnelError.reloadFailed,
      'Правила сохранены, но reload не удался: $failure',
    );
  }

  void _setError(SplitTunnelError code, [String? debugMessage]) {
    _errorCode = code;
    _errorMessage =
        debugMessage ?? SplitRuleValidator.defaultDebugMessage(code);
    notifyListeners();
  }

  /// Снимает подсказку, которая больше не нужна: правила заработали.
  ///
  /// Настоящие ошибки не трогает — их снимает следующая операция с правилами.
  void clearNotice() {
    if (_errorCode?.isNotice != true) return;
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();
  }
}
