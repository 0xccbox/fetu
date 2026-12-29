import 'dart:async';
import 'dart:io';

import 'package:fetu/core/di/modules/app_reset_coordinator.dart';
import 'package:fetu/core/di/modules/auto_connect_coordinator.dart';
import 'package:fetu/core/di/modules/desktop_tray_coordinator.dart';
import 'package:fetu/core/di/modules/diagnostics_module.dart';
import 'package:fetu/core/di/modules/network_handover.dart';
import 'package:fetu/core/di/modules/probe_urls_resolver.dart';
import 'package:fetu/core/di/modules/protection_template_controller.dart';
import 'package:fetu/core/di/modules/servers_module.dart';
import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/core/di/modules/subscription_module.dart';
import 'package:fetu/core/di/modules/system_lockdown_controller.dart';
import 'package:fetu/core/di/modules/transports_module.dart';
import 'package:fetu/core/di/modules/tunnel_module.dart';
import 'package:fetu/core/di/provider_routing.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/network/device_identity.dart';
import 'package:fetu/core/network/http_connection_pool.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/biometric_auth_channel.dart';
import 'package:fetu/core/platform/desktop_shell_channel.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/core/platform/secure_storage_channel.dart';
import 'package:fetu/core/platform/vpn_channel_factory.dart';
import 'package:fetu/core/storage/data_disclosure_preferences.dart';
import 'package:fetu/core/storage/hive_storage.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/core/storage/pending_reset_marker.dart';
import 'package:fetu/core/storage/pending_reset_resume.dart';
import 'package:fetu/core/storage/secure_storage_setup.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/core/utils/app_version.dart';
import 'package:fetu/design_system/theme/theme_controller.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/services/network_change_watcher.dart';
import 'package:fetu/features/connection/services/tunnel_session_memory.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/physical_connectivity_probe.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';

import 'package:fetu/features/servers/services/network_probe_service.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/controllers/app_update_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/app_lock_service.dart';
import 'package:fetu/features/settings/services/app_update_checker.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/services/regional_pack_catalog.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/services/ruleset_cache_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

export 'package:fetu/core/di/sl.dart' show sl;

