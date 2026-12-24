import 'dart:async';

import 'package:fetu/features/connection/services/latency_sampler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const fast = Duration(milliseconds: 10);

  test('публикует замеры периодически и останавливается по stop()', () async {
    final samples = <int?>[];
    var calls = 0;
    final sampler = LatencySampler(
      probe: () async => Duration(milliseconds: 100 + (calls++)),
      onSample: samples.add,
      firstDelay: fast,
      interval: fast,
    )..start();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    sampler.stop();
    final after = samples.length;
    expect(after, greaterThanOrEqualTo(2));
    expect(samples.first, 100);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(samples.length, after);
    expect(sampler.isRunning, isFalse);
  });

  test('неудачный замер даёт null', () async {
    final samples = <int?>[];
    final sampler = LatencySampler(
      probe: () async => null,
      onSample: samples.add,
      firstDelay: fast,
      interval: const Duration(seconds: 5),
    )..start();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    sampler.stop();
    expect(samples, [null]);
  });

  test('результат замера, завершённого после stop(), отбрасывается', () async {
    final samples = <int?>[];
    final gate = Completer<Duration?>();
    final sampler = LatencySampler(
      probe: () => gate.future,
      onSample: samples.add,
      firstDelay: fast,
      interval: fast,
    )..start();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    sampler.stop();
    gate.complete(const Duration(milliseconds: 55));
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(samples, isEmpty);
  });

  test('исключение зонда даёт null и не останавливает замеры', () async {
    final samples = <int?>[];
    var calls = 0;
    final sampler = LatencySampler(
      probe: () async {
        calls++;
        if (calls == 1) throw StateError('probe failed');
        return const Duration(milliseconds: 42);
      },
      onSample: samples.add,
      firstDelay: fast,
      interval: fast,
    )..start();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    sampler.stop();
    expect(samples.length, greaterThanOrEqualTo(2));
    expect(samples.first, isNull);
    expect(samples[1], 42);
  });

  test('updateInterval перепланирует ожидающий замер', () async {
    final samples = <int?>[];
    final sampler = LatencySampler(
      probe: () async => const Duration(milliseconds: 7),
      onSample: samples.add,
      firstDelay: fast,
      interval: const Duration(seconds: 30),
    )..start();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(samples, [7]);
    sampler.updateInterval(const Duration(milliseconds: 15));
    await Future<void>.delayed(const Duration(milliseconds: 80));
    sampler.stop();
    expect(samples.length, greaterThanOrEqualTo(2));
  });

  test('замеры не пересекаются: пока замер идёт, новый не стартует', () async {
    var running = 0;
    var maxRunning = 0;
    final sampler = LatencySampler(
      probe: () async {
        maxRunning = ++running > maxRunning ? running : maxRunning;
        await Future<void>.delayed(const Duration(milliseconds: 40));
        running--;
        return const Duration(milliseconds: 1);
      },
      onSample: (_) {},
      firstDelay: fast,
      interval: fast,
    )..start();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    sampler.stop();
    expect(maxRunning, 1);
  });
}
