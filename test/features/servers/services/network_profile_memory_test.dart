import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/servers/models/node_reliability_stats.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

ServerNode _channelNode(ProtocolType protocol, Map<String, dynamic> config) =>
    ServerNode(
      id: protocol.name,
      name: protocol.name,
      countryCode: 'DE',
      address: 'vpn.example',
      protocol: protocol,
      config: config,
    );

void main() {
  test('на сотовой без профиля выбирает TCP-канал по конфигу профиля',
      () async {
    final memory = NetworkProfileMemory(
      fingerprintProvider: () async => 'cell:lte',
    );
    final snapshot = NetworkSnapshot(
      kind: NetworkKind.cellular,
      fingerprint: 'cell:lte',
      timestamp: DateTime.now(),
    );
    final nodes = [
      _channelNode(
        ProtocolType.trusttunnel,
        const {'port': 443, 'quic': true},
      ),
      _channelNode(
        ProtocolType.masque,
        const {'port': 443, 'profile': 'standard', 'vhttp': 'h3'},
      ),
      _channelNode(ProtocolType.vlessReality, const {'port': 443}),
    ];
    final selected = await memory.selectBestProtocol(
      const [
        ProtocolType.trusttunnel,
        ProtocolType.masque,
        ProtocolType.vlessReality,
      ],
      channelNodes: nodes,
      fingerprint: 'cell:lte',
      snapshot: snapshot,
    );
    expect(selected, ProtocolType.vlessReality);
  });

  test('forgetRelayIds очищает ссылку на удалённый релей, сохраняя профиль',
      () async {
    final storage = TestStorage();
    final memory = NetworkProfileMemory(storage: storage);
    await memory.initialize();
    await memory.recordSuccess(
      protocol: ProtocolType.vlessReality,
      relayId: 'relay-old',
      fingerprint: 'wifi:home',
    );

    await memory.forgetRelayIds({'relay-other'});
    expect(
      (await memory.getProfile(fingerprint: 'wifi:home'))?.preferredRelayId,
      'relay-old',
    );

    await memory.forgetRelayIds({'relay-old'});
    final profile = await memory.getProfile(fingerprint: 'wifi:home');
    expect(profile?.preferredRelayId, isNull);
    expect(profile?.preferredProtocol, ProtocolType.vlessReality);

    final restored = NetworkProfileMemory(storage: storage);
    await restored.initialize();
    expect(
      (await restored.getProfile(fingerprint: 'wifi:home'))?.preferredRelayId,
      isNull,
    );
  });

  test('история надёжности узла переживает перезапуск и сбрасывается успехом',
      () async {
    final storage = TestStorage();
    final memory = NetworkProfileMemory(
      storage: storage,
      fingerprintProvider: () async => 'wifi:home',
    );
    final key = NodeReliabilityStats.buildKey('lv-1', 'lv.example');
    await memory.recordNodeFailure(nodeId: 'lv-1', nodeAddress: 'lv.example');
    await memory.recordNodeFailure(nodeId: 'lv-1', nodeAddress: 'lv.example');

    var profile = await memory.getProfile();
    expect(profile?.nodeReliability[key]?.consecutiveFailures, 2);

    final restored = NetworkProfileMemory(
      storage: storage,
      fingerprintProvider: () async => 'wifi:home',
    );
    profile = await restored.getProfile();
    expect(profile?.nodeReliability[key]?.failureCount, 2);

    await restored.recordNodeSuccess(
      nodeId: 'lv-1',
      nodeAddress: 'lv.example',
    );
    profile = await restored.getProfile();
    expect(profile?.nodeReliability[key]?.successCount, 1);
    expect(profile?.nodeReliability[key]?.consecutiveFailures, 0);
  });

  test('forgetRelayIds удаляет историю узла, сохраняя протоколы и соседей',
      () async {
    final storage = TestStorage();
    final memory = NetworkProfileMemory(
      storage: storage,
      fingerprintProvider: () async => 'wifi:home',
    );
    await memory.recordSuccess(protocol: ProtocolType.vlessReality);
    await memory.recordNodeFailure(nodeId: 'lv-1', nodeAddress: 'lv.example');
    await memory.recordNodeFailure(
      nodeId: 'nl-1',
      nodeAddress: 'nl.example',
    );

    await memory.forgetRelayIds({'lv-1'});

    final profile = await memory.getProfile();
    expect(
      profile?.nodeReliability[
          NodeReliabilityStats.buildKey('lv-1', 'lv.example')],
      isNull,
    );
    expect(
      profile?.nodeReliability[
          NodeReliabilityStats.buildKey('nl-1', 'nl.example')],
      isNotNull,
    );
    expect(profile?.stats[ProtocolType.vlessReality], isNotNull);
  });
}
