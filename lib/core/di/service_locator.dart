import 'dart:async';
import 'dart:io';

import 'package:fetu/core/network/device_identity.dart';
import 'package:fetu/core/network/http_connection_pool.dart';
import 'package:fetu/core/storage/hive_storage.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/core/storage/secure_subscription_storage.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/design_system/theme/theme_controller.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/network_change_watcher.dart';
import 'package:fetu/features/connection/services/tunnel_notification_payload.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/services/last_server_memory.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/settings/services/subscription_key_store.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/services/ruleset_cache_manager.dart';
import 'package:fetu/features/subscription/services/subscription_fetcher.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/app_localizations_en.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:path_provider/path_provider.dart';

/// Глобальный экземпляр Service Locator для инъекции зависимостей.
final GetIt sl = GetIt.instance;

/// Инициализирует базовые зависимости приложения.
///
/// Вызывается один раз при запуске в [main()].
/// Регистрирует все синглтоны и сервисы Core-слоя.
Future<void> setupDependencies() async {
  // 1. Инициализируем и регистрируем локальное хранилище.
  final hiveStorage = HiveStorage();
  await hiveStorage.init();
  sl.registerLazySingleton<KeyValueStorage>(() => hiveStorage);

  // 1.5. Выбор протоколов узлов (Auto / конкретный канал) для главного экрана.
  final nodeProtocolPreferences = NodeProtocolPreferenceController(
    storage: sl<KeyValueStorage>(),
  );
  try {
    await nodeProtocolPreferences.initialize();
  } catch (_) {}
  sl.registerLazySingleton<NodeProtocolPreferenceController>(
    () => nodeProtocolPreferences,
  );

  // 2. Регистрируем HTTP Connection Pool (синглтон уже создан внутри).
  sl.registerLazySingleton<HttpConnectionPool>(
    () => HttpConnectionPool.instance,
  );

  // 3. Регистрируем контроллер темы
  final themeController = ThemeController(sl<KeyValueStorage>());
  try {
    await themeController.initialize();
  } catch (_) {}
  sl.registerLazySingleton<ThemeController>(() => themeController);

  // Одинаковые Android-настройки для подписки и её ключей: плагин
  // мигрирует уже записанные значения при переходе на EncryptedSharedPreferences.
  final secureStorage = SerializedSecureStorage(
    const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
    ),
  );
  final settingsController = SettingsController(
    service: SettingsService(storage: sl<KeyValueStorage>()),
    keyStore: SubscriptionKeyStore(serialized: secureStorage),
  );
  try {
    await settingsController.initialize();
  } catch (_) {}
  sl.registerLazySingleton<SettingsController>(() => settingsController);

  // 4.5. Память сетевых профилей (Wi-Fi/Cellular) и статистика протоколов.
  final networkMemory = NetworkProfileMemory(storage: sl<KeyValueStorage>());
  try {
    await networkMemory.initialize();
  } catch (_) {}
  sl.registerLazySingleton<NetworkProfileMemory>(() => networkMemory);

  // 5. Регистрируем менеджер .srs кэша (правило 32, дисковое хранение), failover и VPN service.
  sl.registerLazySingleton<RuleSetCacheManager>(
    () => RuleSetCacheManager(
      storage: sl<KeyValueStorage>(),
      cacheDirProvider: _resolveRuleSetCacheDir,
    ),
  );
  sl.registerLazySingleton<ProtocolHealthMonitor>(ProtocolHealthMonitor.new);
  sl.registerLazySingleton<FailoverOrchestrator>(
    () => FailoverOrchestrator(healthMonitor: sl<ProtocolHealthMonitor>()),
  );

  sl.registerLazySingleton<VpnConnectionService>(() {
    final service = VpnConnectionService(
      routingSnapshotProvider: () =>
          sl<SplitTunnelController>().buildRoutingSnapshot(
        fallbackRuleSets: sl.isRegistered<SubscriptionController>()
            ? sl<SubscriptionController>().activeRuleSets
            : const <LocalRuleSetRef>[],
        bypassDomains: sl.isRegistered<SubscriptionController>()
            ? sl<SubscriptionController>().subscriptionHosts
            : const <String>[],
      ),
      splitRulesProvider: () => sl<SplitTunnelController>().activeRules,
      ruleSetsProvider: () => sl<SubscriptionController>().activeRuleSets,
      notificationSession: (node) => TunnelNotificationPayload.encode(
        node: node,
        l10n: _activeLocalizations(),
        languageTag: _activeLanguageTag(),
      ),
    );
    final failover = sl<FailoverOrchestrator>();
    failover.bindSwitchHandler(service.switchProtocol);
    failover.bindRelaySwitchHandler(service.switchToBackupRelay);
    failover.failoverEvents.listen((event) {
      unawaited(
        sl<NetworkProfileMemory>().recordFailure(protocol: event.fromProtocol),
      );
      unawaited(
        sl<NetworkProfileMemory>().recordSuccess(protocol: event.toProtocol),
      );
      if (sl.isRegistered<NetworkChangeWatcher>()) {
        sl<NetworkChangeWatcher>().updateTunnelState(
          isConnected: true,
          currentProtocol: event.toProtocol,
          availableProtocols: service.availableProtocols,
        );
      }
    });

    service.stateStream.listen((state) {
      final node = service.currentNode;
      if (state == ConnectionState.connected && node != null) {
        if (sl.isRegistered<NetworkChangeWatcher>()) {
          sl<NetworkChangeWatcher>().updateTunnelState(
            isConnected: true,
            currentProtocol: node.protocol,
            availableProtocols: service.availableProtocols,
          );
        }
        unawaited(
          failover.start(
            node,
            node.protocol,
            availableProtocols: service.availableProtocols,
            canaryTcpPort: service.canaryTcpPort,
          ),
        );
        if (sl.isRegistered<ServerListController>()) {
          unawaited(
            sl<ServerListController>().recordConnectionSuccess(
              protocol: node.protocol,
              relayId: service.currentRelayNode?.id,
            ),
          );
        }
        // Bootstrap-through-Tunnel: если .srs заблокирован без VPN,
        // тихо докачиваем его через активный туннель и делаем Zero-Drop reload.
        if (sl.isRegistered<SubscriptionController>()) {
          final sub = sl<SubscriptionController>();
          if (sub.hasPendingRuleSetRetries) {
            unawaited(sub.syncRuleSets());
          }
        }
      } else if (state == ConnectionState.disconnected) {
        if (sl.isRegistered<NetworkChangeWatcher>()) {
          sl<NetworkChangeWatcher>().updateTunnelState(isConnected: false);
        }
        unawaited(failover.stop());
      }
    });
    service.coreErrorStream.listen(failover.reportCoreError);
    return service;
  });
  sl.registerLazySingleton<ConnectionController>(() {
    final controller = ConnectionController(sl<VpnConnectionService>());
    controller.nodeChanges.listen((node) {
      final service = sl<VpnConnectionService>();
      if (sl.isRegistered<FailoverOrchestrator>()) {
        unawaited(
          sl<FailoverOrchestrator>().start(
            node,
            node.protocol,
            availableProtocols: service.availableProtocols,
            canaryTcpPort: service.canaryTcpPort,
          ),
        );
      }
      if (sl.isRegistered<NetworkChangeWatcher>()) {
        sl<NetworkChangeWatcher>().updateTunnelState(
          isConnected: true,
          currentProtocol: node.protocol,
          availableProtocols: service.availableProtocols,
        );
      }
      if (sl.isRegistered<ServerListController>()) {
        unawaited(
          sl<ServerListController>().recordConnectionSuccess(
            protocol: node.protocol,
            relayId: service.currentRelayNode?.id,
          ),
        );
      }
    });
    return controller;
  });

  // 6. Регистрируем контроллер Split Tunneling.
  //    После каждого изменения правил/режима конфигурация активного туннеля
  //    перезагружается без разрыва (Zero-Drop Live Reload, правило 8).
  final splitTunnelController = SplitTunnelController(
    storage: sl<KeyValueStorage>(),
    initialRegionCode: PlatformDispatcher.instance.locale.countryCode,
    onRulesChanged: () => sl<VpnConnectionService>().applySplitRules(),
  );
  try {
    await splitTunnelController.initialize();
  } catch (_) {}
  sl.registerLazySingleton<SplitTunnelController>(() => splitTunnelController);

  // 7. Регистрируем контроллер подписок (ФАЗА 9) и автообновление.
  //    Загрузчик по умолчанию — общий HTTP-пул (правило 3);
  //    ключи vpn:// приходят из настроек (secure-storage).
  //    Загрузчик передаёт анонимный ID установки (HWID): панели с лимитом
  //    устройств без него отдают заглушки «Приложение не поддерживается».
  final deviceIdentity = DeviceIdentity(storage: sl<KeyValueStorage>());
  sl.registerLazySingleton<DeviceIdentity>(() => deviceIdentity);
  SubscriptionHttpFetcher createHttpFetcher() =>
      SubscriptionHttpFetcher(headersProvider: deviceIdentity.headers);
  final subscriptionController = SubscriptionController(
    storage: SecureSubscriptionStorage(
      secure: secureStorage,
      legacy: hiveStorage,
      compactLegacy: hiveStorage.compact,
    ),
    httpFetcher: createHttpFetcher(),
    keysProvider: () => sl<SettingsController>().loadKeys(),
    ruleSetCacheManager: sl<RuleSetCacheManager>(),
    onRuleSetsUpdated: () =>
        unawaited(sl<VpnConnectionService>().applySplitRules()),
    enableAutoUpdate: true,
  );
  await subscriptionController.initialize();
  sl.registerLazySingleton<SubscriptionController>(
    () => subscriptionController,
  );

  // 7.1. Дополнительные провайдеры: своя запись, серверы и ссылки у каждого,
  //      без влияния на раздельное туннелирование основной подписки.
  final extraStorage = SecureSubscriptionStorage(
    secure: secureStorage,
    legacy: hiveStorage,
    compactLegacy: hiveStorage.compact,
  );
  final providersController = ProvidersController(
    primary: subscriptionController,
    storage: extraStorage,
    createExtra: (key) => SubscriptionController(
      storage: extraStorage,
      httpFetcher: createHttpFetcher(),
      keysProvider: () => sl<SettingsController>().loadKeys(),
      storageKey: key,
    ),
  );
  await providersController.initialize();
  sl.registerLazySingleton<ProvidersController>(() => providersController);

  // Связываем пакеты провайдера из подписки с SplitTunnelController.
  void syncProviderRouting() =>
      _syncProviderRoutingPacks(subscriptionController, splitTunnelController);
  syncProviderRouting();
  var syncedSubscription = subscriptionController.subscription;
  subscriptionController.addListener(() {
    syncProviderRouting();
    final currentSubscription = subscriptionController.subscription;
    if (!identical(syncedSubscription, currentSubscription)) {
      syncedSubscription = currentSubscription;
      if (currentSubscription != null) {
        unawaited(sl<VpnConnectionService>().applySplitRules());
      }
    }
  });

  // 7.5. Роуминг сетей (создаётся до списка серверов: контроллер
  //      списка читает его снимок сети для подбора канала «Авто»).
  final roamingController = NetworkRoamingController(
    memory: sl<NetworkProfileMemory>(),
    storage: sl<KeyValueStorage>(),
  );
  try {
    await roamingController.initialize();
  } catch (_) {}
  sl.registerLazySingleton<NetworkRoamingController>(() => roamingController);

  // 7.7. Регистрируем фичу серверов: PingService (кэш 5 мин),
  //      SmartNodeScorer (API-клиент умного выбора с TTL-кэшем)
  //      и ServerListController.
  final lastServerMemory = LastServerMemory(storage: sl<KeyValueStorage>());
  await lastServerMemory.initialize();
  sl.registerLazySingleton<PingService>(PingService.new);
  sl.registerLazySingleton<SmartNodeScorer>(
    () => SmartNodeScorer(
      pingService: sl<PingService>(),
      networkMemory: sl<NetworkProfileMemory>(),
    ),
  );
  final serverListController = ServerListController(
    pingService: sl<PingService>(),
    scorer: sl<SmartNodeScorer>(),
    networkMemory: sl<NetworkProfileMemory>(),
    roamingController: roamingController,
    lastServerMemory: lastServerMemory,
    subscriptionProvider: () => sl<SubscriptionController>().subscription,
  )..syncWithSubscription(subscriptionController.subscription);
  subscriptionController.addListener(
    () => serverListController.syncWithSubscription(
      subscriptionController.subscription,
    ),
  );
  sl.registerLazySingleton<ServerListController>(() => serverListController);

  final networkWatcher = NetworkChangeWatcher(
    networkMemory: sl<NetworkProfileMemory>(),
  );
  networkWatcher.bindHandoverHandler(_handleNetworkHandover);
  networkWatcher.start();
  sl.registerLazySingleton<NetworkChangeWatcher>(() => networkWatcher);

  // 8. Регистрируем контроллер диагностики (ФАЗА 10): снимок
  //    состояния собирается здесь, в композиционном корне, — фичи
  //    не импортируют чужие контроллеры (правило зависимостей).
  sl.registerLazySingleton<DiagnosticsController>(
    () {
      final controller = DiagnosticsController(
        builder: DiagnosticReportBuilder(
          snapshotProvider: _buildDiagnosticSnapshot,
        ),
        probe: RealDelayProbe(),
        isTunnelActive: () => sl<ConnectionController>().state.isActive,
      )..refresh();
      return controller;
    },
  );
}

