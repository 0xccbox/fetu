/// Контроллер правил, геобаз и профилей раздельного туннелирования.
///
/// Управляет режимом маршрутизации ([RoutingMode]), регионом, пакетами
/// провайдеров (автовыбор или ручное закрепление), готовыми геобазами `.srs`,
/// пользовательскими `.srs`-ссылками, локальной сетью и личными правилами.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/split_tunnel_constants.dart';
import '../../../core/diagnostics/core_event_log.dart';
import '../../../core/storage/key_value_storage.dart';
import '../../../core/utils/unique_id.dart';
import '../../connection/models/config_generation_exception.dart';
import '../../connection/models/local_rule_set_ref.dart';
import '../../settings/models/dns_settings.dart';
import '../models/custom_rule_set.dart';
import '../models/exit_server_option.dart';
import '../models/provider_routing_profile.dart';
import '../models/provider_routing_suggestion.dart';
import '../models/route_check_result.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/routing_snapshot.dart';
import '../models/rule_action.dart';
import '../models/rule_set_source_spec.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import '../models/split_tunnel_error.dart';
import '../services/desktop_process_rule_edit.dart';
import '../services/regional_pack_catalog.dart';
import '../services/route_checker.dart';
import '../services/routing_snapshot_builder.dart';
import '../services/ruleset_catalog_helper.dart';
import '../services/russian_apps_bypass.dart';
import '../services/smart_service_catalog.dart';
import '../services/split_rule_edits.dart';
import '../services/split_rule_validator.dart';
import '../services/split_tunnel_storage.dart';

part 'split_tunnel_commit_ops.dart';
part 'split_tunnel_provider_sync.dart';
part 'split_tunnel_geo_ops.dart';
part 'split_tunnel_rule_ops.dart';

/// Колбэк после изменения правил/режима/геобаз для Zero-Drop reload туннеля.
typedef OnSplitRulesChanged = Future<void> Function();

/// Колбэк загрузки/чтения кэша `.srs` для каталога и пользовательских ссылок.
typedef OnSyncGeoRuleSets = Future<RuleSetBatchSyncResult> Function(
  List<RuleSetSourceSpec> sources, {
  bool cacheOnly,
});

/// Колбэк очистки удалённого пользовательского `.srs` из кэша.
typedef OnInvalidateGeoRuleSet = Future<void> Function(
  String sourceId,
  String url,
);

/// Колбэк обновления `.srs`-файлов конкретного провайдера.
typedef OnRefreshProviderRuleSets = Future<void> Function(String providerId);

/// Колбэк удаления кэша `.srs`-файлов конкретного провайдера.
typedef OnRemoveProviderRuleSets = Future<void> Function(String providerId);

/// Провайдер служебных доменов, которые всегда идут напрямую.
typedef BypassDomainsProvider = List<String> Function();

/// Провайдер доступных серверов для закрепления за приложениями.
typedef ExitServerOptionsProvider = List<ExitServerOption> Function();

/// Провайдер id закреплённых серверов, которые сейчас реально доступны.
typedef AvailableExitIdsProvider = Set<String> Function();

/// Контроллер Split Tunneling для UI (ChangeNotifier).
class SplitTunnelController extends ChangeNotifier {
  /// Создаёт контроллер.
  SplitTunnelController({
    KeyValueStorage? storage,
    OnSplitRulesChanged? onRulesChanged,
    OnSyncGeoRuleSets? onSyncGeoRuleSets,
    OnInvalidateGeoRuleSet? onInvalidateGeoRuleSet,
    VoidCallback? onProviderSelectionChanged,
    OnRefreshProviderRuleSets? onRefreshProviderRuleSets,
    OnRemoveProviderRuleSets? onRemoveProviderRuleSets,
    BypassDomainsProvider? bypassDomainsProvider,
    ExitServerOptionsProvider? exitServerOptionsProvider,
    AvailableExitIdsProvider? availableExitIdsProvider,
    bool Function()? isVpnActive,
    String? initialRegionCode,
  })  : _store = storage == null ? null : SplitTunnelStorage(storage),
        _onRulesChanged = onRulesChanged,
        _onSyncGeoRuleSets = onSyncGeoRuleSets,
        _onInvalidateGeoRuleSet = onInvalidateGeoRuleSet,
        _onProviderSelectionChanged = onProviderSelectionChanged,
        _onRefreshProviderRuleSets = onRefreshProviderRuleSets,
        _onRemoveProviderRuleSets = onRemoveProviderRuleSets,
        _bypassDomainsProvider = bypassDomainsProvider,
        _exitServerOptionsProvider = exitServerOptionsProvider,
        _availableExitIdsProvider = availableExitIdsProvider,
        _isVpnActive = isVpnActive,
        _regionCode = RegionalPackCatalog.detectRegion(initialRegionCode);

