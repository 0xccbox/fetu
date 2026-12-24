import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';

void main() {
  group('SubscriptionNode — кэш производных полей', () {
    test('каналы, протоколы, адрес и лучший протокол считаются один раз', () {
      final node = SubscriptionNode.fromJson(validNode());
      final channels = node.channels;
      final types = node.supportedProtocolTypes;
      final best = node.bestProtocol;
      final address = node.primaryAddress;

      expect(identical(node.channels, channels), isTrue);
      expect(identical(node.supportedProtocolTypes, types), isTrue);
      expect(identical(node.bestProtocol, best), isTrue);
      expect(identical(node.primaryAddress, address), isTrue);
      expect(types, [
        ProtocolType.hysteria2,
        ProtocolType.vlessReality,
        ProtocolType.naive,
      ]);
      expect(best?.protocolType, ProtocolType.hysteria2);
      expect(address, 'nl1.vpn.com');
      expect(node.channels.map((c) => c.key), contains('vlessReality:tcp'));
      expect(
        node.toProtocolCandidates(preferred: ProtocolType.naive).first.protocol,
        ProtocolType.naive,
      );
    });

    test('пустой адрес и кэш не смешиваются между разными узлами', () {
      final node = SubscriptionNode.fromJson(validNode());
      final noHost = SubscriptionNode.fromJson(const {
        'id': 'no-host',
        'name': 'No host',
        'protocols': [
          {
            'type': 'vless',
            'port': 443,
            'uuid': '550e8400-e29b-41d4-a716-446655440000',
            'priority': 1,
          },
        ],
      });
      final moved = SubscriptionNode.fromJson({
        ...validNode(),
        'domains': const [
          {
            'address': 'other.example',
            'priority': 1,
            'type': 'domain',
            'status': 'active',
          },
        ],
      });

      expect(node.primaryAddress, 'nl1.vpn.com');
      expect(noHost.primaryAddress, isNull);
      expect(noHost.primaryAddress, isNull);
      expect(moved.primaryAddress, 'other.example');
      expect(moved.channels, isNot(same(node.channels)));
    });
  });

  group('Subscription — кэш selectableNodes', () {
    test('отфильтрованный список возвращается тем же объектом', () {
      final subscription = Subscription.fromJson({
        'version': 2,
        'name': 'SmartVPN',
        'nodes': [
          {...validNode(id: 'autopilot'), 'name': 'Автопилот'},
          {...validNode(id: 'de-1'), 'name': '🇩🇪 Germany'},
        ],
        'branding': const {
          'features': {
            'smart_selection': true,
          },
        },
      });

      final first = subscription.selectableNodes;
      expect(first.map((n) => n.id), ['de-1']);
      expect(identical(subscription.selectableNodes, first), isTrue);
    });
  });
}
