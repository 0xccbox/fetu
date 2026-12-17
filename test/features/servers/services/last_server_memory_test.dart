import 'package:fetu/core/constants/server_constants.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/services/last_server_memory.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';

class _MemoryStorage implements KeyValueStorage {
  final Map<String, String> data = {};

  @override
  Future<void> write({required String key, required String value}) async =>
      data[key] = value;

  @override
  Future<String?> read({required String key}) async => data[key];

  @override
  Future<void> delete({required String key}) async => data.remove(key);
}

void main() {
  test('Старт: сначала первый сервер, затем последний запущенный', () async {
    final storage = _MemoryStorage();
    final memory = LastServerMemory(storage: storage);
    await memory.initialize();
    final subscription = await SubscriptionParser.parse(
      asJson(
        minimalSubscription(
          nodes: [
            {...validNode(id: 'auto'), 'name': 'Autopilot'},
            {...validNode(id: 'de'), 'name': 'Germany'},
          ],
        ),
      ),
    );
    final ping = PingService(
      tcpProbe: (_, __, ___) async => const Duration(milliseconds: 20),
      realDelayProbe: (_, __) async => null,
    );
    final controller = ServerListController(
      pingService: ping,
      scorer: SmartNodeScorer(
        pingService: ping,
        networkMemory:
            NetworkProfileMemory(fingerprintProvider: () async => 'test'),
      ),
      lastServerMemory: memory,
    );
    addTearDown(controller.dispose);

    expect(controller.defaultNode(null), isNull);
    expect(controller.defaultNode(subscription)!.id, 'auto');

    await controller.rememberServer(subscription.nodes[1]);
    expect(controller.defaultNode(subscription)!.id, 'de');

    // После перезапуска выбор восстанавливается из хранилища.
    final restored = LastServerMemory(storage: storage);
    await restored.initialize();
    expect(restored.nodeId, 'de');
  });

  test('clearIfNodeIn очищает только совпавший последний узел', () async {
    final storage = _MemoryStorage();
    final memory = LastServerMemory(storage: storage);
    await memory.initialize();
    await memory.save('node-a');

    await memory.clearIfNodeIn({'node-b'});
    expect(memory.nodeId, 'node-a');

    await memory.clearIfNodeIn({'node-a'});
    expect(memory.nodeId, isNull);
    expect(
      await storage.read(key: ServerConstants.lastServerStorageKey),
      isNull,
    );
  });
}
