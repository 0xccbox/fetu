import 'package:fetu/core/di/modules/protection_template_controller.dart';
import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/core/network/http_connection_pool.dart';
import 'package:fetu/core/platform/vpn_channel_factory.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/design_system/theme/theme_controller.dart';
import 'package:fetu/design_system/typography/app_typography.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/services/exit_ip_probe.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_health_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/servers/services/smart_select_api_client.dart';
import 'package:fetu/features/servers/services/tls_hello_probe.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/services/isolation_policy_resolver.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:get_it/get_it.dart';

import 'test_storage.dart';

final GetIt sl = GetIt.instance;

/// Настраивает зависимости для тестового окружения.
///
/// Использует mock-реализации (TestStorage вместо HiveStorage)
/// для избежания зависимостей от нативных плагинов.
Future<void> setupTestDependencies({
  SubscriptionFetcher? fetcher,
  TcpPingProbe? tcpProbe,
  TlsHelloProbe? tlsProbe,
  SmartSelectApiHandler? smartSelectHandler,
}) async {
  // Виджет-тесты мокируют MethodChannel: на Windows-хосте не должен
  // подниматься настоящий адаптер sing-box.exe.
  forceMethodChannelForTests = true;
  AppTypography.useSystemFonts = true;

  // 1. Используем in-memory storage для тестов
  final testStorage = TestStorage();
  await testStorage.init();
  sl.registerLazySingleton<KeyValueStorage>(() => testStorage);

  final nodeProtocolPreferences = NodeProtocolPreferenceController(
    storage: testStorage,
  );
  await nodeProtocolPreferences.initialize();
  sl.registerLazySingleton<NodeProtocolPreferenceController>(
    () => nodeProtocolPreferences,
  );

  // 2. Регистрируем HTTP Connection Pool
  sl.registerLazySingleton<HttpConnectionPool>(
    () => HttpConnectionPool.instance,
  );

  // 3. Регистрируем контроллер темы
  final themeController = ThemeController(sl<KeyValueStorage>());
  await themeController.initialize();
  sl.registerLazySingleton<ThemeController>(() => themeController);

  // 4. Регистрируем контроллер настроек (ФАЗА 10): режим интерфейса в TestStorage.
  final settingsController = SettingsController(
    service: SettingsService(storage: sl<KeyValueStorage>()),
    onKillSwitchApplied: (enabled) => sl.isRegistered<VpnConnectionService>()
        ? sl<VpnConnectionService>().setKillSwitchEnabled(enabled)
        : Future<void>.value(),
    onStrictIsolationApplied: (settings) =>
        sl.isRegistered<StrictIsolationCoordinator>()
            ? sl<StrictIsolationCoordinator>().applySettings(settings)
            : Future<void>.value(),
  );
  await settingsController.initialize();
  sl.registerLazySingleton<SettingsController>(() => settingsController);

  // 5. Регистрируем failover и VPN connection service.
  sl.registerLazySingleton<FailoverOrchestrator>(
    () => FailoverOrchestrator(
      healthMonitor: ProtocolHealthMonitor(
        healthProbe: (_) async => true,
        canaryProbe: (_, __) async => true,
      ),
    ),
  );
  sl.registerLazySingleton<VpnConnectionService>(
    () => VpnConnectionService(
      splitRulesProvider: () => sl<SplitTunnelController>().activeRules,
      ruleSetsProvider: () => sl<SubscriptionController>().activeRuleSets,
      killSwitchEnabled: () =>
          sl<SettingsController>().effectiveKillSwitchEnabled,
    ),
  );
  sl.registerLazySingleton<ConnectionController>(
    () => ConnectionController(sl<VpnConnectionService>()),
  );
  sl.registerLazySingleton<StrictIsolationCoordinator>(
    () => StrictIsolationCoordinator(
      settings: settingsController,
      vpnService: sl<VpnConnectionService>(),
      connection: sl<ConnectionController>(),
      failover: sl<FailoverOrchestrator>(),
      exitProbe: ExitIpProbe(traceFetcher: (_, __) async => null),
    )..start(),
    dispose: (c) => c.dispose(),
  );

  // 6. Регистрируем контроллер Split Tunneling (test-хранилище).
  final splitTunnelController = SplitTunnelController(
    storage: testStorage,
    onRulesChanged: () => sl<VpnConnectionService>().applySplitRules(),
  );
  await splitTunnelController.initialize();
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

  // 7. Регистрируем контроллер подписок (test-хранилище, без сети).
  final subscriptionController = SubscriptionController(
    storage: testStorage,
    fetcher: fetcher ?? ((_) async => ''),
  );
  await subscriptionController.initialize();
  sl.registerLazySingleton<SubscriptionController>(
    () => subscriptionController,
  );
  sl.registerLazySingleton<ProvidersController>(
    () => ProvidersController(
      primary: subscriptionController,
      storage: testStorage,
      createExtra: (key) => SubscriptionController(
        storage: testStorage,
        fetcher: fetcher ?? ((_) async => ''),
        storageKey: key,
      ),
    ),
  );

  // 7.5. Регистрируем фичу серверов без реальных сокетов в тестах.
  final pingService = PingService(
    tcpProbe:
        tcpProbe ?? (_, __, ___) async => const Duration(milliseconds: 28),
    realDelayProbe: (_, __) async => const Duration(milliseconds: 42),
  );
  final networkMemory = NetworkProfileMemory(
    storage: testStorage,
    fingerprintProvider: () async => 'test:default',
  );
  final roamingController = NetworkRoamingController(memory: networkMemory);
  final scorer = SmartNodeScorer(
    pingService: pingService,
    networkMemory: networkMemory,
    // Умный выбор без бэкенда: по умолчанию провайдер молчит, работает
    // локальный скоринг; тесты подменяют обработчик.
    apiClient: SmartSelectApiClient(
      handler: smartSelectHandler ?? (_) async => null,
    ),
  );
  final serverListController = ServerListController(
    pingService: pingService,
    scorer: scorer,
    networkMemory: networkMemory,
    roamingController: roamingController,
    subscriptionProvider: () => sl<SubscriptionController>().subscription,
    allSubscriptionsProvider: () => sl.isRegistered<ProvidersController>()
        ? <Subscription>[
            for (final c in sl<ProvidersController>().all)
              if (c.subscription != null && !c.isExpired) c.subscription!,
          ]
        : const <Subscription>[],
  )..syncWithSubscription(subscriptionController.subscription);
  subscriptionController.addListener(
    () => serverListController.syncWithSubscription(
      subscriptionController.subscription,
    ),
  );
  sl.registerLazySingleton<PingService>(() => pingService);
  sl.registerLazySingleton<NetworkProfileMemory>(() => networkMemory);
  sl.registerLazySingleton<SmartNodeScorer>(() => scorer);
  sl.registerLazySingleton<ServerListController>(() => serverListController);
  sl.registerLazySingleton<ServerHealthController>(
    () => ServerHealthController(
      pingService: pingService,
      tlsProbe: tlsProbe ??
          (host, port, sni, timeout) async => tcpProbe == null
              ? const Duration(milliseconds: 28)
              : tcpProbe(host, port, timeout),
    ),
  );
  sl.registerLazySingleton<NetworkRoamingController>(() => roamingController);

  // 8. Регистрируем контроллер диагностики (ФАЗА 10): зонд без сети.
  sl.registerLazySingleton<DiagnosticsController>(
    () => DiagnosticsController(
      builder: DiagnosticReportBuilder(
        snapshotProvider: () => DiagnosticSnapshot(
          tunnelMode: 'mock',
          connectionState: sl<ConnectionController>().state,
          protocol: sl<ConnectionController>().currentNode?.protocol,
          metrics: sl<ConnectionController>().state.isActive
              ? sl<ConnectionController>().metrics
              : null,
          activeSplitRules: IsolationPolicyResolver.effectiveActiveRules(
            sl<SplitTunnelController>().rules,
            strictIsolation: sl<SettingsController>().strictIsolationEnabled,
          ).length,
          totalSplitRules: sl<SplitTunnelController>().rules.length,
          routingMode: IsolationPolicyResolver.effectiveMode(
            sl<SplitTunnelController>().mode,
            strictIsolation: sl<SettingsController>().strictIsolationEnabled,
          ),
          connectionError: sl<ConnectionController>().errorCode,
          networkKind: sl<NetworkRoamingController>().currentSnapshot.kind,
          hasCaptivePortal:
              sl<NetworkRoamingController>().currentSnapshot.isCaptivePortal,
          providerName: sl<SubscriptionController>().subscription?.name,
          subscriptionExpiresAt:
              sl<SubscriptionController>().subscription?.expireAt,
          subscriptionNodeCount:
              sl<SubscriptionController>().subscription?.nodes.length,
        ),
      ),
      probe: RealDelayProbe(
        probeImpl: (_, __) async => const Duration(milliseconds: 42),
      ),
      isTunnelActive: () => sl<ConnectionController>().state.isActive,
      snapshotDependencies: [
        sl<ConnectionController>(),
        sl<SettingsController>(),
        sl<SplitTunnelController>(),
        sl<NetworkRoamingController>(),
      ],
    )..refresh(),
  );
}
