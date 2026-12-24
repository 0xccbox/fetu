import 'dart:convert';

import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';

void main() {
  test('toJson сохраняет произвольные credentials и не перетирает поля', () {
    final protocol = NodeProtocol.fromJson(const {
      'type': 'vless',
      'port': 443,
      'priority': 5,
      'address': 'edge.example.com',
      'credentials': {
        'uuid': '11111111-1111-1111-1111-111111111111',
        'port': 9999,
        'type': 'vmess',
        'address': 'evil.example.com',
        'custom_future_option': 'keep-me',
      },
    });

    final encoded = protocol.toJson();
    expect(encoded['type'], 'vless');
    expect(encoded['port'], 443);
    expect(encoded['address'], 'edge.example.com');

    final restored = NodeProtocol.fromJson(
      jsonDecode(jsonEncode(encoded)) as Map<String, dynamic>,
    );
    expect(restored.type, 'vless');
    expect(restored.port, 443);
    expect(restored.address, 'edge.example.com');
    expect(restored.credentials['custom_future_option'], 'keep-me');
    expect(restored.credentials['uuid'], isNotEmpty);
  });

  test('Subscription.toJson → fromJson не теряет незнакомые credentials', () {
    final raw = minimalSubscription();
    raw['nodes'] = [
      {
        ...validNode(),
        'protocols': [
          {
            'type': 'vless',
            'port': 443,
            'priority': 5,
            'credentials': {
              'uuid': '11111111-1111-1111-1111-111111111111',
              'custom_future_option': 'keep-me',
            },
          },
        ],
      },
    ];
    final subscription = Subscription.fromJson(raw);

    final restored = Subscription.fromJson(subscription.toJson());
    final protocol = restored.nodes.single.protocols.single;
    expect(protocol.type, 'vless');
    expect(protocol.port, 443);
    expect(protocol.credentials['custom_future_option'], 'keep-me');
  });
}