/// Инициализирует базовые зависимости приложения.
///
/// Вызывается один раз при запуске в [main()]. Это композиционный корень:
/// порядок регистрации важен, а сами группы зависимостей вынесены в
/// core/di/modules/ (туннель, подписки, серверы, диагностика).
Future<void> setupDependencies() async {
  // 1. Инициализируем журнал диагностики и локальное хранилище.
  sl.registerLazySingleton<CoreEventLog>(() => CoreEventLog.instance);
  final hiveStorage = HiveStorage();
  await hiveStorage.init();
  sl.registerLazySingleton<KeyValueStorage>(() => hiveStorage);
  // A68: если прошлый полный сброс прервался, дозавершаем его до чтения
  // пользовательских данных.
  final resetMarker = PendingResetMarker();
  try {
    await PendingResetResume.resumeIfNeeded(
      marker: resetMarker,
      clearLocalStorage: () async {
        await hiveStorage.clear();
        await hiveStorage.compact();
      },
      clearSecureStorage: () async {
        final secure = SerializedSecureStorage(
          fetuSecureStorage,
          platformReset: resetAndroidSecureStorage,
        );
        await secure.deleteAll();
      },
      clearRuleSetCache: () async {
        final dir = await _resolveRuleSetCacheDir();
        if (dir != null && await dir.exists()) {
          await for (final entity in dir.list(followLinks: false)) {
            await entity.delete(recursive: true);
          }
        }
      },
      disableAutostart: DesktopShellChannel.isDesktopPlatform
          ? () async {
              final shell = DesktopShellChannel();
              try {
                return await shell.setAutostartEnabled(false);
              } finally {
                shell.dispose();
              }
            }
          : null,
    );
  } on Object {
    CoreEventLog.instance.recordSubsystemIssue('app_reset_resume_failed');
  }
  final dataDisclosures = DataDisclosurePreferences(hiveStorage);
  await dataDisclosures.initialize();
  sl.registerSingleton<DataDisclosurePreferences>(dataDisclosures);

  // 1.5–6. Параллельная инициализация независимых контроллеров и хранилищ.
  final nodeProtocolPreferences = NodeProtocolPreferenceController(
    storage: sl<KeyValueStorage>(),
  );
  final themeController = ThemeController(sl<KeyValueStorage>());
  final secureStorage = SerializedSecureStorage(
    fetuSecureStorage,
    platformReset: resetAndroidSecureStorage,
  );
  sl.registerLazySingleton<SerializedSecureStorage>(() => secureStorage);
  final settingsController = SettingsController(
    service: SettingsService(storage: sl<KeyValueStorage>()),
    onKillSwitchApplied: (enabled) => sl.isRegistered<VpnConnectionService>()
        ? sl<VpnConnectionService>().setKillSwitchEnabled(enabled)
        : Future<void>.value(),
    onDnsApplied: (_) => sl.isRegistered<VpnConnectionService>()
        ? sl<VpnConnectionService>().applySplitRules()
        : Future<void>.value(),
    onIpv6Applied: (_) => sl.isRegistered<VpnConnectionService>()
        ? sl<VpnConnectionService>().applySplitRules()
        : Future<void>.value(),
    onStrictIsolationApplied: (settings) =>
        sl.isRegistered<StrictIsolationCoordinator>()
            ? sl<StrictIsolationCoordinator>().applySettings(settings)
            : Future<void>.value(),
    onAutoConnectUntrustedWifiChanged: (enabled) {
      if (sl.isRegistered<NetworkChangeWatcher>()) {
        sl<NetworkChangeWatcher>().setWatchWhenDisconnected(enabled);
      }
    },
    onCellularStealthChanged: (enabled) {
      if (!sl.isRegistered<NetworkRoamingController>() ||
          !sl.isRegistered<FailoverOrchestrator>()) {
        return;
      }
      final snapshot = sl<NetworkRoamingController>().currentSnapshot;
      if (snapshot.kind.isCellular) {
        unawaited(handleNetworkHandover(snapshot));
      }
    },
    killSwitchSupported: () => sl.isRegistered<VpnConnectionService>()
        ? sl<VpnConnectionService>().isKillSwitchSupported
        : true,
    subscriptionDnsProvider: () {
      final activeNode = sl.isRegistered<VpnConnectionService>()
          ? sl<VpnConnectionService>().routingNode
          : null;
      final providerDns =
          ProviderRouting.resolve(activeNode)?.subscription?.dns;
      if (providerDns != null) return providerDns;
      if (sl.isRegistered<SubscriptionController>()) {
        return sl<SubscriptionController>().subscription?.dns;
      }
      return null;
    },
  );
  final networkProbeService = NetworkProbeService(
    nativeCaptiveCheck: () => sl.isRegistered<VpnConnectionService>()
        ? sl<VpnConnectionService>().isUnderlyingCaptivePortal()
        : defaultVpnChannel().isUnderlyingCaptivePortal(),
    carrierIdentityProvider: () async {
      if (!sl.isRegistered<AndroidShellChannel>()) return null;
      return sl<AndroidShellChannel>().getNetworkIdentity();
    },
  );
  final networkMemory = NetworkProfileMemory(
    storage: sl<KeyValueStorage>(),
    probeService: networkProbeService,
  );

  sl.registerLazySingleton<NodeProtocolPreferenceController>(
    () => nodeProtocolPreferences,
  );
  sl.registerLazySingleton<HttpConnectionPool>(
    () => HttpConnectionPool.instance,
  );
  sl.registerLazySingleton<ThemeController>(() => themeController);
  sl.registerLazySingleton<SettingsController>(() => settingsController);
  sl.registerLazySingleton<NetworkProbeService>(() => networkProbeService);
  sl.registerLazySingleton<NetworkProfileMemory>(() => networkMemory);

  sl.registerLazySingleton<RuleSetCacheManager>(
    () => RuleSetCacheManager(
      storage: sl<KeyValueStorage>(),
      cacheDirProvider: _resolveRuleSetCacheDir,
    ),
  );
  sl.registerLazySingleton<PhysicalConnectivityProbe>(
    () => PhysicalConnectivityProbe(
      probePoint: (point, timeout) => sl.isRegistered<VpnConnectionService>()
          ? sl<VpnConnectionService>().probeTcpBypass(
              host: point.host,
              port: point.port,
              timeoutMs: timeout.inMilliseconds,
            )
          : defaultVpnChannel().probeTcpBypass(
              host: point.host,
              port: point.port,
              timeoutMs: timeout.inMilliseconds,
            ),
      // Состояние ОС читаем напрямую из канала: в VpnConnectionService уже
      // 500 строк — жёсткий потолок, а канал на Android тот же самый. В
      // mock-режиме состояние ОС придёт от настоящего канала — на логику
      // «тихой смерти» это не влияет: в mock-режиме нет живого туннеля.
      systemState: () => defaultVpnChannel().getPhysicalInternetState(),
      // Портал авторизации перехватывает любые соединения: ответ точки не
      // означает интернет, поэтому до точек спрашиваем ОС.
      captivePortal: () => sl.isRegistered<VpnConnectionService>()
          ? sl<VpnConnectionService>().isUnderlyingCaptivePortal()
          : defaultVpnChannel().isUnderlyingCaptivePortal(),
      providerPoints: resolveProviderProbePoints,
    ),
  );
  sl.registerLazySingleton<ProtocolHealthMonitor>(
    () => ProtocolHealthMonitor(
      probeUrlsProvider: resolveActiveHealthCheckUrls,
      heavyProbeUrlsProvider: resolveActiveHeavyCheckUrls,
      bypassTcpProbe: (node, port, timeout) =>
          sl.isRegistered<VpnConnectionService>()
              ? sl<VpnConnectionService>().probeTcpBypass(
                  host: node.address,
                  port: port,
                  timeoutMs: timeout.inMilliseconds,
                )
              : defaultVpnChannel().probeTcpBypass(
                  host: node.address,
                  port: port,
                  timeoutMs: timeout.inMilliseconds,
                ),
      // Канарейка 2-го слоя «жив ли интернет»: независимые сетевые точки →
      // состояние ОС Android → своя точка владельца подписки. Одна
      // заблокированная точка больше не выглядит как «интернета нет».
      referenceTcpProbe: (timeout) =>
          sl<PhysicalConnectivityProbe>().check(timeout: timeout),
    ),
  );
  sl.registerLazySingleton<FailoverOrchestrator>(
    () => FailoverOrchestrator(healthMonitor: sl<ProtocolHealthMonitor>()),
    dispose: (f) => f.dispose(),
  );

  sl.registerLazySingleton<DesktopShellChannel>(
    DesktopShellChannel.new,
    dispose: (s) => s.dispose(),
  );
  registerTransportModules();
  registerTunnelServices();

  final deviceLocale = PlatformDispatcher.instance.locale;
  final splitTunnelController = SplitTunnelController(
    storage: sl<KeyValueStorage>(),
    initialRegionCode: RegionalPackCatalog.detectRegionFromLocale(
      countryCode: deviceLocale.countryCode,
      languageCode: deviceLocale.languageCode,
    ),
    onRulesChanged: () => sl<VpnConnectionService>().applySplitRules(),
    isVpnActive: () =>
        sl.isRegistered<VpnConnectionService>() &&
        sl<VpnConnectionService>().currentState == ConnectionState.connected,
  );
  sl.registerLazySingleton<SplitTunnelController>(() => splitTunnelController);
  sl.registerLazySingleton<ProtectionTemplateController>(
    () => ProtectionTemplateController(
      settings: settingsController,
      splitTunnel: splitTunnelController,
      isTunnelActive: () =>
          sl.isRegistered<VpnConnectionService>() &&
          sl<VpnConnectionService>().currentState.isActive,
    ),
    dispose: (c) => c.dispose(),
  );

  await Future.wait<void>([
    _safeInit('appVersion', AppVersionResolver.initialize),
    _safeInit('nodeProtocolPreferences', nodeProtocolPreferences.initialize),
    _safeInit('themeController', themeController.initialize),
    _safeInit('settingsController', settingsController.initialize),
    _safeInit('networkMemory', networkMemory.initialize),
    _safeInit('splitTunnelController', splitTunnelController.initialize),
    _safeInit(
      'tunnelSessionMigration',
      () => TunnelSessionMemory.migrateLegacyPlaintext(
        legacy: hiveStorage,
        secure: secureStorage,
        compactLegacy: hiveStorage.compact,
      ),
    ),
  ]);

  // 7. Подписки и дополнительные провайдеры (modules/subscription_module).
  //    Чтение сохранённой подписки стартует в фоне: окно показывается сразу.
  registerSubscriptionServices(
    secureStorage: secureStorage,
    hiveStorage: hiveStorage,
    splitTunnelController: splitTunnelController,
  );

  // 7.5. Роуминг сетей, список серверов и наблюдатель сети.
  await registerServerServices();

  // 7.6. Статус системной блокировки Android (Always-on VPN) для настроек.
  if (!sl.isRegistered<SystemLockdownController>()) {
    sl.registerLazySingleton<SystemLockdownController>(
      SystemLockdownController.new,
      dispose: (c) => c.dispose(),
    );
  }

  // 7.7. Координатор режима «Строгая изоляция» (Lockdown, IP Pinning, готовность).
  if (!sl.isRegistered<StrictIsolationCoordinator>()) {
    final strictCoordinator = StrictIsolationCoordinator(
      settings: sl<SettingsController>(),
      vpnService: sl<VpnConnectionService>(),
      connection: sl<ConnectionController>(),
      failover: sl<FailoverOrchestrator>(),
      subscriptionNodeResolver: (node) {
        if (node == null) return null;
        final sub = ProviderRouting.resolve(node)?.subscription;
        if (sub == null) return null;
        for (final item in sub.nodes) {
          if (item.id == node.id) return item;
        }
        return null;
      },
    )..start();
    sl.registerSingleton<StrictIsolationCoordinator>(
      strictCoordinator,
      dispose: (c) => c.dispose(),
    );
  }

  // 7.8. Координатор автоподключения и ручная проверка обновлений.
  sl.registerLazySingleton<AutoConnectCoordinator>(
    () => AutoConnectCoordinator(
      connection: sl<ConnectionController>(),
      providers: sl<ProvidersController>(),
      servers: sl<ServerListController>(),
      protocolPreferences: sl<NodeProtocolPreferenceController>(),
      roaming: sl<NetworkRoamingController>(),
      settings: sl<SettingsController>(),
      canStart: () =>
          !PlatformCapabilities.current().isAndroid ||
          dataDisclosures.isAccepted(DataDisclosure.vpn),
    ),
  );
  sl.registerLazySingleton<AppUpdateController>(
    () => AppUpdateController(
      checker: AppUpdateChecker(storage: sl<KeyValueStorage>()),
      storage: sl<KeyValueStorage>(),
    ),
  );
  // 7.9. Блокировка приложения PIN-кодом: хеш — в защищённом хранилище.
  sl.registerLazySingleton<AppLockService>(
    () => AppLockService(
      secureStorage: sl<SerializedSecureStorage>(),
      settingsStorage: sl<KeyValueStorage>(),
    ),
  );
  final appLockController = AppLockController(
    service: sl<AppLockService>(),
    deviceAuth: BiometricAuthChannel(),
  );
  await appLockController.initialize();
  sl.registerSingleton<AppLockController>(
    appLockController,
    dispose: (controller) => controller.dispose(),
  );

  // 8. Диагностика (ФАЗА 10).
  registerDiagnosticsServices();

  // 8.5. Координатор полного сброса приложения до начального состояния.
  if (!sl.isRegistered<AppResetCoordinator>()) {
    sl.registerLazySingleton<AppResetCoordinator>(
      () => AppResetCoordinator(
        settings: sl<SettingsController>(),
        theme: sl<ThemeController>(),
        connection: sl.isRegistered<ConnectionController>()
            ? sl<ConnectionController>()
            : null,
        vpnService: sl.isRegistered<VpnConnectionService>()
            ? sl<VpnConnectionService>()
            : null,
        providers: sl.isRegistered<ProvidersController>()
            ? sl<ProvidersController>()
            : null,
        ruleSetCache: sl.isRegistered<RuleSetCacheManager>()
            ? sl<RuleSetCacheManager>()
            : null,
        secureStorage: sl.isRegistered<SerializedSecureStorage>()
            ? sl<SerializedSecureStorage>()
            : null,
        keyValueStorage:
            sl.isRegistered<KeyValueStorage>() ? sl<KeyValueStorage>() : null,
        dataDisclosures: sl.isRegistered<DataDisclosurePreferences>()
            ? sl<DataDisclosurePreferences>()
            : null,
        deviceIdentity:
            sl.isRegistered<DeviceIdentity>() ? sl<DeviceIdentity>() : null,
        protocolPreferences: sl.isRegistered<NodeProtocolPreferenceController>()
            ? sl<NodeProtocolPreferenceController>()
            : null,
        splitTunnel: sl.isRegistered<SplitTunnelController>()
            ? sl<SplitTunnelController>()
            : null,
        roaming: sl.isRegistered<NetworkRoamingController>()
            ? sl<NetworkRoamingController>()
            : null,
        servers: sl.isRegistered<ServerListController>()
            ? sl<ServerListController>()
            : null,
        diagnostics: sl.isRegistered<DiagnosticsController>()
            ? sl<DiagnosticsController>()
            : null,
        desktopShell: sl.isRegistered<DesktopShellChannel>()
            ? sl<DesktopShellChannel>()
            : null,
        appLock: sl.isRegistered<AppLockController>()
            ? sl<AppLockController>()
            : null,
        eventLog: CoreEventLog.instance,
        resetMarker: resetMarker,
      ),
      dispose: (c) => c.dispose(),
    );
  }

  // 9. Системный трей и действия оболочки для настольных ОС.
  if (DesktopShellChannel.isDesktopPlatform &&
      !sl.isRegistered<DesktopTrayCoordinator>()) {
    final tray = DesktopTrayCoordinator(
      shell: sl<DesktopShellChannel>(),
      vpn: sl<VpnConnectionService>(),
      connection: sl<ConnectionController>(),
      settings: sl<SettingsController>(),
      providers: sl<ProvidersController>(),
      servers: sl<ServerListController>(),
      protocolPreferences: sl<NodeProtocolPreferenceController>(),
    )..start();
    sl.registerSingleton<DesktopTrayCoordinator>(
      tray,
      dispose: (t) => t.dispose(),
    );
  }
}

Future<void> _safeInit(
  String component,
  Future<void> Function() initialize,
) async {
  try {
    await initialize();
  } on Object catch (error) {
    CoreEventLog.instance.recordInitFailure(component, error);
    if (kDebugMode) {
      debugPrint('[DI] $component init failed: ${error.runtimeType}');
    }
  }
}

Future<Directory?> _resolveRuleSetCacheDir() async {
  try {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}${Platform.pathSeparator}rulesets');
  } catch (_) {
    return null;
  }
}
