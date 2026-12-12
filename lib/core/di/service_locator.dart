import 'dart:async';
import 'dart:io';

import 'package:fetu/core/di/modules/auto_connect_coordinator.dart';
import 'package:fetu/core/di/modules/desktop_tray_coordinator.dart';
import 'package:fetu/core/di/modules/diagnostics_module.dart';
import 'package:fetu/core/di/modules/probe_urls_resolver.dart';
import 'package:fetu/core/di/modules/servers_module.dart';
import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/core/di/modules/subscription_module.dart';
import 'package:fetu/core/di/modules/system_lockdown_controller.dart';
import 'package:fetu/core/di/modules/tunnel_module.dart';
import 'package:fetu/core/di/provider_routing.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/network/http_connection_pool.dart';
import 'package:fetu/core/platform/desktop_shell_channel.dart';
import 'package:fetu/core/platform/service/service_vpn_channel.dart';
import 'package:fetu/core/platform/vpn_channel_factory.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/core/storage/data_disclosure_preferences.dart';
import 'package:fetu/core/storage/hive_storage.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/core/utils/app_version.dart';
import 'package:fetu/design_system/theme/theme_controller.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/tunnel_core.dart';
import 'package:fetu/features/connection/services/network_change_watcher.dart';
import 'package:fetu/features/connection/services/tunnel_core_selector.dart';
import 'package:fetu/features/connection/services/tunnel_session_memory.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/physical_connectivity_probe.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/services/network_probe_service.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/settings/controllers/app_update_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/services/ruleset_cache_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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
  final dataDisclosures = DataDisclosurePreferences(hiveStorage);
  await dataDisclosures.initialize();
  sl.registerSingleton<DataDisclosurePreferences>(dataDisclosures);

  // 1.5–6. Параллельная инициализация независимых контроллеров и хранилищ.
  final nodeProtocolPreferences = NodeProtocolPreferenceController(
    storage: sl<KeyValueStorage>(),
  );
  final themeController = ThemeController(sl<KeyValueStorage>());
  final secureStorage = SerializedSecureStorage(
    const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
    ),
  );
  sl.registerLazySingleton<SerializedSecureStorage>(() => secureStorage);
  final settingsController = SettingsController(
    service: SettingsService(storage: sl<KeyValueStorage>()),
    checkTunnelCoreAvailability: () async {
      if (!TunnelCore.isSupportedPlatform) return false;
      if (TunnelCore.isShoesDesktopPlatform) {
        final channel = defaultVpnChannel();
        return channel is ServiceVpnChannel && await channel.isShoesAvailable();
      }
      return VpnMethodChannel.isTunnelCoreAvailable(TunnelCore.shoes.name);
    },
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
  registerTunnelServices();

  final splitTunnelController = SplitTunnelController(
    storage: sl<KeyValueStorage>(),
    corePinnedByUser: () => TunnelCoreSelector.pinsShoes,
    initialRegionCode: PlatformDispatcher.instance.locale.countryCode,
    onRulesChanged: () => sl<VpnConnectionService>().applySplitRules(),
  );
  sl.registerLazySingleton<SplitTunnelController>(() => splitTunnelController);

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
  await registerSubscriptionServices(
    secureStorage: secureStorage,
    hiveStorage: hiveStorage,
    splitTunnelController: splitTunnelController,
  );

  // 7.5. Роуминг сетей, список серверов и наблюдатель сети.
  await registerServerServices();

  // 7.6. Статус системной блокировки Android (Always-on VPN) для настроек.
  if (!sl.isRegistered<SystemLockdownController>()) {
    sl.registerLazySingleton<SystemLockdownController>(
      () => SystemLockdownController(
        // Конфликт с правилами «приложение напрямую»: OS-фильтры мимо VPN
        // применяет только ядро shoes, у sing-box они живут внутри туннеля.
        appBypassConflict: () {
          if (!sl.isRegistered<SplitTunnelController>() ||
              !sl.isRegistered<SettingsController>()) {
            return false;
          }
          final hasDirectAppRule = sl<SplitTunnelController>().appRules.any(
                (rule) => rule.enabled && rule.action == RuleAction.direct,
              );
          final core = sl<SettingsController>().effectiveTunnelCore;
          return hasDirectAppRule &&
              core == TunnelCore.shoes &&
              core.capabilities.supportsPerAppRules;
        },
      ),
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
          !Platform.isAndroid || dataDisclosures.isAccepted(DataDisclosure.vpn),
    ),
  );
  sl.registerLazySingleton<AppUpdateController>(AppUpdateController.new);

  // 8. Диагностика (ФАЗА 10).
  registerDiagnosticsServices();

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
