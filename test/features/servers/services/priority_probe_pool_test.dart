import 'package:fetu/features/servers/services/priority_probe_pool.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('повторный release() не ломает ограничение слотов', () async {
    final pool = PriorityProbePool(maxConcurrent: 1);
    final slot1 = await pool.acquire();
    expect(slot1, isNotNull);

    var secondAcquired = false;
    final secondFuture = pool.acquire().then((slot) {
      secondAcquired = true;
      return slot;
    });
    var thirdAcquired = false;
    final thirdFuture = pool.acquire().then((slot) {
      thirdAcquired = true;
      return slot;
    });

    // Повторное освобождение первого слота не должно открыть сразу два слота.
    slot1!
      ..release()
      ..release();
    final slot2 = await secondFuture;
    await Future<void>.delayed(Duration.zero);
    expect(secondAcquired, isTrue);
    expect(thirdAcquired, isFalse);

    slot2!.release();
    final slot3 = await thirdFuture;
    expect(thirdAcquired, isTrue);
    slot3!.release();
  });

  test('maxConcurrent <= 0 безопасно приводится к 1', () async {
    final pool = PriorityProbePool(maxConcurrent: 0);
    expect(pool.maxConcurrent, 1);
    final slot = await pool.acquire();
    expect(slot, isNotNull);
    slot!.release();
  });

  test('promoteGroup и cancelGroup управляют ожидающей очередью', () async {
    final pool = PriorityProbePool(maxConcurrent: 1);
    final holder = await pool.acquire();
    final groupA = Object();
    final groupB = Object();
    final groupC = Object();
    final order = <String>[];

    final fA = pool.acquire(priority: 1, group: groupA).then((slot) {
      if (slot != null) order.add('A');
      return slot;
    });
    final fB = pool.acquire(priority: 1, group: groupB).then((slot) {
      if (slot != null) order.add('B');
      return slot;
    });
    final fC = pool.acquire(priority: 1, group: groupC).then((slot) {
      if (slot != null) order.add('C');
      return slot;
    });

    pool
      ..cancelGroup(groupB)
      ..promoteGroup(groupC, 0);
    expect(await fB, isNull);

    holder!.release();
    final slotC = await fC;
    slotC!.release();
    final slotA = await fA;
    slotA!.release();
    expect(order, ['C', 'A']);
  });

  test('dispose отменяет ожидающие и будущие acquire', () async {
    final pool = PriorityProbePool(maxConcurrent: 1);
    final holder = await pool.acquire();
    final waiting = pool.acquire();

    pool.dispose();
    expect(await waiting, isNull);
    expect(await pool.acquire(), isNull);
    holder!.release();
  });
}
