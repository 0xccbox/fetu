import 'dart:async';

import 'package:fetu/core/di/modules/protected_storage_recovery.dart';
import 'package:fetu/core/di/pinned_exit_resolver.dart';
import 'package:fetu/core/di/provider_routing.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/network/device_identity.dart';
import 'package:fetu/core/platform/deep_link_channel.dart';
import 'package:fetu/core/storage/data_disclosure_preferences.dart';
import 'package:fetu/core/storage/hive_storage.dart';
import 'package:fetu/core/storage/secure_subscription_storage.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_session_memory.dart';
import 'package:fetu/features/servers/services/last_server_memory.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_routing.dart';
import 'package:fetu/features/subscription/services/ruleset_cache_manager.dart';
import 'package:fetu/features/subscription/services/ruleset_sync_service.dart';
import 'package:fetu/features/subscription/services/subscription_fetcher.dart';
import 'package:flutter/foundation.dart';

/// Регистрирует подписки: основной и дополнительные провайдеры и связь
/// их списков маршрутизации с [SplitTunnelController].
///
/// [secureStorage] и [hiveStorage] — хранилища записей подписок;
/// [splitTunnelController] получает списки активного провайдера.
void registerSubscriptionServices({
  required SerializedSecureStorage secureStorage,
  required HiveStorage hiveStorage,
  required SplitTunnelController splitTunnelController,
}) {
  // 7. Регистрируем контроллер подписок (ФАЗА 9) и автообновление.
  //    Загрузчик по умолчанию — общий HTTP-пул (правило 3) и передаёт
  //    анонимный ID установки (HWID): панели с лимитом устройств без него
  //    отдают заглушки «Приложение не поддерживается».
  //    ID установки лежит в защищённом хранилище; старая запись из Hive
  //    переносится автоматически с тем же значением (HWID не меняется).
  final deviceIdentity = DeviceIdentity(
    storage: SecureSubscriptionStorage(
      secure: secureStorage,
      legacy: hiveStorage,
      compactLegacy: hiveStorage.compact,
    ),
  );
  sl.registerLazySingleton<DeviceIdentity>(() => deviceIdentity);
  sl.registerLazySingleton<DeepLinkChannel>(
    DeepLinkChannel.new,
    dispose: (c) => c.dispose(),
  );
  SubscriptionHttpFetcher createHttpFetcher() =>
      SubscriptionHttpFetcher(headersProvider: deviceIdentity.headers);
  // Ссылка на основную подписку для её же колбэка `onRuleSetsUpdated`:
  // колбэк создаётся раньше, чем сам контроллер, поэтому читает её лениво.
  SubscriptionController? primaryRef;
  final settingsController = sl<SettingsController>();
  final disclosures = sl<DataDisclosurePreferences>();
  bool canAutoUpdate() => disclosures.isAccepted(DataDisclosure.subscription);
  final subscriptionController = SubscriptionController(
    storage: SecureSubscriptionStorage(
      secure: secureStorage,
      legacy: hiveStorage,
      compactLegacy: hiveStorage.compact,
    ),
    httpFetcher: createHttpFetcher(),
    ruleSetCacheManager: sl<RuleSetCacheManager>(),
    onRuleSetsUpdated: () => ProviderRouting.reloadIfActive(primaryRef),
    enableAutoUpdate: true,
    canAutoUpdate: canAutoUpdate,
    autoUpdatePreference: settingsController.subscriptionAutoUpdate,
  );
  primaryRef = subscriptionController;
  sl.registerLazySingleton<SubscriptionController>(
    () => subscriptionController,
  );

  // 7.1. Дополнительные провайдеры: своя запись, серверы, ссылки и списки
  //      маршрутизации у каждого (применяются при подключении к их серверам).
  final extraStorage = SecureSubscriptionStorage(
    secure: secureStorage,
    legacy: hiveStorage,
    compactLegacy: hiveStorage.compact,
  );
  late final ProvidersController providersController;
  providersController = ProvidersController(
    primary: subscriptionController,
    storage: extraStorage,
    createExtra: (key) {
      // Дополнительный провайдер скачивает свои `.srs`-списки в общий кэш
      // под уникальными id (префикс), его правила действуют при подключении
      // к его серверам; автообновление следует общей настройке.
      SubscriptionController? self;
      self = SubscriptionController(
        storage: extraStorage,
        httpFetcher: createHttpFetcher(),
        ruleSetCacheManager: sl<RuleSetCacheManager>(),
        onRuleSetsUpdated: () => ProviderRouting.reloadIfActive(self),
        enableAutoUpdate: true,
        canAutoUpdate: canAutoUpdate,
        autoUpdatePreference: settingsController.subscriptionAutoUpdate,
        storageKey: key,
      );
      return self;
    },
    onProviderRemoved: ({
      required removedNodeIds,
      required remainingNodeIds,
    }) async {
      final removed = removedNodeIds.difference(remainingNodeIds);
      if (removed.isEmpty) return;
      if (sl.isRegistered<NodeProtocolPreferenceController>()) {
        await sl<NodeProtocolPreferenceController>().forgetMany(removed);
      }
      if (sl.isRegistered<LastServerMemory>()) {
        await sl<LastServerMemory>().clearIfNodeIn(removed);
      }
      if (sl.isRegistered<NetworkProfileMemory>()) {
        await sl<NetworkProfileMemory>().forgetRelayIds(removed);
      }
      if (sl.isRegistered<TunnelSessionMemory>()) {
        await sl<TunnelSessionMemory>().clearIfMatches(removed);
      }
    },
    onResetProtectedStorage: () => ProtectedStorageRecovery(
      secureStorage: secureStorage,
      providers: providersController,
      deviceIdentity: deviceIdentity,
      sessionMemory: sl.isRegistered<TunnelSessionMemory>()
          ? sl<TunnelSessionMemory>()
          : null,
    ).reset(),
  );
  providersController.applyAutoUpdatePreference(
    settingsController.subscriptionAutoUpdate,
  );
  settingsController.addListener(() {
    providersController.applyAutoUpdatePreference(
      settingsController.subscriptionAutoUpdate,
    );
  });
  sl.registerLazySingleton<ProvidersController>(() => providersController);

  // Связываем списки провайдера с SplitTunnelController: показываются и
  // применяются списки закреплённого провайдера или владельца узла.
  var syncedOwnerSubscription = ProviderRouting.ownerOf(null)?.subscription;
  var syncedActiveSubscription = ProviderRouting.resolve(null)?.subscription;
  var syncedRoutingId = ProviderRouting.resolve(null)?.storageKey;
  var syncedHostsKey = ProviderRouting.allSubscriptionHosts().join('|');

  void syncProviderRouting(ServerNode? node) {
    final active = ProviderRouting.resolve(node);
    final nodeOwner = ProviderRouting.ownerOf(node);
    ProviderRouting.lastNode = node;
    ProviderRouting.syncPacks(active, splitTunnelController);

    // Если закреплённый провайдер удалён/истёк, сбрасываем orphaned выбор в Авто.
    // Пока провайдеры ещё грузятся в фоне, список неполный — выбор не трогаем.
    final selectedId = splitTunnelController.selectedProviderId;
    final providersLoaded = providersController.isInitialized &&
        providersController.all.every((p) => p.isInitialized);
    if (providersLoaded &&
        selectedId != null &&
        !splitTunnelController.providerProfiles
            .any((p) => p.id == selectedId)) {
      unawaited(splitTunnelController.clearMissingSelectedProvider());
    }

    final currentOwnerSub = nodeOwner?.subscription;
    final currentActiveSub = active?.subscription;
    final currentRoutingId = active?.storageKey;
    final hostsKey = ProviderRouting.allSubscriptionHosts().join('|');
    final ownerSubChanged =
        !identical(syncedOwnerSubscription, currentOwnerSub);
    final activeSubChanged =
        !identical(syncedActiveSubscription, currentActiveSub);
    final routingChanged = syncedRoutingId != currentRoutingId;
    final hostsChanged = hostsKey != syncedHostsKey;
    if (ownerSubChanged || activeSubChanged || routingChanged || hostsChanged) {
      syncedOwnerSubscription = currentOwnerSub;
      syncedActiveSubscription = currentActiveSub;
      syncedRoutingId = currentRoutingId;
      syncedHostsKey = hostsKey;
      if (ownerSubChanged && currentOwnerSub != null) {
        ProviderRouting.syncSubscriptionWithTunnel(nodeOwner);
      } else if ((activeSubChanged && currentActiveSub != null) ||
          routingChanged ||
          hostsChanged) {
        ProviderRouting.syncSubscriptionWithTunnel(active ?? nodeOwner);
      }
    }
  }

  // Хук вызывают сервис подключения (смена состояния) и контроллер
  // подключения (живая смена сервера): списки в UI следуют за узлом.
  ProviderRouting.uiSync = syncProviderRouting;
  final ruleSetCache = sl<RuleSetCacheManager>();
  final ruleSetSync = RuleSetSyncService(manager: ruleSetCache);
  splitTunnelController.attachExternalHandlers(
    onSyncGeoRuleSets: (specs, {bool cacheOnly = false}) =>
        ruleSetSync.syncSpecs(specs, cacheOnly: cacheOnly),
    onInvalidateGeoRuleSet: (sourceId, url) =>
        ruleSetCache.invalidate(sourceId, url: url),
    onProviderSelectionChanged: () =>
        syncProviderRouting(ProviderRouting.lastNode),
    bypassDomainsProvider: () => [
      ...ProviderRouting.allSubscriptionHosts(),
      ...?ProviderRouting.captiveBypassDomainsProvider?.call(),
    ],
    exitServerOptionsProvider: () =>
        PinnedExitResolver.fromGetIt(sl).optionsForUi(),
    availableExitIdsProvider: () =>
        PinnedExitResolver.fromGetIt(sl).availableIds(
      splitTunnelController.rules,
    ),
    onRefreshProviderRuleSets: (providerId) async {
      for (final item in providersController.all) {
        if (item.storageKey == providerId) {
          await item.syncRuleSets();
          break;
        }
      }
    },
    onRemoveProviderRuleSets: (providerId) async {
      for (final item in providersController.all) {
        if (item.storageKey == providerId) {
          for (final rs in item.routingRuleSets) {
            await ruleSetCache.invalidate(rs.id, url: rs.url);
          }
          item.clearCachedRuleSets();
          syncProviderRouting(ProviderRouting.lastNode);
          break;
        }
      }
    },
  );
  syncProviderRouting(null);
  unawaited(splitTunnelController.hydrateCachedGeoRuleSets());
  // Любое изменение любого провайдера (обновление, добавление, удаление).
  providersController
      .addListener(() => syncProviderRouting(ProviderRouting.lastNode));

  // Тяжёлое чтение защищённого хранилища и разбор сохранённой подписки идут
  // после показа окна: первый кадр не ждёт Keystore и isolate.
  unawaited(
    _loadProvidersInBackground(subscriptionController, providersController),
  );
}

/// Запускает первичную загрузку подписок в фоне и не теряет ошибки.
Future<void> _loadProvidersInBackground(
  SubscriptionController primary,
  ProvidersController providers,
) async {
  try {
    await Future.wait<void>([
      primary.initialize(),
      providers.initialize(),
    ]);
  } on Object catch (error) {
    CoreEventLog.instance.recordInitFailure('subscriptions', error);
    if (kDebugMode) {
      debugPrint('[DI] subscriptions init failed: ${error.runtimeType}');
    }
  }
}
