import 'dart:async';

import 'package:fetu/core/di/provider_routing.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/network/device_identity.dart';
import 'package:fetu/core/platform/deep_link_channel.dart';
import 'package:fetu/core/storage/data_disclosure_preferences.dart';
import 'package:fetu/core/storage/hive_storage.dart';
import 'package:fetu/core/storage/secure_subscription_storage.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/services/ruleset_cache_manager.dart';
import 'package:fetu/features/subscription/services/subscription_fetcher.dart';

/// Регистрирует подписки: основной и дополнительные провайдеры и связь
/// их списков маршрутизации с [SplitTunnelController].
///
/// [secureStorage] и [hiveStorage] — хранилища записей подписок;
/// [splitTunnelController] получает списки активного провайдера.
Future<void> registerSubscriptionServices({
  required SerializedSecureStorage secureStorage,
  required HiveStorage hiveStorage,
  required SplitTunnelController splitTunnelController,
}) async {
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
  final providersController = ProvidersController(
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
  );
  await Future.wait<void>([
    subscriptionController.initialize(),
    providersController.initialize(),
  ]);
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
  // применяются списки того провайдера, чей сервер подключён (иначе —
  // последнего активного либо основного).
  // Подписка активного провайдера, правила которой уже применены к туннелю.
  var syncedSubscription = ProviderRouting.resolve(null)?.subscription;
  var syncedHostsKey = ProviderRouting.allSubscriptionHosts().join('|');
  // Пересчитывает активного провайдера по узлу [node], обновляет его списки
  // в UI и, если подписка активного провайдера или список обходных доменов
  // изменились, синхронизирует туннель без лишнего reload.
  void syncProviderRouting(ServerNode? node) {
    final active = ProviderRouting.resolve(node);
    ProviderRouting.lastNode = node;
    ProviderRouting.syncPacks(active, splitTunnelController);
    final currentSubscription = active?.subscription;
    final hostsKey = ProviderRouting.allSubscriptionHosts().join('|');
    final subChanged = !identical(syncedSubscription, currentSubscription);
    final hostsChanged = hostsKey != syncedHostsKey;
    if (subChanged || hostsChanged) {
      syncedSubscription = currentSubscription;
      syncedHostsKey = hostsKey;
      if (currentSubscription != null) {
        ProviderRouting.syncSubscriptionWithTunnel(active);
      }
    }
  }

  // Хук вызывают сервис подключения (смена состояния) и контроллер
  // подключения (живая смена сервера): списки в UI следуют за узлом.
  ProviderRouting.uiSync = syncProviderRouting;
  syncProviderRouting(null);
  // Любое изменение любого провайдера (обновление, добавление, удаление).
  providersController
      .addListener(() => syncProviderRouting(ProviderRouting.lastNode));
}