/// Собирает снимок состояния приложения для диагностического отчёта.
///
/// Композиционный корень — единственное место, где контроллеры
/// разных фич читаются вместе (правило зависимостей CODEBASE_MAP).
DiagnosticSnapshot _buildDiagnosticSnapshot() {
  final connection = sl<ConnectionController>();
  final splitTunnel = sl<SplitTunnelController>();
  final subscription = sl<SubscriptionController>().subscription;

  return DiagnosticSnapshot(
    uiMode: sl<SettingsController>().mode,
    tunnelMode: sl<VpnConnectionService>().mode.name,
    connectionState: connection.state,
    protocol: connection.currentNode?.protocol,
    metrics: connection.state.isActive ? connection.metrics : null,
    activeSplitRules: splitTunnel.activeRules.length,
    totalSplitRules: splitTunnel.rules.length,
    providerName: subscription?.branding?.appName ?? subscription?.name,
    subscriptionExpiresAt: subscription?.expireAt,
    subscriptionNodeCount: subscription?.nodes.length,
    developerMeta: subscription?.cabinet?.developerMeta,
  );
}

/// Активные переводы для подписей вне виджетов (системное уведомление).
AppLocalizations _activeLocalizations() {
  final code = _activeLanguageTag();
  return code == 'en' ? AppLocalizationsEn() : AppLocalizationsRu();
}