  final SplitTunnelStorage? _store;
  final OnSplitRulesChanged? _onRulesChanged;
  OnSyncGeoRuleSets? _onSyncGeoRuleSets;
  OnInvalidateGeoRuleSet? _onInvalidateGeoRuleSet;
  VoidCallback? _onProviderSelectionChanged;
  OnRefreshProviderRuleSets? _onRefreshProviderRuleSets;
  OnRemoveProviderRuleSets? _onRemoveProviderRuleSets;
  BypassDomainsProvider? _bypassDomainsProvider;
  ExitServerOptionsProvider? _exitServerOptionsProvider;
  AvailableExitIdsProvider? _availableExitIdsProvider;
  final bool Function()? _isVpnActive;

  List<SplitRule> _rules = <SplitRule>[];
  RoutingMode _mode = RoutingMode.smart;
  int _routingModeRevision = 0;
  String _regionCode;
  bool _bypassLocalNetwork = true;
  bool _splitDnsEnabled = true;
  bool _hasUserConfig = false;
  Set<String> _enabledPackIds = <String>{};
  Set<String> _disabledPackIds = <String>{};
  String? _selectedProviderId;
  List<CustomRuleSet> _customRuleSets = const <CustomRuleSet>[];

  List<RoutingPack> _providerPacks = const <RoutingPack>[];
  List<ProviderRoutingProfile> _providerProfiles =
      const <ProviderRoutingProfile>[];
  String? _providerName;
  String? _activeProviderId;
  String? _connectedProviderId;
  Map<String, LocalRuleSetRef> _syncedRuleSets =
      const <String, LocalRuleSetRef>{};
  Map<String, PackSyncStatus> _packStatuses = const <String, PackSyncStatus>{};

  Map<String, LocalRuleSetRef> _catalogRuleSets =
      const <String, LocalRuleSetRef>{};
  Map<String, PackSyncStatus> _catalogStatuses =
      const <String, PackSyncStatus>{};
  Map<String, int> _catalogSizesKb = const <String, int>{};
  bool _isSyncingGeoBases = false;
  String? _syncingGeoPackId;
  String? _refreshingProviderId;
  String? _refreshingCustomRuleSetId;
  String? _lastHydratedRegion;
  int _geoSyncEpoch = 0;
  bool _disposed = false;

  String? _errorMessage;
  SplitTunnelError? _errorCode;
  Future<void> _commitQueue = Future<void>.value();

  /// Последнее успешно сохранённое состояние: к нему откатываемся, если
  /// запись на диск не удалась (B79).
  List<SplitRule> _savedRules = const <SplitRule>[];
  StoredRoutingConfig? _savedConfig;

