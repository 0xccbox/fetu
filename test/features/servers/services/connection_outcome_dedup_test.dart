import 'package:fetu/core/constants/protocol_constants.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/servers/models/node_reliability_stats.dart';
import 'package:fetu/features/servers/services/connection_outcome_recorder.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

/// Регрессия: фоновые переподключения не должны копить текущему серверу
/// бонус «успехов» (США набрало 181 успех против 5 у Латвии).
void main() {
  Future<NetworkProfileMemory> memory(String Function() fingerprint) async {
    final storage = TestStorage();
    await storage.init();
    return NetworkProfileMemory(
      storage: storage,
      fingerprintProvider: () async => fingerprint(),
    );
  }

  Future<int> successes(
    NetworkProfileMemory mem,
    String fingerprint,
    String nodeId,
    String address,
  ) async {
    final profile = await mem.getProfile(fingerprint: fingerprint);
    return profile
            ?.nodeReliability[NodeReliabilityStats.buildKey(nodeId, address)]
            ?.successCount ??
        0;
  }

  test('повторные успехи одного узла в окне 6 часов считаются один раз',
      () async {
    var now = DateTime(2026, 12, 26, 12);
    final mem = await memory(() => 'wifi:home');
    final recorder = ConnectionOutcomeRecorder(memory: mem, clock: () => now);

    for (var i = 0; i < 10; i++) {
      await recorder.recordSuccess(
        protocol: ProtocolType.hysteria2,
        nodeId: 'pool-us',
        nodeAddress: 'usa.example',
      );
      now = now.add(const Duration(minutes: 1));
    }

    expect(await successes(mem, 'wifi:home', 'pool-us', 'usa.example'), 1);
  });

  test('после окна дедупликации успех снова засчитывается', () async {
    var now = DateTime(2026, 12, 26, 12);
    final mem = await memory(() => 'wifi:home');
    final recorder = ConnectionOutcomeRecorder(memory: mem, clock: () => now);

    await recorder.recordSuccess(
      protocol: ProtocolType.hysteria2,
      nodeId: 'pool-us',
      nodeAddress: 'usa.example',
    );
    now = now.add(ProtocolConstants.nodeSuccessDedupWindow);
    await recorder.recordSuccess(
      protocol: ProtocolType.hysteria2,
      nodeId: 'pool-us',
      nodeAddress: 'usa.example',
    );

    expect(await successes(mem, 'wifi:home', 'pool-us', 'usa.example'), 2);
  });

  test('успех после сбоя засчитывается сразу и снимает серию сбоев', () async {
    final now = DateTime(2026, 12, 26, 12);
    final mem = await memory(() => 'wifi:home');
    final recorder = ConnectionOutcomeRecorder(memory: mem, clock: () => now);

    await recorder.recordSuccess(
      protocol: ProtocolType.anytls,
      nodeId: 'pool-lv',
      nodeAddress: 'riga.example',
    );
    await recorder.recordFailure(
      nodeId: 'pool-lv',
      nodeAddress: 'riga.example',
      protocol: ProtocolType.anytls,
    );
    await recorder.recordSuccess(
      protocol: ProtocolType.anytls,
      nodeId: 'pool-lv',
      nodeAddress: 'riga.example',
    );

    final profile = await mem.getProfile(fingerprint: 'wifi:home');
    final stats = profile?.nodeReliability[
        NodeReliabilityStats.buildKey('pool-lv', 'riga.example')];
    expect(stats?.successCount, 2);
    expect(stats?.consecutiveFailures, 0);
  });

  test('успех в другой сети считается отдельно', () async {
    final now = DateTime(2026, 12, 26, 12);
    var fingerprint = 'wifi:home';
    final mem = await memory(() => fingerprint);
    final recorder = ConnectionOutcomeRecorder(memory: mem, clock: () => now);

    await recorder.recordSuccess(
      protocol: ProtocolType.hysteria2,
      nodeId: 'pool-lv',
      nodeAddress: 'riga.example',
    );
    fingerprint = 'cell:mobile';
    await recorder.recordSuccess(
      protocol: ProtocolType.hysteria2,
      nodeId: 'pool-lv',
      nodeAddress: 'riga.example',
    );

    expect(await successes(mem, 'wifi:home', 'pool-lv', 'riga.example'), 1);
    expect(await successes(mem, 'cell:mobile', 'pool-lv', 'riga.example'), 1);
  });

  test('разные адреса одного id не делят окно дедупликации', () async {
    final now = DateTime(2026, 12, 26, 12);
    final mem = await memory(() => 'wifi:home');
    final recorder = ConnectionOutcomeRecorder(memory: mem, clock: () => now);

    await recorder.recordSuccess(
      protocol: ProtocolType.hysteria2,
      nodeId: 'pool-lv',
      nodeAddress: 'moscow.example',
    );
    await recorder.recordSuccess(
      protocol: ProtocolType.hysteria2,
      nodeId: 'pool-lv',
      nodeAddress: 'moscow2.example',
    );

    expect(await successes(mem, 'wifi:home', 'pool-lv', 'moscow.example'), 1);
    expect(await successes(mem, 'wifi:home', 'pool-lv', 'moscow2.example'), 1);
  });
}
