import 'dart:async';

import 'package:fetu/core/network/probe_race.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('raceProbes (Happy Eyeballs)', () {
    test('первый успешный ответ побеждает и отменяет запущенных проигравших',
        () async {
      final cancelled = <int>[];
      final started = <int>[];
      final slow = Completer<int?>();

      final result = await raceProbes<int>(
        candidates: 3,
        stagger: const Duration(milliseconds: 5),
        launch: (index, attempt) {
          started.add(index);
          attempt.onCancel(() => cancelled.add(index));
          if (index == 0) return slow.future;
          return Future<int?>.value(index == 1 ? 42 : 7);
        },
        isSuccess: (value) => value != null,
      );

      expect(result, 42);
      // Третий кандидат не стартовал: второй ответил раньше паузы.
      expect(started, [0, 1]);
      expect(cancelled, [0]);
    });

    test('после мгновенного успеха следующие кандидаты не запускаются',
        () async {
      final started = <int>[];
      final result = await raceProbes<String>(
        candidates: 4,
        stagger: const Duration(milliseconds: 20),
        launch: (index, attempt) async {
          started.add(index);
          return 'ok';
        },
        isSuccess: (value) => value != null,
      );

      expect(result, 'ok');
      expect(started, [0]);
    });

    test('быстрый отказ запускает следующего кандидата без ожидания паузы',
        () async {
      final started = <int>[];
      final stopwatch = Stopwatch()..start();
      final result = await raceProbes<int>(
        candidates: 3,
        stagger: const Duration(milliseconds: 500),
        launch: (index, attempt) async {
          started.add(index);
          if (index < 2) return null;
          return 99;
        },
        isSuccess: (value) => value != null,
      );

      expect(result, 99);
      expect(started, [0, 1, 2]);
      expect(stopwatch.elapsedMilliseconds, lessThan(300));
    });

    test('если не ответил никто — возвращает null', () async {
      var calls = 0;
      final result = await raceProbes<int>(
        candidates: 3,
        stagger: const Duration(milliseconds: 5),
        launch: (index, attempt) async {
          calls++;
          return null;
        },
        isSuccess: (value) => value != null,
      );

      expect(result, isNull);
      expect(calls, 3);
    });

    test('ошибка кандидата не роняет гонку', () async {
      final result = await raceProbes<int>(
        candidates: 2,
        stagger: const Duration(milliseconds: 5),
        launch: (index, attempt) async {
          if (index == 0) throw StateError('boom');
          return 5;
        },
        isSuccess: (value) => value != null,
      );

      expect(result, 5);
    });

    test('пустой список кандидатов сразу даёт null', () async {
      expect(
        await raceProbes<int>(
          candidates: 0,
          launch: (index, attempt) async => 1,
          isSuccess: (value) => value != null,
        ),
        isNull,
      );
    });
  });
}