  /// Предложение провайдера, ждущее решения пользователя (B46).
  ProviderRoutingSuggestion? _pendingSuggestion;
  String? _dismissedSuggestionSignature;
  String? _appliedSuggestionSignature;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Привязывает DI-хуки после инициализации модулей подписок.
  void attachExternalHandlers({
    OnSyncGeoRuleSets? onSyncGeoRuleSets,
    OnInvalidateGeoRuleSet? onInvalidateGeoRuleSet,
    VoidCallback? onProviderSelectionChanged,
    OnRefreshProviderRuleSets? onRefreshProviderRuleSets,
    OnRemoveProviderRuleSets? onRemoveProviderRuleSets,
    BypassDomainsProvider? bypassDomainsProvider,
    ExitServerOptionsProvider? exitServerOptionsProvider,
    AvailableExitIdsProvider? availableExitIdsProvider,
  }) {
    if (onSyncGeoRuleSets != null) _onSyncGeoRuleSets = onSyncGeoRuleSets;
    if (onInvalidateGeoRuleSet != null) {
      _onInvalidateGeoRuleSet = onInvalidateGeoRuleSet;
    }
    if (onProviderSelectionChanged != null) {
      _onProviderSelectionChanged = onProviderSelectionChanged;
    }
    if (onRefreshProviderRuleSets != null) {
      _onRefreshProviderRuleSets = onRefreshProviderRuleSets;
    }
    if (onRemoveProviderRuleSets != null) {
      _onRemoveProviderRuleSets = onRemoveProviderRuleSets;
    }
    if (bypassDomainsProvider != null) {
      _bypassDomainsProvider = bypassDomainsProvider;
    }
    if (exitServerOptionsProvider != null) {
      _exitServerOptionsProvider = exitServerOptionsProvider;
    }
    if (availableExitIdsProvider != null) {
      _availableExitIdsProvider = availableExitIdsProvider;
    }
  }

  List<SplitRule> get rules => List.unmodifiable(_rules);
  List<SplitRule> get activeRules =>
      List.unmodifiable(_rules.where((rule) => rule.enabled));
  List<SplitRule> get userRules =>
      List.unmodifiable(_rules.where((rule) => !rule.builtin));

  /// Личные правила сайтов и IP-подсетей (без правил приложений и программ).
  List<SplitRule> get siteRules => List.unmodifiable(
        _rules.where(
          (rule) =>
              !rule.builtin &&
              rule.type != RuleType.app &&
              rule.type != RuleType.process,
        ),
      );

  /// Личные правила приложений Android и программ компьютера.
  List<SplitRule> get appRules => List.unmodifiable(
        _rules.where(
          (rule) =>
              !rule.builtin &&
              rule.enabled &&
              (rule.type == RuleType.app || rule.type == RuleType.process),
        ),
      );

  /// Выбранное действие для пакета [packageName] (null — по общим правилам).
  RuleAction? actionForApp(String packageName) {
    final target = packageName.trim();
    for (final rule in _rules) {
      if (rule.builtin || !rule.enabled || rule.type != RuleType.app) continue;
      if (SplitRule.splitPattern(rule.pattern).contains(target)) {
        return rule.action;
      }
    }
    return null;
  }

  /// Правило программы компьютера по её процессам (прежде всего основному).
  SplitRule? desktopAppRuleFor(Iterable<String> processNames) =>
      DesktopProcessRuleEdit.ruleFor(_rules, processNames);

  /// Выбранное действие для программы компьютера по её процессам.
  RuleAction? actionForDesktopApp(Iterable<String> processNames) {
    final rule = desktopAppRuleFor(processNames);
    if (rule == null || !rule.enabled) return null;
    return rule.action;
  }

  bool get hasRules => _rules.isNotEmpty;
  RoutingMode get mode => _mode;

  /// Номер последнего запроса смены режима.
  ///
  /// Нужен UI, чтобы отсечь устаревшее подтверждение: при быстром выборе
  /// «global → smart → global» сравнения одного значения `mode` мало (ABA).
  int get routingModeRevision => _routingModeRevision;

  /// Подключён ли сейчас VPN — для подсказки об открытых страницах и приложениях.
  ///
  /// Состояние туннеля поставляет DI-колбэк: фича split_tunnel не импортирует
  /// сервис соединения напрямую.
  bool get isVpnActive => _isVpnActive?.call() ?? false;

  String get regionCode => _regionCode;
  bool get bypassLocalNetwork => _bypassLocalNetwork;
  bool get splitDnsEnabled => _splitDnsEnabled;

