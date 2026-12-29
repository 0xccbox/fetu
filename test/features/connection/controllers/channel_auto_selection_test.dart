import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/home_channel_resolver.dart';
import 'package:fetu/features/connection/controllers/node_protocol_chooser.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/subscription/models/node_domain_entry.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

const _olcrtcKey =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

class _RecordingConnection extends ConnectionController {
  _RecordingConnection(this._activeNode)
      : super(VpnConnectionService(mode: VpnServiceMode.mock));

  final ServerNode _activeNode;
  final List<
      ({
        ProtocolType? protocol,
        String? channelKey,
        List<ServerNode> candidates,
      })> switches = [];

  @override
  ConnectionState get state => ConnectionState.connected;

  @override
  ServerNode? get currentNode => _activeNode;

  @override
  Future<bool> switchProtocol(
    ProtocolType? protocol, {
    String? channelKey,
    List<ServerNode>? candidates,
  }) async {
    switches.add(
      (
        protocol: protocol,
        channelKey: channelKey,
        candidates: candidates ?? const <ServerNode>[],
      ),
    );
    return true;
  }
}

SubscriptionNode _node() => const SubscriptionNode(
      id: 'node-auto',
      name: 'Node Auto',
      country: 'NL',
      domains: [NodeDomainEntry(address: 'example.com', priority: 1)],
      protocols: [
        NodeProtocol(
          type: 'olcrtc',
          port: 0,
          priority: 1,
          credentials: {
            'provider': 'jitsi',
            'room_id': 'room',
            'key': _olcrtcKey,
          },
        ),
        NodeProtocol(
          type: 'stormdns',
          port: 0,
          priority: 2,
          credentials: {
            'domains': ['example.com'],
            'encryption_method': 5,
            'key': 'storm-secret',
            'resolvers': ['1.1.1.1'],
          },
        ),
        NodeProtocol(
          type: 'anytls',
          port: 443,
          priority: 3,
          credentials: {'password': 'pw'},
        ),
        NodeProtocol(
          type: 'vless',
          port: 443,
          priority: 4,
          credentials: {'uuid': '550e8400-e29b-41d4-a716-446655440000'},
        ),
      ],
    );

