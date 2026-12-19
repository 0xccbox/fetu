import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/subscription/models/node_entry.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../mocks/mock_vpn_method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const node = SubscriptionNode(
    id: 'nl-1',
    name: 'Netherlands',
    country: 'NL',
    entries: [
      NodeEntry(
        id: 'cascade-a',
        address: 'a.example',
        ports: {'hysteria2': 8448},
      ),
      NodeEntry(
        id: 'cascade-b',
        address: 'b.example',
        ports: {'hysteria2': 9448},
      ),
    ],
    protocols: [
      NodeProtocol(
        type: 'hysteria2',
        port: 443,
        credentials: {'password': 'pw'},
      ),
    ],
  );

  late MockVpnMethodChannel channel;
  late VpnConnectionService service;

  setUp(() {
    channel = MockVpnMethodChannel();
    service = VpnConnectionService(mode: VpnServiceMode.real, channel: channel);
  });

  tearDown(() {
    service.dispose();
    channel.dispose();
  });

  test('после переименования двери live-сессия переходит на новый вход',
      () async {
    final candidates = node.toProtocolCandidates();
    await service.connect(
      candidates.first,
      fallbackNodes: candidates.skip(1).toList(),
    );
    await pumpEventQueue();

    const renamed = SubscriptionNode(
      id: 'nl-1',
      name: 'Netherlands',
      country: 'NL',
      entries: [
        NodeEntry(
          id: 'cascade-c',
          address: 'c.example',
          priority: 1,
          ports: {'hysteria2': 8448},
        ),
        NodeEntry(
          id: 'cascade-b',
          address: 'b.example',
          priority: 2,
          status: NodeEntryStatus.backup,
          ports: {'hysteria2': 9448},
        ),
      ],
      protocols: [
        NodeProtocol(
          type: 'hysteria2',
          port: 443,
          credentials: {'password': 'pw'},
        ),
      ],
    );
    final updated = renamed.toProtocolCandidates();

    await service.syncSubscriptionUpdate(
      updatedNode: updated.first,
      updatedCandidates: updated,
      updatedRelays: const [],
    );
    await pumpEventQueue();

    expect(service.currentNode?.entryId, 'cascade-c');
    expect(service.currentNode?.address, 'c.example');
    expect(channel.disconnectCalls, 0);
  });

  test('переключение двери идёт через reloadConfig без disconnect', () async {
    final candidates = node.toProtocolCandidates();
    expect(candidates, hasLength(2));
    expect(candidates.first.candidateKey, 'hysteria2@cascade-a');

    await service.connect(
      candidates.first,
      fallbackNodes: candidates.skip(1).toList(),
    );
    await pumpEventQueue();
    final reloadsBefore = channel.reloadCalls;

    await service.switchChannel(candidates[1].candidateKey);

    expect(channel.disconnectCalls, 0);
    expect(channel.reloadCalls, reloadsBefore + 1);
    expect(service.currentState, ConnectionState.connected);
    expect(service.currentNode?.entryId, 'cascade-b');
    expect(service.currentNode?.address, 'b.example');

    await service.disconnect();
  });
}
