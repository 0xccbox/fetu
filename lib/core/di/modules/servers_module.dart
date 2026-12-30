import 'dart:async';
import 'dart:io' show Platform;

import 'package:fetu/core/di/modules/auto_connect_coordinator.dart';
import 'package:fetu/core/di/modules/captive_portal_coordinator.dart';
import 'package:fetu/core/di/modules/network_handover.dart';
import 'package:fetu/core/di/modules/probe_urls_resolver.dart';
import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/core/platform/vpn_channel_factory.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/services/network_change_watcher.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_health_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/services/last_server_memory.dart';
import 'package:fetu/features/servers/services/network_probe_service.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/subscription.dart';

/// Регистрирует фичу серверов и сети: роуминг, пинг, умный выбор,
/// список серверов и наблюдатель смены сети.
///
/// Требует уже зарегистрированных [SubscriptionController],
/// [NetworkProfileMemory] и [KeyValueStorage].
Future<void> registerServerServices() async {
  final subscriptionController = sl<SubscriptionController>();

  // 7.5–7.7. Роуминг сетей и память последнего сервера инициализируются параллельно.
  final roamingController = NetworkRoamingController(
    memory: sl<NetworkProfileMemory>(),
    cellularStealthOnly: () => sl.isRegistered<SettingsController>()
        ? sl<SettingsController>().cellularStealthOnly
        : true,
  );
  final lastServerMemory = LastServerMemory(storage: sl<KeyValueStorage>());
  await Future.wait<void>([
    () async {
      try {
        await roamingController.initialize();
      } on Object catch (e) {
        CoreEventLog.instance.recordInitFailure('networkRoaming', e);
      }
    }(),
    () async {
      try {
        await lastServerMemory.initialize();
      } on Object catch (e) {
        CoreEventLog.instance.recordInitFailure('lastServerMemory', e);
      }
    }(),
  ]);
  if (sl.isRegistered<VpnConnectionService>()) {
    final initialMtu = roamingController.effectiveCurrentMtu;
    if (initialMtu != null) {
      sl<VpnConnectionService>().setTunMtu(initialMtu);
    }
  }
  sl.registerLazySingleton<NetworkRoamingController>(() => roamingController);
  sl.registerSingleton<LastServerMemory>(lastServerMemory);
  sl.registerLazySingleton<PingService>(
    () => PingService(
      probeUrlsProvider: resolveActiveHealthCheckUrls,
      bypassTcpProbe: (host, port, timeout) =>
          sl.isRegistered<VpnConnectionService>()
              ? sl<VpnConnectionService>().probeTcpBypass(
                  host: host,
                  port: port,
                  timeoutMs: timeout.inMilliseconds,
                )
              : defaultVpnChannel().probeTcpBypass(
                  host: host,
                  port: port,
                  timeoutMs: timeout.inMilliseconds,
                ),
      isTunnelActive: () =>
          sl.isRegistered<VpnConnectionService>() &&
          (sl<VpnConnectionService>().currentState ==
                  ConnectionState.connected ||
              sl<VpnConnectionService>().currentState ==
                  ConnectionState.connecting),
    ),
  );
  sl.registerLazySingleton<ServerHealthController>(
    () => ServerHealthController(
      pingService: sl<PingService>(),
      bypassTcpProbe: (host, port, timeout) =>
          sl.isRegistered<VpnConnectionService>()
              ? sl<VpnConnectionService>().probeTcpBypass(
                  host: host,
                  port: port,
                  timeoutMs: timeout.inMilliseconds,
                )
              : defaultVpnChannel().probeTcpBypass(
                  host: host,
                  port: port,
                  timeoutMs: timeout.inMilliseconds,
                ),
      bypassTlsProbe: (host, port, sni, timeout) =>
          defaultVpnChannel().probeTlsBypass(
        host: host,
        port: port,
        sni: sni,
        timeoutMs: timeout.inMilliseconds,
      ),
      isTunnelActive: () =>
          sl.isRegistered<VpnConnectionService>() &&
          (sl<VpnConnectionService>().currentState ==
                  ConnectionState.connected ||
              sl<VpnConnectionService>().currentState ==
                  ConnectionState.connecting),
    ),
  );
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
    onNodeOutcome: ({
      required nodeId,
      required nodeAddress,
      required reachable,
    }) {
      if (sl.isRegistered<ServerHealthController>()) {
        sl<ServerHealthController>().recordNodeOutcome(
          nodeId: nodeId,
          nodeAddress: nodeAddress,
          reachable: reachable,
        );
      }
    },
    allSubscriptionsProvider: () => sl.isRegistered<ProvidersController>()
        ? <Subscription>[
            for (final c in sl<ProvidersController>().all)
              if (c.subscription != null && !c.isExpired) c.subscription!,
          ]
        : const <Subscription>[],
  )..syncWithSubscription(subscriptionController.subscription);
  void syncHealthNodes() {
    if (!sl.isRegistered<ServerHealthController>() ||
        !sl.isRegistered<ProvidersController>()) {
      return;
    }
    final health = sl<ServerHealthController>();
    final activeKeys = <String>{};
    for (final provider in sl<ProvidersController>().all) {
      if (!provider.isExpired && provider.nodes.isNotEmpty) {
        activeKeys.add(provider.storageKey);
        health.registerNodes(provider.storageKey, provider.nodes);
      }
    }
    health.retainOwners(activeKeys);
  }

  syncHealthNodes();
  if (sl.isRegistered<ProvidersController>()) {
    sl<ProvidersController>().addListener(() {
      syncHealthNodes();
      serverListController.syncWithSubscription();
    });
  } else {
    subscriptionController.addListener(
      () => serverListController.syncWithSubscription(
        subscriptionController.subscription,
      ),
    );
  }
  sl.registerLazySingleton<ServerListController>(() => serverListController);

  final networkWatcher = NetworkChangeWatcher(
    probeService: sl.isRegistered<NetworkProbeService>()
        ? sl<NetworkProbeService>()
        : null,
    networkMemory: sl<NetworkProfileMemory>(),
    physicalNetworkStream: Platform.isAndroid &&
            PlatformCapabilities.current().supportsVpnMethodChannel
        ? defaultVpnChannel().physicalNetworkStream
        : null,
    physicalCaptiveCheck: Platform.isAndroid
        ? defaultVpnChannel().isUnderlyingCaptivePortal
        : null,
  );
  networkWatcher.bindHandoverHandler(handleNetworkHandover);
  networkWatcher.bindLifecycleCallbacks(
    onNetworkLost: () {
      if (sl.isRegistered<FailoverOrchestrator>()) {
        sl<FailoverOrchestrator>().onNetworkLost();
      }
      unawaited(
        roamingController.updateSnapshot(NetworkSnapshot.disconnected()),
      );
    },
    onNetworkRestored: () {
      if (sl.isRegistered<FailoverOrchestrator>()) {
        sl<FailoverOrchestrator>().onNetworkRestored();
      }
      if (sl.isRegistered<StrictIsolationCoordinator>() &&
          sl<StrictIsolationCoordinator>().isEnabled) {
        unawaited(sl<StrictIsolationCoordinator>().verifyExitIp());
      }
    },
    onCaptiveDetected: (snapshot) {
      unawaited(roamingController.updateSnapshot(snapshot));
      if (sl.isRegistered<CaptivePortalCoordinator>()) {
        unawaited(sl<CaptivePortalCoordinator>().onCaptiveDetected(snapshot));
      }
    },
    onCaptiveCleared: () {
      if (sl.isRegistered<CaptivePortalCoordinator>()) {
        unawaited(sl<CaptivePortalCoordinator>().onCaptiveCleared());
      }
    },
    onUntrustedWifiCandidate: (snapshot) {
      if (sl.isRegistered<AutoConnectCoordinator>()) {
        unawaited(
          sl<AutoConnectCoordinator>().onUntrustedWifiDetected(snapshot),
        );
      }
    },
  );
  if (sl.isRegistered<SettingsController>()) {
    networkWatcher.setWatchWhenDisconnected(
      sl<SettingsController>().autoConnectUntrustedWifi,
    );
  }
  networkWatcher.start();
  sl.registerLazySingleton<NetworkChangeWatcher>(() => networkWatcher);
}