  /// Исключены ли российские приложения из VPN-туннеля на уровне Android.
  ///
  /// Это не отдельная настройка: тем же переключателем управляет региональный
  /// прямой набор RU, чтобы в UI не было двух галочек про одно и то же.
  bool get bypassRussianApps {
    if (RuleSetCatalogHelper.effectiveCatalogRegion(_regionCode) != 'RU') {
      return false;
    }
    final pack = RegionalPackCatalog.regionalPackFor('RU');
    return pack != null && isPackEnabled(pack);
  }

  String? get selectedProviderId => _selectedProviderId;
  List<RoutingPack> get providerPacks => _providerPacks;
  List<ProviderRoutingProfile> get providerProfiles => _providerProfiles;
  String? get providerName => _providerName;
  String? get activeProviderId => _activeProviderId;
  String? get connectedProviderId => _connectedProviderId;
  List<CustomRuleSet> get customRuleSets => _customRuleSets;
  bool get isSyncingGeoBases => _isSyncingGeoBases;
  String? get syncingGeoPackId => _syncingGeoPackId;
  String? get refreshingProviderId => _refreshingProviderId;
  String? get refreshingCustomRuleSetId => _refreshingCustomRuleSetId;

  /// Сводка готовности видимых геобаз каталога для текущего региона и режима.
  GeoBasesSummary get geoBasesSummary => RuleSetCatalogHelper.summarizeGeoBases(
        regionCode: _regionCode,
        mode: _mode,
        catalogStatuses: _catalogStatuses,
      );

  /// Все доступные пакеты (активный провайдер + регион/глобальные + свои `.srs`).
  List<RoutingPack> get availablePacks => List.unmodifiable([
        ..._providerPacks,
        ...RegionalPackCatalog.packsForRegion(
          RuleSetCatalogHelper.effectiveCatalogRegion(_regionCode),
        ),
        for (final custom in _customRuleSets) custom.toRoutingPack(),
      ]);

  /// Активные пакеты с учётом [mode] и пользовательских тумблеров.
  List<RoutingPack> get activePacks => List.unmodifiable([
        for (final pack in availablePacks)
          if (isPackEnabled(pack) && _packEffectiveInMode(pack)) pack,
      ]);

  bool _packEffectiveInMode(RoutingPack pack) {
    if (RoutingSnapshotBuilder.isActionEffectiveInMode(pack.action, _mode)) {
      return true;
    }
    for (final source in pack.effectiveRuleSetSources) {
      if (RoutingSnapshotBuilder.isActionEffectiveInMode(
        source.action,
        _mode,
      )) {
        return true;
      }
    }
    for (final rule in pack.inlineRules) {
      if (rule.enabled &&
          RoutingSnapshotBuilder.isActionEffectiveInMode(rule.action, _mode)) {
        return true;
      }
    }
    return false;
  }

  String? get errorMessage => _errorMessage;
  SplitTunnelError? get errorCode => _errorCode;

  /// Рекомендация провайдера, ожидающая решения пользователя (B46).
  ProviderRoutingSuggestion? get pendingProviderSuggestion =>
      _pendingSuggestion;

  /// Сколько JSON-записей правил не поместилось в лимит при последней сборке
  /// снимка маршрутизации (аудит A15). Ноль — ничего не отброшено.
  int get droppedInlineRules => _droppedInlineRules;
  int _droppedInlineRules = 0;

  /// Сколько сохранённых правил не прочиталось (или было исправлено) при
  /// последней загрузке — предупреждение для пользователя (B47).
  int get skippedRulesOnLoad => _skippedRulesOnLoad;
  int _skippedRulesOnLoad = 0;

  /// Включён ли конкретный пакет с учётом выбора пользователя и дефолта.
  bool isPackEnabled(RoutingPack pack) {
    if (pack.source == RoutingPackSource.custom) {
      return !_disabledPackIds.contains(pack.id) && pack.enabledByDefault;
    }
    if (_disabledPackIds.contains(pack.id)) return false;
    if (_enabledPackIds.contains(pack.id)) return true;
    return pack.enabledByDefault;
  }

