import 'dart:async';

import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/di/modules/tunnel_traffic_probe.dart';
import 'package:fetu/core/network/heavy_traffic_probe.dart';
import 'package:fetu/core/network/probe_race.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final heavyUrl = Uri.parse('https://heavy.example/32k');
  final lightUrl = Uri.parse('https://light.example/204');

  group('probeTunnelTraffic', () {
    test('лёгкий 204 не опережает тяжёлую проверку замершего канала', () async {
      var lightCalls = 0;
      final heavy = HeavyTrafficProbe(
        probeImpl: (_, __) async {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          return DiagnosticsConstants.heavyProbeMinBytes;
        },
      );
      final light = RealDelayProbe(
        probeImpl: (_, __) async {
          lightCalls++;
          return const Duration(milliseconds: 10);
        },
      );

      final ok = await probeTunnelTraffic(
        timeout: const Duration(seconds: 2),
        heavyUrls: [heavyUrl],
        healthCheckUrls: [lightUrl],
        heavyProbe: heavy,
        realDelayProbe: light,
        stagger: const Duration(milliseconds: 20),
      );

      expect(ok, isTrue);
      expect(lightCalls, 0);
    });

    test('зависший heavy URL ограничен 2/3 бюджета и откатывается на 204',
        () async {
      Duration? seenHeavyTimeout;
      final heavyGate = Completer<int>();
      addTearDown(() {
        if (!heavyGate.isCompleted) heavyGate.complete(0);
      });
      final heavy = HeavyTrafficProbe(
        probeImpl: (_, timeout) {
          seenHeavyTimeout = timeout;
          return heavyGate.future;
        },
      );
      final light = RealDelayProbe(
        probeImpl: (_, __) async => const Duration(milliseconds: 10),
      );

      final ok = await probeTunnelTraffic(
        timeout: const Duration(milliseconds: 600),
        heavyUrls: [heavyUrl],
        healthCheckUrls: [lightUrl],
        heavyProbe: heavy,
        realDelayProbe: light,
        stagger: const Duration(milliseconds: 20),
      );

      expect(ok, isTrue);
      expect(seenHeavyTimeout, const Duration(milliseconds: 400));
    });

    test('при отказе heavy URL соблюдается общий бюджет и отвечает 204',
        () async {
      Duration? seenHeavyTimeout;
      final heavy = HeavyTrafficProbe(
        probeImpl: (_, timeout) async {
          seenHeavyTimeout = timeout;
          return 0;
        },
      );
      final light = RealDelayProbe(
        probeImpl: (_, __) async => const Duration(milliseconds: 10),
      );

      final ok = await probeTunnelTraffic(
        timeout: DiagnosticsConstants.failoverSwitchProbeTimeout,
        heavyUrls: [heavyUrl],
        healthCheckUrls: [lightUrl],
        heavyProbe: heavy,
        realDelayProbe: light,
        stagger: const Duration(milliseconds: 20),
      );

      expect(ok, isTrue);
      expect(seenHeavyTimeout, const Duration(seconds: 2));
    });

    test('внешняя отмена останавливает проверку и не запускает 204-этап',
        () async {
      var lightCalls = 0;
      final attempt = ProbeAttempt();
      final heavy = HeavyTrafficProbe(
        probeImpl: (_, __) async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          attempt.cancel();
          return 0;
        },
      );
      final light = RealDelayProbe(
        probeImpl: (_, __) async {
          lightCalls++;
          return const Duration(milliseconds: 10);
        },
      );

      final ok = await probeTunnelTraffic(
        timeout: const Duration(seconds: 2),
        heavyUrls: [heavyUrl],
        healthCheckUrls: [lightUrl],
        heavyProbe: heavy,
        realDelayProbe: light,
        attempt: attempt,
      );

      expect(ok, isFalse);
      expect(lightCalls, 0);
    });
  });
}
