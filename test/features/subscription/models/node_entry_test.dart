import 'package:fetu/features/subscription/models/node_entry.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NodeEntry', () {
    test('разбирает вход с портами по протоколам', () {
      final entry = NodeEntry.tryFromJson({
        'id': 'cascade-a',
        'address': 'entry1.example.com',
        'priority': 1,
        'status': 'active',
        'ports': {'hysteria2': 8448, 'anytls': 8448},
      });

      expect(entry, isNotNull);
      expect(entry!.id, 'cascade-a');
      expect(entry.address, 'entry1.example.com');
      expect(entry.priority, 1);
      expect(entry.status, NodeEntryStatus.active);
      expect(entry.portFor('hysteria2'), 8448);
      expect(entry.portFor('AnyTLS'), 8448);
      expect(entry.portFor('vless'), isNull);
    });

    test('битые записи отбрасываются', () {
      expect(NodeEntry.tryFromJson('строка'), isNull);
      expect(NodeEntry.tryFromJson({'address': '   '}), isNull);
      expect(NodeEntry.tryFromJson({'id': 'x'}), isNull);
    });

    test('невалидные порты не попадают в карту', () {
      final entry = NodeEntry.tryFromJson({
        'address': 'entry.example.com',
        'ports': {
          'hysteria2': 8448,
          'anytls': 0,
          'vless': 70000,
          'naive': 'не число',
          '': 443,
        },
      });

      expect(entry!.ports, {'hysteria2': 8448});
    });

    test('неизвестный статус — active, приоритет по умолчанию 999', () {
      final entry = NodeEntry.tryFromJson({
        'address': 'entry.example.com',
        'status': 'что-то',
      });

      expect(entry!.status, NodeEntryStatus.active);
      expect(entry.priority, 999);
      expect(entry.ports, isEmpty);
    });

    test('ранг: статус важнее приоритета', () {
      const active = NodeEntry(
        id: 'a',
        address: 'a.example',
        priority: 9,
        status: NodeEntryStatus.active,
      );
      const backup = NodeEntry(
        id: 'b',
        address: 'b.example',
        priority: 1,
        status: NodeEntryStatus.backup,
      );

      expect(active.rank, lessThan(backup.rank));
    });

    test('сериализация сохраняет порты и статус', () {
      const entry = NodeEntry(
        id: 'cascade-b',
        address: 'entry2.example.com',
        priority: 2,
        status: NodeEntryStatus.backup,
        ports: {'hysteria2': 9448},
      );

      expect(entry.toJson(), {
        'id': 'cascade-b',
        'address': 'entry2.example.com',
        'priority': 2,
        'status': 'backup',
        'ports': {'hysteria2': 9448},
      });
    });
  });

  group('SubscriptionNode.entries', () {
    Map<String, dynamic> nodeWithEntries(Object? entries) => {
          'id': 'sample-node',
          'name': 'Пример узла',
          'protocols': [
            {
              'type': 'hysteria2',
              'port': 8448,
              'password': 'pw',
              'priority': 1,
            },
            {'type': 'anytls', 'port': 8448, 'password': 'pw', 'priority': 2},
          ],
          'domains': [
            {
              'address': 'entry1.example.com',
              'priority': 1,
              'type': 'domain',
              'status': 'active',
            },
          ],
          if (entries != null) 'entries': entries,
        };

    test('читает список входов из подписки', () {
      final node = SubscriptionNode.fromJson(
        nodeWithEntries([
          {
            'id': 'cascade-a',
            'address': 'entry1.example.com',
            'priority': 1,
            'status': 'active',
            'ports': {'hysteria2': 8448, 'anytls': 8448},
          },
          {
            'id': 'cascade-b',
            'address': 'entry2.example.com',
            'priority': 2,
            'status': 'backup',
            'ports': {'hysteria2': 9448, 'anytls': 9448},
          },
          {
            'id': 'direct',
            'address': 'exit.example.com',
            'priority': 3,
            'status': 'fallback',
            'ports': {'hysteria2': 8443, 'anytls': 8443},
          },
        ]),
      );

      expect(node.entries, hasLength(3));
      expect(
        node.entries.map((e) => e.id),
        ['cascade-a', 'cascade-b', 'direct'],
      );
      expect(node.entries[1].portFor('hysteria2'), 9448);
      expect(node.entries[2].status, NodeEntryStatus.fallback);
    });

    test('подписка без entries — пустой список (поведение как раньше)', () {
      final node = SubscriptionNode.fromJson(nodeWithEntries(null));

      expect(node.entries, isEmpty);
      expect(node.primaryAddress, 'entry1.example.com');
      expect(node.toProtocolCandidates(), hasLength(2));
    });

    test('мусор в entries не ломает узел', () {
      final node = SubscriptionNode.fromJson(
        nodeWithEntries([
          'строка',
          42,
          {'address': ''},
          {
            'id': 'cascade-a',
            'address': 'entry1.example.com',
          },
        ]),
      );

      expect(node.entries, hasLength(1));
      expect(node.entries.single.id, 'cascade-a');
    });

    test('entries не подменяют основной адрес узла', () {
      // Двери пока только читаются: подключение по-прежнему идёт через
      // domains[] / protocols[].port, до подтверждения SNI на всех входах.
      final node = SubscriptionNode.fromJson(
        nodeWithEntries([
          {
            'id': 'cascade-b',
            'address': 'entry2.example.com',
            'priority': 2,
            'status': 'backup',
            'ports': {'hysteria2': 9448},
          },
        ]),
      );

      expect(node.primaryAddress, 'entry1.example.com');
      final candidates = node.toProtocolCandidates();
      expect(candidates.first.address, 'entry1.example.com');
      expect(candidates.first.config['port'], 8448);
    });

    test('сериализация узла сохраняет entries', () {
      final node = SubscriptionNode.fromJson(
        nodeWithEntries([
          {
            'id': 'cascade-b',
            'address': 'entry2.example.com',
            'priority': 2,
            'status': 'backup',
            'ports': {'hysteria2': 9448},
          },
        ]),
      );

      final restored = SubscriptionNode.fromJson(node.toJson());

      expect(restored.entries, hasLength(1));
      expect(restored.entries.single.address, 'entry2.example.com');
      expect(restored.entries.single.portFor('hysteria2'), 9448);
    });
  });
}
