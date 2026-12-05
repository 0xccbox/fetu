import 'package:fetu/core/di/modules/network_handover.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/features/connection/services/network_change_watcher.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/services/last_server_memory.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';

/// Регистрирует фичу серверов и сети: роуминг, пинг, умный выбор,
/// список серверов и наблюдатель смены сети.
///
/// Требует уже зарегистрированных [SubscriptionController],
/// [NetworkProfileMemory] и [KeyValueStorage].
Future<void> registerServerServices() async {
  final subscriptionController = sl<SubscriptionController>();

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
  networkWatcher.bindHandoverHandler(handleNetworkHandover);
  networkWatcher.start();
  sl.registerLazySingleton<NetworkChangeWatcher>(() => networkWatcher);
}
