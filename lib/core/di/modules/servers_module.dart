import 'dart:async';

import 'package:fetu/core/di/modules/captive_portal_coordinator.dart';
import 'package:fetu/core/di/modules/network_handover.dart';
import 'package:fetu/core/di/modules/probe_urls_resolver.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/features/connection/services/network_change_watcher.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/services/last_server_memory.dart';
import 'package:fetu/features/servers/services/network_probe_service.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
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
    storage: sl<KeyValueStorage>(),
  );
  final lastServerMemory = LastServerMemory(storage: sl<KeyValueStorage>());
  await Future.wait<void>([
    () async {
      try {
        await roamingController.initialize();
      } catch (_) {}
    }(),
    lastServerMemory.initialize(),
  ]);
  sl.registerLazySingleton<NetworkRoamingController>(() => roamingController);
  sl.registerLazySingleton<PingService>(
    () => PingService(probeUrlsProvider: resolveActiveHealthCheckUrls),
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
    allSubscriptionsProvider: () => sl.isRegistered<ProvidersController>()
        ? <Subscription>[
            for (final c in sl<ProvidersController>().all)
              if (c.subscription != null && !c.isExpired) c.subscription!,
          ]
        : const <Subscription>[],
  )..syncWithSubscription(subscriptionController.subscription);
  if (sl.isRegistered<ProvidersController>()) {
    sl<ProvidersController>().addListener(
      () => serverListController.syncWithSubscription(),
    );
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
  );
  networkWatcher.start();
  sl.registerLazySingleton<NetworkChangeWatcher>(() => networkWatcher);
}
