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
import '../models/provider_routing_profile.dart';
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
      final loaded = await store.loadRules();
      if (_disposed) return;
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
    _notifySafe();
  }

  void _notifySafe() {
    if (!_disposed) notifyListeners();
  }

  /// Синхронизирует пакеты провайдера и статусы `.srs` из активной подписки.
  void syncProviderState({
    required List<RoutingPack> providerPacks,
    String? providerName,
    Map<String, LocalRuleSetRef> ruleSetRefs =
        const <String, LocalRuleSetRef>{},
    Map<String, PackSyncStatus> statuses = const <String, PackSyncStatus>{},
    List<ProviderRoutingProfile>? providerProfiles,
    String? activeProviderId,
    String? connectedProviderId,
    RoutingMode? suggestedMode,
    String? suggestedRegion,
    bool? suggestedBypassLocal,
    bool? suggestedSplitDns,
  }) {
    _providerPacks = List.unmodifiable(providerPacks);
    _providerName = providerName;
    _syncedRuleSets = Map.unmodifiable(ruleSetRefs);
    _packStatuses = Map.unmodifiable(statuses);
    if (providerProfiles != null) {
      _providerProfiles = List.unmodifiable(providerProfiles);
    } else if (providerPacks.isNotEmpty) {
      _providerProfiles = List.unmodifiable([
        ProviderRoutingProfile(
          id: 'primary',
          name: providerName ?? '',
          packs: List.unmodifiable(providerPacks),
          statuses: Map.unmodifiable(statuses),
          isPrimary: true,
          isConnectedOwner: true,
          isActiveForRouting: true,
        ),
      ]);
    } else {
      _providerProfiles = const <ProviderRoutingProfile>[];
    }
    _activeProviderId = activeProviderId;
    _connectedProviderId = connectedProviderId;

    if (!_hasUserConfig) {
      if (suggestedMode != null) _mode = suggestedMode;
      if (suggestedRegion != null) {
        final nextRegion = RegionalPackCatalog.detectRegion(suggestedRegion);
        if (nextRegion != _regionCode) {
          _regionCode = nextRegion;
          if (_lastHydratedRegion != null &&
              _lastHydratedRegion != _regionCode) {
            unawaited(hydrateCachedGeoRuleSets());
          }
        }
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
}