/// Язык интерфейса для форматирования чисел в уведомлении.
///
/// Ручной выбор языка в настройках приоритетнее языка системы.
String _activeLanguageTag() {
  final forced = sl<SettingsController>().language.languageCode;
  final code = forced ?? PlatformDispatcher.instance.locale.languageCode;
  return code == 'en' ? 'en' : 'ru';
}

Future<Directory?> _resolveRuleSetCacheDir() async {
  try {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}${Platform.pathSeparator}rulesets');
  } catch (_) {
    return null;
  }
}

void _syncProviderRoutingPacks(
  SubscriptionController subscriptionController,
  SplitTunnelController splitTunnelController,
) {
  final splitBlock = subscriptionController.subscription?.splitTunnel;
  final packs = splitBlock?.toRoutingPacks() ?? const <RoutingPack>[];
  final refs = <String, LocalRuleSetRef>{
    for (final ref in subscriptionController.activeRuleSets)
      'provider:${ref.tag}': ref,
  };
  splitTunnelController.syncProviderState(
    providerPacks: packs,
    ruleSetRefs: refs,
    statuses: subscriptionController.ruleSetStatuses,
    suggestedMode: splitBlock?.defaultMode,
    suggestedRegion: splitBlock?.regionCode,
    suggestedBypassLocal: splitBlock?.bypassLocalNetwork,
    suggestedSplitDns: splitBlock?.splitDnsEnabled,
  );
}