  /// Включён ли хотя бы один пакет в профиле провайдера [profile].
  bool isProviderProfileEnabled(ProviderRoutingProfile profile) =>
      profile.packs.any(isPackEnabled);

  /// Статус синхронизации `.srs` для пакета (опционально конкретного [profile]).
  PackSyncStatus syncStatusFor(
    RoutingPack pack, {
    ProviderRoutingProfile? profile,
  }) =>
      RuleSetCatalogHelper.packSyncStatus(
        pack,
        providerStatuses: profile == null
            ? _packStatuses
            : {
                ...profile.statuses,
                if (profile.isActiveForRouting) ..._packStatuses,
              },
        catalogStatuses: _catalogStatuses,
      );

  /// Общий статус `.srs` для карточки провайдера.
  PackSyncStatus syncStatusForProfile(ProviderRoutingProfile profile) =>
      RuleSetCatalogHelper.profileSyncStatus(
        profile,
        activeProviderStatuses: _packStatuses,
      );

  /// Размер кэшированного `.srs` пользовательского списка в КБ (если известен).
  int? customRuleSetSizeKb(CustomRuleSet item) =>
      _catalogSizesKb[item.sourceId];

  /// Загружает правила и конфигурацию маршрутизации из хранилища.
  Future<void> initialize() async {
    final store = _store;
    if (store == null) return;

    var needsDedupSave = false;
    try {
      RuleLoadReport? loadReport;
      final loaded = await store.loadRules(
        onReport: (report) => loadReport = report,
      );
      if (_disposed) return;
      final report = loadReport;
      if (report != null) {
        if (report.legacyGeoIp > 0) {
          _errorCode = SplitTunnelError.invalidGeoip;
          _errorMessage = SplitRuleValidator.defaultDebugMessage(
            SplitTunnelError.invalidGeoip,
          );
        }
        // Нечитаемые/исправленные правила — видимое предупреждение (B47).
        _skippedRulesOnLoad = report.invalid + report.sanitized;
      }
      if (loaded != null) {
        final deduped = dedupeIds(
          loaded,
          idOf: (r) => r.id,
          withId: (r, newId) => r.copyWith(id: newId),
        );
        needsDedupSave = !identical(deduped, loaded);
        _rules = deduped;
      }
    } catch (e) {
      if (_disposed) return;
      _setError(SplitTunnelError.loadFailed, 'Не удалось загрузить: $e');
    }

    final cfg = await store.loadConfig();
    if (_disposed) return;
    if (cfg != null) {
      _mode = cfg.mode;
      _regionCode = cfg.regionCode;
      _bypassLocalNetwork = cfg.bypassLocalNetwork;
      _splitDnsEnabled = cfg.splitDnsEnabled;
      _hasUserConfig = cfg.hasUserConfig;
      // Миграция: встроенный ad-block убран из UI, отключаем старый выбор.
      _enabledPackIds = Set<String>.unmodifiable(
        {...cfg.enabledPackIds}..remove(RegionalPackCatalog.adsBlockId),
      );
      _disabledPackIds = cfg.disabledPackIds;
      _selectedProviderId = cfg.selectedProviderId;
      final dedupedSets = dedupeIds(
        cfg.customRuleSets,
        idOf: (c) => c.id,
        withId: (c, newId) => c.copyWith(id: newId),
      );
      if (!identical(dedupedSets, cfg.customRuleSets)) needsDedupSave = true;
      _customRuleSets = dedupedSets;
    }
    if (needsDedupSave && !_disposed) {
      // Пишем разведённые ID напрямую в хранилище без _commit: на старте VPN
      // трогать не нужно, но старые дубли не должны пересчитываться при каждом входе.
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
            selectedProviderId: _selectedProviderId,
            customRuleSets: _customRuleSets,
          ),
        );
      } catch (_) {
        // В памяти ID уже разведены — сбой записи не должен ронять запуск.
        CoreEventLog.instance.recordSubsystemIssue('settings_save_failed');
      }
    }
    _rememberSavedState();
    _notifySafe();
  }

  void _notifySafe() {
    if (!_disposed) notifyListeners();
  }
}
