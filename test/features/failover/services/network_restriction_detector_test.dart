import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/features/failover/models/network_restriction.dart';
import 'package:fetu/features/failover/models/probe_point.dart';
import 'package:fetu/features/failover/services/network_restriction_detector.dart';
import 'package:fetu/features/failover/services/physical_connectivity_probe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ru = (host: '10.0.0.1', port: 443);
  const world = (host: '10.0.0.2', port: 443);

  /// [script] отдаёт ответ точки по номеру замера (с 0).
  NetworkRestrictionDetector build({
    required bool? Function(ProbePoint point, int round) script,
    bool captive = false,
    List<Duration>? waits,
    ForeignTlsProbe? tlsProbe,
  }) {
    var round = 0;
    var calls = 0;
    final probe = PhysicalConnectivityProbe(
      probePoint: (point, _) async {
        // Две группы опрашиваются в одном замере: меняем номер после обеих.
        final result = script(point, round);
        calls++;
        if (calls.isEven) round++;
        return result;
      },
      systemState: () async => null,
      captivePortal: () async => captive,
      networkPoints: const <ProbePoint>[],
      timeout: const Duration(milliseconds: 50),
      systemTimeout: const Duration(milliseconds: 50),
    );
    return NetworkRestrictionDetector(
      probe: probe,
      domesticPoints: const <ProbePoint>[ru],
      foreignPoints: const <ProbePoint>[world],
      confirmDelay: const Duration(seconds: 8),
      wait: (delay) async => waits?.add(delay),
      tlsProbe: tlsProbe,
    );
  }

  group('NetworkRestrictionDetector', () {
    test('зарубежные доступны — ограничения нет', () async {
      final detector = build(script: (point, _) => true);
      expect(await detector.assess(), NetworkRestriction.none);
    });

    test('TCP до зарубежных идёт, TLS с SNI рвётся — DPI-фильтрация', () async {
      final detector = build(
        script: (point, _) => true,
        tlsProbe: (point, _) async => false,
      );
      expect(await detector.assess(), NetworkRestriction.dpiFiltering);
    });

    test('TLS с SNI проходит — ограничения нет', () async {
      final detector = build(
        script: (point, _) => true,
        tlsProbe: (point, _) async => true,
      );
      expect(await detector.assess(), NetworkRestriction.none);
    });

    test('preflight не ждёт подтверждения белого списка', () async {
      final waits = <Duration>[];
      final detector = build(
        script: (point, _) => point == ru,
        waits: waits,
      );
      expect(
        await detector.assess(confirmWhitelist: false),
        NetworkRestriction.operatorWhitelist,
      );
      expect(waits, isEmpty);
    });

    test('российские живы, зарубежные нет — «белый список» после двух замеров',
        () async {
      final waits = <Duration>[];
      final detector = build(
        script: (point, _) => point == ru,
        waits: waits,
      );
      expect(await detector.assess(), NetworkRestriction.operatorWhitelist);
      expect(waits, [const Duration(seconds: 8)]);
    });

    test('одиночный сбой не объявляется ограничением', () async {
      final detector = build(
        // Первый замер: зарубежные молчат; второй: всё отвечает.
        script: (point, round) => round == 0 ? point == ru : true,
      );
      expect(await detector.assess(), NetworkRestriction.none);
    });

    test('молчит всё — интернета нет', () async {
      final detector = build(script: (point, _) => false);
      expect(await detector.assess(), NetworkRestriction.noInternet);
    });

    test('портал авторизации — выводов не делаем', () async {
      final detector = build(script: (point, _) => point == ru, captive: true);
      expect(await detector.assess(), NetworkRestriction.unknown);
    });

    test('не смогли измерить — unknown', () async {
      final detector = build(script: (point, _) => null);
      expect(await detector.assess(), NetworkRestriction.unknown);
    });

    test('встроенные точки делятся на российские и зарубежные без пересечений',
        () {
      final domestic = FailoverConstants.domesticProbePoints.toSet();
      final foreign = FailoverConstants.foreignProbePoints.toSet();
      expect(domestic, isNotEmpty);
      expect(foreign, isNotEmpty);
      expect(domestic.intersection(foreign), isEmpty);
      expect(
        FailoverConstants.referenceProbePoints.length,
        domestic.length + foreign.length,
      );
    });
  });
}