Future<void> _handleNetworkHandover(
  NetworkSnapshot snapshot, {
  ProtocolType? targetProtocol,
  int? suggestedMtu,
}) async {
  if (sl.isRegistered<NetworkRoamingController>()) {
    unawaited(sl<NetworkRoamingController>().updateSnapshot(snapshot));
    if (!sl<NetworkRoamingController>().isSmartRoamingEnabled) return;
  }

  final hints = sl.isRegistered<SubscriptionController>()
      ? sl<SubscriptionController>().subscription?.networkHints
      : null;
  final matchedHint = hints?.findBestHint(snapshot);
  final effectiveProtocol = matchedHint?.recommendedProtocol ?? targetProtocol;
  final effectiveMtu = matchedHint?.mtu ?? suggestedMtu;

  final forceCellular = sl.isRegistered<NetworkRoamingController>() &&
      sl<NetworkRoamingController>().forceCellularStealth &&
      snapshot.kind.isCellular;
  // На сотовой сети UDP-подсказка не должна обходить принудительный TCP.
  final preferredProtocol = forceCellular && (effectiveProtocol?.isUdp ?? false)
      ? null
      : effectiveProtocol;

  if (sl.isRegistered<FailoverOrchestrator>()) {
    await sl<FailoverOrchestrator>().handleNetworkChange(
      preferredProtocol: preferredProtocol,
      forceTcp: forceCellular,
    );
  }

  if (sl.isRegistered<VpnConnectionService>()) {
    final service = sl<VpnConnectionService>();
    service.updateLatencyInterval(snapshot.suggestedLatencyInterval);
    final mtuChanged =
        effectiveMtu != null && effectiveMtu != service.currentTunMtu;
    if (effectiveMtu != null) service.setTunMtu(effectiveMtu);

    if (preferredProtocol != null &&
        preferredProtocol != service.currentNode?.protocol) {
      try {
        await service.switchProtocol(preferredProtocol);
      } catch (error) {
        if (kDebugMode) {
          debugPrint(
            '[NetworkHandover] protocol switch skipped: ${error.runtimeType}',
          );
        }
      }
    } else if (mtuChanged) {
      await service.applySplitRules();
    }
  }
}
