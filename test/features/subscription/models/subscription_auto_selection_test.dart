import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/subscription/models/node_domain_entry.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/models/subscription_auto_selection.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

const _olcrtcKey =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

SubscriptionNode _node() => const SubscriptionNode(
      id: 'node-auto',
      name: 'Node Auto',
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

SubscriptionNode _moduleOnlyNode() => const SubscriptionNode(
      id: 'module-only',
      name: 'Module only',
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

SubscriptionNode _normalOnlyNode(String id) => SubscriptionNode(
      id: id,
      name: id,
      domains: const [NodeDomainEntry(address: 'normal.example', priority: 1)],
      protocols: const [
        NodeProtocol(
          type: 'vless',
          port: 443,
          credentials: {'uuid': '550e8400-e29b-41d4-a716-446655440000'},
        ),
      ],
    );

void main() {
  test('автоматический список каналов исключает оба модуля', () {
    final node = _node();
    expect(
      node.supportedProtocolTypes,
      containsAll([
        ProtocolType.olcrtc,
        ProtocolType.stormdns,
        ProtocolType.anytls,
        ProtocolType.vless,
      ]),
    );
    expect(
      node.autoSelectableProtocolTypes,
      [ProtocolType.anytls, ProtocolType.vless],
    );
    final auto = node.toAutoProtocolCandidates();
    expect(auto.map((candidate) => candidate.protocol), [
      ProtocolType.anytls,
      ProtocolType.vless,
    ]);
    expect(auto.any((candidate) => candidate.isModuleTransport), isFalse);
  });

  test('ручной список каналов по-прежнему содержит OlcRTC и StormDNS', () {
    final manual = _node().toProtocolCandidates();
    expect(
      manual.map((candidate) => candidate.protocol),
      containsAll([
        ProtocolType.olcrtc,
        ProtocolType.stormdns,
        ProtocolType.anytls,
        ProtocolType.vless,
      ]),
    );
    expect(
      _node().toAutoProtocolCandidates(preferred: ProtocolType.olcrtc).any(
            (candidate) => candidate.protocol == ProtocolType.olcrtc,
          ),
      isFalse,
    );
  });

  test('закреплённый вручную модуль остаётся первым, fallback — обычные', () {
    final node = _node();
    final manualModule = node
        .toProtocolCandidates()
        .firstWhere((candidate) => candidate.protocol == ProtocolType.olcrtc);
    final candidates = node.toAutoProtocolCandidates(
      preferred: ProtocolType.olcrtc,
      preferredChannelKey: manualModule.effectiveChannelKey,
      pinnedChannelKey: manualModule.effectiveChannelKey,
    );
    expect(candidates.first.protocol, ProtocolType.olcrtc);
    expect(
      candidates.first.effectiveChannelKey,
      manualModule.effectiveChannelKey,
    );
    expect(
      candidates
          .where((candidate) => candidate.isModuleTransport)
          .every((candidate) => candidate.protocol == ProtocolType.olcrtc),
      isTrue,
    );
    expect(
      candidates.map((candidate) => candidate.protocol),
      containsAll([ProtocolType.anytls, ProtocolType.vless]),
    );
    expect(
      candidates
          .any((candidate) => candidate.protocol == ProtocolType.stormdns),
      isFalse,
    );
  });

  group('первый узел для автоматического подключения', () {
    test('пропускает module-only и берёт следующий обычный узел', () {
      final module = _moduleOnlyNode();
      final normal = _normalOnlyNode('normal');
      final sub = Subscription(
        version: 2,
        name: 'Test',
        nodes: [module, normal],
      );
      expect(sub.firstConnectableNode(preferred: module)?.id, normal.id);
      expect(sub.firstConnectableNode(preferred: null)?.id, normal.id);
    });

    test('ищет дальше по списку [VLESS, module-only, другой VLESS]', () {
      final first = _normalOnlyNode('first');
      final module = _moduleOnlyNode();
      final second = _normalOnlyNode('second');
      final sub = Subscription(
        version: 2,
        name: 'Test',
        nodes: [first, module, second],
      );
      expect(sub.firstConnectableNode(preferred: module)?.id, first.id);
    });

    test('module-only подходит только при ручном закреплении', () {
      final module = _moduleOnlyNode();
      final sub = Subscription(
        version: 2,
        name: 'Test',
        nodes: [module, _normalOnlyNode('normal')],
      );
      final onlyModule = Subscription(
        version: 2,
        name: 'Only module',
        nodes: [module],
      );
      expect(
        onlyModule.firstConnectableNode(preferred: module),
        isNull,
      );
      final pinnedKey =
          module.toProtocolCandidates().single.effectiveChannelKey;
      expect(
        sub
            .firstConnectableNode(
              preferred: module,
              pinnedKeyFor: (_) => pinnedKey,
            )
            ?.id,
        module.id,
      );
    });
  });
}
