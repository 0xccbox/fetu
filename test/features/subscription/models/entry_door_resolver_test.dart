import 'package:fetu/features/subscription/models/entry_door_resolver.dart';
import 'package:fetu/features/subscription/models/node_entry.dart';
import 'package:flutter_test/flutter_test.dart';

const _fallback = NodeEntry(
  id: 'direct',
  address: 'exit.example.com',
  priority: 1,
  status: NodeEntryStatus.fallback,
);
const _active = NodeEntry(
  id: 'cascade-a',
  address: 'entry1.example.com',
  priority: 2,
  status: NodeEntryStatus.active,
);
const _backup = NodeEntry(
  id: 'cascade-b',
  address: 'entry2.example.com',
  priority: 1,
  status: NodeEntryStatus.backup,
);

void main() {
  test('переключение дверей включено для всех провайдеров', () {
    expect(EntryDoorResolver.featureEnabled, isTrue);
  });

  test('порядок: active → backup → fallback, затем priority', () {
    final ordered = EntryDoorResolver.ordered([
      _fallback,
      _backup,
      _active,
    ]);

    expect(ordered.map((e) => e.id), ['cascade-a', 'cascade-b', 'direct']);
  });

  test('мёртвые двери исключаются по id и адресу', () {
    final ordered = EntryDoorResolver.ordered(
      [_active, _backup, _fallback],
      deadIds: const {'CASCADE-A', 'exit.example.com'},
    );

    expect(ordered.map((e) => e.id), ['cascade-b']);
  });

  test('следующая дверь идёт по порядку и не возвращается назад', () {
    expect(
      EntryDoorResolver.nextDoor(
        [_active, _backup, _fallback],
        currentId: 'cascade-a',
      )?.id,
      'cascade-b',
    );
    expect(
      EntryDoorResolver.nextDoor(
        [_active, _backup, _fallback],
        currentId: 'cascade-b',
        deadIds: const {'cascade-b'},
      )?.id,
      'direct',
    );
    expect(
      EntryDoorResolver.nextDoor(
        [_active, _backup, _fallback],
        currentId: 'direct',
      ),
      isNull,
    );
  });

  test('неизвестная текущая дверь даёт первую живую', () {
    expect(
      EntryDoorResolver.nextDoor(
        [_active, _backup],
        currentId: 'old-door',
      )?.id,
      'cascade-a',
    );
  });

  test('дубли по id схлопываются в лучший ранг, пустой адрес отбрасывается',
      () {
    const worse = NodeEntry(
      id: 'cascade-a',
      address: 'old.example.com',
      priority: 99,
      status: NodeEntryStatus.backup,
    );
    const noAddress = NodeEntry(
      id: 'broken',
      address: '  ',
    );
    final ordered = EntryDoorResolver.ordered([worse, _active, noAddress]);

    expect(ordered.map((e) => e.address), ['entry1.example.com']);
  });

  test('пустой список — пустой результат', () {
    expect(EntryDoorResolver.ordered(const []), isEmpty);
    expect(EntryDoorResolver.nextDoor(const []), isNull);
  });

  test('дубли id без учёта регистра схлопываются', () {
    const upper = NodeEntry(id: 'Cascade-A', address: 'upper.example.com');
    const lower = NodeEntry(
      id: 'cascade-a',
      address: 'lower.example.com',
      priority: 2,
    );

    expect(EntryDoorResolver.ordered([upper, lower]), hasLength(1));
  });

  test('текущая дверь поднимается первой, остальные сохраняют порядок', () {
    final ordered = EntryDoorResolver.orderedStartingWith(
      [_active, _backup, _fallback],
      'cascade-b',
    );

    expect(ordered.map((e) => e.id), ['cascade-b', 'cascade-a', 'direct']);
    expect(
      EntryDoorResolver.orderedStartingWith(
        [_active, _backup, _fallback],
        'entry2.example.com',
      ).first.id,
      'cascade-b',
    );
  });
}
