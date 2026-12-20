import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

DiagnosticSnapshot _snapshot({
  ConnectionState state = ConnectionState.connected,
}) =>
    DiagnosticSnapshot(
      tunnelMode: 'mock',
      connectionState: state,
      activeSplitRules: 3,
      totalSplitRules: 4,
    );

void main() {
  group('DiagnosticsController', () {
    test('refresh собирает отчёт и уведомляет слушателей', () {
      final controller = DiagnosticsController(
        builder: DiagnosticReportBuilder(snapshotProvider: _snapshot),
        probe: RealDelayProbe(
          probeImpl: (_, __) async => const Duration(milliseconds: 42),
        ),
        isTunnelActive: () => true,
      )..refresh();

      var notified = 0;
      controller.addListener(() => notified++);

      expect(controller.report, isNotNull);
      expect(
        controller.report!.snapshot.connectionState,
        ConnectionState.connected,
      );

      controller.refresh();
      expect(notified, greaterThan(0));
    });

    test('measureRealDelay пропускается без активного туннеля', () async {
      final controller = DiagnosticsController(
        builder: DiagnosticReportBuilder(snapshotProvider: _snapshot),
        probe: RealDelayProbe(
          probeImpl: (_, __) async => const Duration(milliseconds: 99),
        ),
        isTunnelActive: () => false,
      );

      final measured = await controller.measureRealDelay();

      expect(measured, isFalse);
      expect(controller.realDelayMs, isNull);
    });

    test('measureRealDelay сохраняет результат зонда', () async {
      final controller = DiagnosticsController(
        builder: DiagnosticReportBuilder(snapshotProvider: _snapshot),
        probe: RealDelayProbe(
          probeImpl: (_, __) async => const Duration(milliseconds: 42),
        ),
        isTunnelActive: () => true,
      );

      final measured = await controller.measureRealDelay();

      expect(measured, isTrue);
      expect(controller.realDelayMs, 42);
      expect(controller.report!.realDelayMs, 42);
      expect(controller.isProbing, isFalse);
    });

    test(
        'неудачный зонд: measured = true, результат null и lastProbeFailed = true',
        () async {
      final controller = DiagnosticsController(
        builder: DiagnosticReportBuilder(snapshotProvider: _snapshot),
        probe: RealDelayProbe(probeImpl: (_, __) async => null),
        isTunnelActive: () => true,
      );

      expect(controller.isTunnelActive, isTrue);
      expect(await controller.measureRealDelay(), isTrue);
      expect(controller.realDelayMs, isNull);
      expect(controller.lastProbeFailed, isTrue);
    });

    test(
        'обновляет снимок при изменении зависимостей и журнала без повторного '
        'запроса нативных логов', () async {
      var mode = RoutingMode.selective;
      var logCalls = 0;
      final dep = ValueNotifier<int>(0);
      addTearDown(dep.dispose);
      CoreEventLog.instance.clear();
      addTearDown(CoreEventLog.instance.clear);

      final controller = DiagnosticsController(
        builder: DiagnosticReportBuilder(
          snapshotProvider: () => DiagnosticSnapshot(
            tunnelMode: 'mock',
            connectionState: ConnectionState.connected,
            activeSplitRules: 0,
            totalSplitRules: 0,
            routingMode: mode,
          ),
        ),
        probe: RealDelayProbe(probeImpl: (_, __) async => null),
        isTunnelActive: () => true,
        eventLog: CoreEventLog.instance,
        nativeCoreLogsProvider: () async {
          logCalls++;
          return const <String>[];
        },
        snapshotDependencies: [dep],
      )..refresh();
      await Future<void>.delayed(Duration.zero);
      expect(logCalls, 1);
      expect(controller.report!.snapshot.routingMode, RoutingMode.selective);

      mode = RoutingMode.global;
      dep.value = 1;
      expect(controller.report!.snapshot.routingMode, RoutingMode.global);
      expect(logCalls, 1);

      mode = RoutingMode.smart;
      CoreEventLog.instance.record(
        'tunnel',
        CoreLogLevel.info,
        'state=connected',
      );
      expect(controller.report!.snapshot.routingMode, RoutingMode.smart);
      expect(logCalls, 1);

      controller.dispose();
      dep.value = 2;
      expect(controller.report!.snapshot.routingMode, RoutingMode.smart);
    });

    test('без слушателей отчёт не пересобирается до чтения', () {
      var builds = 0;
      var mode = RoutingMode.selective;
      final dep = ValueNotifier<int>(0);
      addTearDown(dep.dispose);

      final controller = DiagnosticsController(
        builder: DiagnosticReportBuilder(
          snapshotProvider: () {
            builds++;
            return DiagnosticSnapshot(
              tunnelMode: 'mock',
              connectionState: ConnectionState.connected,
              activeSplitRules: 0,
              totalSplitRules: 0,
              routingMode: mode,
            );
          },
        ),
        probe: RealDelayProbe(probeImpl: (_, __) async => null),
        isTunnelActive: () => true,
        snapshotDependencies: [dep],
      );

      // Панель диагностики закрыта: тики зависимостей только помечают отчёт.
      mode = RoutingMode.global;
      dep.value = 1;
      dep.value = 2;
      expect(builds, 0);

      // Первое чтение собирает актуальный снимок.
      expect(controller.report!.snapshot.routingMode, RoutingMode.global);
      expect(builds, 1);
      controller.dispose();
    });

    test('успешный замер Real-Delay сбрасывается после отключения туннеля',
        () async {
      var active = true;
      final controller = DiagnosticsController(
        builder: DiagnosticReportBuilder(snapshotProvider: _snapshot),
        probe: RealDelayProbe(
          probeImpl: (_, __) async => const Duration(milliseconds: 42),
        ),
        isTunnelActive: () => active,
      );

      expect(await controller.measureRealDelay(), isTrue);
      expect(controller.realDelayMs, 42);
      expect(controller.report!.realDelayMs, 42);

      active = false;
      controller.refresh();
      expect(controller.realDelayMs, isNull);
      expect(controller.lastProbeFailed, isFalse);
      expect(controller.report!.realDelayMs, isNull);
      controller.dispose();
    });
  });
}