void main() {
  test('ручной выбор OlcRTC в меню переключает на модуль и сохраняется',
      () async {
    final node = _node();
    final manualModule = node
        .toProtocolCandidates()
        .firstWhere((candidate) => candidate.protocol == ProtocolType.olcrtc);
    final active = node
        .toProtocolCandidates()
        .firstWhere((candidate) => candidate.protocol == ProtocolType.anytls);
    final connection = _RecordingConnection(active);
    addTearDown(connection.dispose);
    final preferences = NodeProtocolPreferenceController();
    final channel = node.channelForKey(manualModule.effectiveChannelKey)!;

    await NodeProtocolChooser(
      connection: connection,
      preferences: preferences,
    ).choose(
      node: node,
      channel: channel,
      originIndex: 0,
      nodeIndex: 0,
      autoProtocol: () async => null,
      isStale: () => false,
    );

    expect(connection.switches, hasLength(1));
    expect(connection.switches.single.protocol, ProtocolType.olcrtc);
    expect(connection.switches.single.channelKey, manualModule.candidateKey);
    expect(
      connection.switches.single.candidates.first.protocol,
      ProtocolType.olcrtc,
    );
    expect(preferences.channelPreferenceFor(node.id), channel.key);
  });

  test('режим Авто в меню пропускает модули и выбирает обычный канал',
      () async {
    final node = _node();
    final active = node
        .toProtocolCandidates()
        .firstWhere((candidate) => candidate.protocol == ProtocolType.anytls);
    final connection = _RecordingConnection(active);
    addTearDown(connection.dispose);
    final preferences = NodeProtocolPreferenceController();

    await NodeProtocolChooser(
      connection: connection,
      preferences: preferences,
    ).choose(
      node: node,
      channel: null,
      originIndex: 0,
      nodeIndex: 0,
      autoProtocol: () async => null,
      isStale: () => false,
    );

    expect(connection.switches, hasLength(1));
    expect(connection.switches.single.protocol, ProtocolType.anytls);
    expect(
      connection.switches.single.candidates
          .any((candidate) => candidate.isModuleTransport),
      isFalse,
    );
    expect(preferences.channelPreferenceFor(node.id), isNull);
  });

  test('HomeChannelResolver не верит автоматической подсказке OlcRTC',
      () async {
    final node = _node();
    final active = node
        .toProtocolCandidates()
        .firstWhere((candidate) => candidate.protocol == ProtocolType.anytls);
    final connection = _RecordingConnection(active);
    addTearDown(connection.dispose);
    final preferences = NodeProtocolPreferenceController();
    final resolver = HomeChannelResolver(
      connection: connection,
      protocolPreferences: preferences,
      autoProtocolFor: (_, __) async => null,
      defaultNodeFor: (_) => node,
    );

    final candidates = await resolver.candidatesFor(
      node,
      source: null,
      smartHint: ProtocolType.olcrtc,
    );
    expect(candidates.map((candidate) => candidate.protocol), [
      ProtocolType.anytls,
      ProtocolType.vless,
    ]);
    expect(candidates.any((candidate) => candidate.isModuleTransport), isFalse);
  });

  test('HomeChannelResolver сохраняет ручное закрепление модуля', () async {
    final node = _node();
    final active = node
        .toProtocolCandidates()
        .firstWhere((candidate) => candidate.protocol == ProtocolType.anytls);
    final manualModule = node
        .toProtocolCandidates()
        .firstWhere((candidate) => candidate.protocol == ProtocolType.olcrtc);
    final connection = _RecordingConnection(active);
    addTearDown(connection.dispose);
    final preferences = NodeProtocolPreferenceController();
    await preferences.setChannelPreference(
      node.id,
      manualModule.effectiveChannelKey,
    );
    final resolver = HomeChannelResolver(
      connection: connection,
      protocolPreferences: preferences,
      autoProtocolFor: (_, __) async =>
          throw StateError('ручной выбор не должен пересчитывать Авто'),
      defaultNodeFor: (_) => node,
    );

    final candidates = await resolver.candidatesFor(
      node,
      source: null,
      smartHint: null,
    );
    expect(candidates.first.protocol, ProtocolType.olcrtc);
    expect(
      candidates
          .any((candidate) => candidate.protocol == ProtocolType.stormdns),
      isFalse,
    );
    expect(
      candidates.map((candidate) => candidate.protocol),
      containsAll([ProtocolType.anytls, ProtocolType.vless]),
    );
  });

  test('первый узел быстрого подключения пропускает module-only', () {
    const module = SubscriptionNode(
      id: 'module-only',
      name: 'Module only',
      country: 'NL',
      domains: [NodeDomainEntry(address: 'module.example', priority: 1)],
      protocols: [
        NodeProtocol(
          type: 'olcrtc',
          port: 0,
          credentials: {
            'provider': 'jitsi',
            'room_id': 'room',
            'key': _olcrtcKey,
          },
        ),
      ],
    );
    const normal = SubscriptionNode(
      id: 'normal-only',
      name: 'Normal only',
      country: 'NL',
      domains: [NodeDomainEntry(address: 'normal.example', priority: 1)],
      protocols: [
        NodeProtocol(
          type: 'vless',
          port: 443,
          credentials: {'uuid': '550e8400-e29b-41d4-a716-446655440000'},
        ),
      ],
    );
    const subscription = Subscription(
      version: 2,
      name: 'Test',
      nodes: [module, normal],
    );
    final active = normal.toProtocolCandidates().single;
    final connection = _RecordingConnection(active);
    addTearDown(connection.dispose);
    final resolver = HomeChannelResolver(
      connection: connection,
      protocolPreferences: NodeProtocolPreferenceController(),
      autoProtocolFor: (_, __) async => null,
      defaultNodeFor: (_) => module,
    );

    expect(
      resolver.firstDefaultNode(const [subscription]),
      same(normal),
    );
  });
}
