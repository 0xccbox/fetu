import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/network/heavy_traffic_probe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HeavyTrafficProbe', () {
    const url = 'https://probe.example/heavy';
    final probeUrl = Uri.parse(url);

    test('канал, отдавший порог байт, считается живым', () async {
      final probe = HeavyTrafficProbe(
        probeImpl: (_, __) async => DiagnosticsConstants.heavyProbeMinBytes,
      );

      expect(await probe.probe(probeUrl, const Duration(seconds: 1)), isTrue);
    });

    test('замерзший канал (мало байт) не проходит пробу', () async {
      // Первые 14–24 КБ проходят, дальше тишина: лёгкая проба такой канал
      // считает живым, тяжёлая — нет.
      final probe = HeavyTrafficProbe(
        probeImpl: (_, __) async => 16 * 1024,
      );

      expect(await probe.probe(probeUrl, const Duration(seconds: 1)), isFalse);
    });

    test('ровно на байт меньше порога — не живой', () async {
      final probe = HeavyTrafficProbe(
        probeImpl: (_, __) async => DiagnosticsConstants.heavyProbeMinBytes - 1,
      );

      expect(await probe.probe(probeUrl, const Duration(seconds: 1)), isFalse);
    });

    test('сбой транспорта не бросает наружу, а означает мёртвый канал',
        () async {
      final probe = HeavyTrafficProbe(
        probeImpl: (_, __) async => throw StateError('network down'),
      );

      expect(await probe.probe(probeUrl, const Duration(seconds: 1)), isFalse);
    });

    test('порог по умолчанию — не меньше 32 КБ', () {
      expect(
        HeavyTrafficProbe().minBytes,
        greaterThanOrEqualTo(32 * 1024),
      );
    });

    test('порог можно задать явно', () async {
      final probe = HeavyTrafficProbe(
        probeImpl: (_, __) async => 100,
        minBytes: 100,
      );

      expect(probe.minBytes, 100);
      expect(await probe.probe(probeUrl, const Duration(seconds: 1)), isTrue);
    });

    test('транспорт по умолчанию — общий HTTP-пул (правило 3)', () {
      // Только конструирование: сеть в тестах недоступна, probe() не вызывается.
      expect(() => HeavyTrafficProbe(), returnsNormally);
    });
  });
}
