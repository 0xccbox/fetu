import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/subscription/models/node_domain_entry.dart';
import 'package:fetu/features/subscription/models/node_entry.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const uuid = '11111111-1111-1111-1111-111111111111';

  const node = SubscriptionNode(
    id: 'nl-1',
    name: 'Netherlands',
    country: 'NL',
    domains: [NodeDomainEntry(address: 'primary.example', priority: 1)],
    entries: [
      NodeEntry(
        id: 'cascade-a',
        address: 'a.example',
        priority: 1,
        status: NodeEntryStatus.active,
        ports: {'hysteria2': 8448, 'vless': 8441},
      ),
      NodeEntry(
        id: 'cascade-b',
        address: 'b.example',
        priority: 2,
        status: NodeEntryStatus.backup,
        ports: {'hysteria2': 9448},
      ),
      NodeEntry(
        id: 'direct',
        address: 'c.example',
        priority: 3,
        status: NodeEntryStatus.fallback,
      ),
    ],
    protocols: [
      NodeProtocol(
        type: 'hysteria2',
        port: 443,
        priority: 1,
        credentials: {'password': 'pw'},
      ),
      NodeProtocol(
        type: 'vless',
        port: 443,
        priority: 2,
        credentials: {'uuid': uuid, 'sni': 'shared.example'},
        reality: {'public_key': 'pk', 'server_name': 'shared.example'},
      ),
    ],
  );

  test(
      'кандидаты строятся по дверям: текущая, затем протоколы, затем следующая',
      () {
    final candidates = node.toProtocolCandidates();

    expect(
      candidates.map((c) => '${c.entryId}:${c.protocol.name}:${c.address}'),
      [
        'cascade-a:hysteria2:a.example',
        'cascade-a:vlessReality:a.example',
        'cascade-b:hysteria2:b.example',
        'cascade-b:vlessReality:b.example',
        'direct:hysteria2:c.example',
        'direct:vlessReality:c.example',
      ],
    );
    expect(candidates[0].config['port'], 8448);
    expect(candidates[1].config['port'], 8441);
    expect(candidates[3].config['port'], 443);
    expect(
      candidates.map((c) => c.config['tls_sni']).toSet(),
      contains('shared.example'),
    );
    expect(candidates.first.candidateKey, 'hysteria2@cascade-a');
  });

  test('текущая дверь остаётся первой после переключения', () {
    final candidates = node.toProtocolCandidates(
      preferred: ProtocolType.vlessReality,
      preferredEntryId: 'cascade-b',
    );

    expect(candidates.first.entryId, 'cascade-b');
    expect(candidates.first.protocol, ProtocolType.vlessReality);
    expect(candidates[1].entryId, 'cascade-b');
    expect(candidates[1].protocol, ProtocolType.hysteria2);
  });

  test('без entries поведение прежнее', () {
    const legacy = SubscriptionNode(
      id: 'legacy',
      name: 'Legacy',
      domains: [NodeDomainEntry(address: 'legacy.example', priority: 1)],
      protocols: [
        NodeProtocol(
          type: 'hysteria2',
          port: 443,
          credentials: {'password': 'pw'},
        ),
      ],
    );

    final candidates = legacy.toProtocolCandidates();
    expect(candidates, hasLength(1));
    expect(candidates.single.address, 'legacy.example');
    expect(candidates.single.entryId, isNull);
  });

  test('toServerNode и ownsAddress знают двери', () {
    final server = node.toServerNode();

    expect(server.address, 'a.example');
    expect(server.config['port'], 8448);
    expect(server.entryId, 'cascade-a');
    expect(server.candidateKey, 'hysteria2@cascade-a');
    expect(node.ownsAddress('b.example'), isTrue);
    expect(node.ownsAddress('primary.example'), isTrue);
  });

  test('адрес конкретного канала важнее адреса двери', () {
    const cdnNode = SubscriptionNode(
      id: 'cdn',
      name: 'CDN',
      entries: [
        NodeEntry(
          id: 'cascade-a',
          address: 'a.example',
          ports: {'vless': 8441},
        ),
        NodeEntry(
          id: 'cascade-b',
          address: 'b.example',
          status: NodeEntryStatus.backup,
          ports: {'vless': 9441},
        ),
      ],
      protocols: [
        NodeProtocol(
          type: 'vless',
          port: 443,
          address: 'cdn.example',
          credentials: {'uuid': uuid, 'transport': 'xhttp'},
          reality: {'public_key': 'pk', 'server_name': 'cdn.example'},
        ),
      ],
    );

    final candidates = cdnNode.toProtocolCandidates();
    expect(candidates, hasLength(2));
    expect(candidates[0].address, 'cdn.example');
    expect(candidates[0].config['port'], 8441);
    expect(candidates[1].address, 'cdn.example');
    expect(candidates[1].config['port'], 9441);
    expect(candidates[1].entryId, 'cascade-b');
  });

  test('диапазон портов активной двери не переносится на резервную', () {
    const hopNode = SubscriptionNode(
      id: 'hop',
      name: 'Hop',
      entries: [
        NodeEntry(
          id: 'cascade-a',
          address: 'a.example',
          ports: {'hysteria2': 8448},
        ),
        NodeEntry(
          id: 'cascade-b',
          address: 'b.example',
          status: NodeEntryStatus.backup,
          ports: {'hysteria2': 9448},
        ),
      ],
      protocols: [
        NodeProtocol(
          type: 'hysteria2',
          port: 8448,
          credentials: {
            'password': 'pw',
            'server_ports': '8448:8500',
            'hop_interval': '30-60',
          },
        ),
      ],
    );

    final candidates = hopNode.toProtocolCandidates();
    expect(candidates, hasLength(2));
    expect(candidates[0].config['server_ports'], '8448:8500');
    expect(candidates[1].config['port'], 9448);
    expect(candidates[1].config['server_ports'], isNull);
    expect(candidates[1].config['hop_interval'], isNull);
  });

  test('entry_id переживает сериализацию ServerNode', () {
    final server = node.toProtocolCandidates().first;
    final round = ServerNode.fromJson(server.toJson());

    expect(round.entryId, 'cascade-a');
    expect(round.candidateKey, server.candidateKey);
    expect(round.matchesSwitchKey(server.candidateKey), isTrue);
    expect(round.matchesSwitchKey('hysteria2'), isTrue);
  });
}
