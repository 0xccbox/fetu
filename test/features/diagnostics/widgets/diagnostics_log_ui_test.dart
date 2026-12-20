import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/diagnostics/widgets/diagnostics_core_log_section.dart';
import 'package:fetu/features/diagnostics/widgets/diagnostics_panel.dart';
import 'package:fetu/features/diagnostics/widgets/diagnostics_report_section.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

DiagnosticSnapshot _snapshot() => const DiagnosticSnapshot(
      tunnelMode: 'real',
      connectionState: vpn.ConnectionState.connected,
      activeSplitRules: 0,
      totalSplitRules: 0,
    );

Widget _host(DiagnosticsController controller, Widget child) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('ru'), Locale('en')],
    locale: const Locale('ru'),
    home: Scaffold(
      body: ChangeNotifierProvider<DiagnosticsController>.value(
        value: controller,
        child: SingleChildScrollView(child: child),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final ru = AppLocalizationsRu();

  testWidgets(
      'журнал: последние записи понятными строками, остальные — по кнопке',
      (tester) async {
    final log = CoreEventLog()
      ..record(
        'tunnel',
        CoreLogLevel.info,
        'state=connected',
        at: DateTime(2026, 1, 1, 10, 0, 1),
      )
      ..record(
        'failover',
        CoreLogLevel.error,
        'raw',
        at: DateTime(2026, 1, 1, 10, 0, 2),
      )
      ..record(
        'strict_isolation',
        CoreLogLevel.info,
        'exit_confirmed ',
        at: DateTime(2026, 1, 1, 10, 0, 3),
      )
      ..record(
        'tunnel',
        CoreLogLevel.warn,
        'state=error',
        at: DateTime(2026, 1, 1, 10, 0, 4),
      )
      ..record(
        'auto_connect',
        CoreLogLevel.info,
        'auto_connect_started',
        at: DateTime(2026, 1, 1, 10, 0, 5),
      )
      ..record(
        'startup',
        CoreLogLevel.error,
        'init_failed',
        at: DateTime(2026, 1, 1, 10, 0, 6),
      );

    final controller = DiagnosticsController(
      builder: DiagnosticReportBuilder(snapshotProvider: _snapshot),
      probe: RealDelayProbe(probeImpl: (_, __) async => null),
      isTunnelActive: () => true,
      eventLog: log,
      nativeCoreLogsProvider: () async => [
        'error: route failed 10.0.0.1',
        'warn: handshake timeout 10.0.0.2',
      ],
    );
    addTearDown(controller.dispose);
    await controller.refreshCoreLogs();

    await tester.pumpWidget(
      _host(controller, const DiagnosticsCoreLogSection()),
    );
    await tester.pumpAndSettle();

    // По умолчанию — только 4 самые свежие записи (от новых к старым).
    expect(find.text(ru.diagnosticsEventInitFailed), findsOneWidget);
    expect(find.text(ru.diagnosticsEventAutoConnectStarted), findsOneWidget);
    expect(find.text(ru.diagnosticsEventTunnelError), findsOneWidget);
    expect(find.text(ru.diagnosticsEventExitConfirmed), findsOneWidget);
    expect(find.text(ru.diagnosticsEventChannelsExhausted), findsNothing);
    expect(find.text(ru.diagnosticsEventTunnelConnected), findsNothing);
    // Строки ядра не вытесняют события из первого экрана журнала.
    expect(find.text(ru.diagnosticsEventCoreError), findsNothing);
    expect(find.text(ru.diagnosticsEventCoreWarning), findsNothing);
    expect(find.textContaining('10:00:06'), findsOneWidget);
    expect(find.text(ru.diagnosticsLogShowAll(8)), findsOneWidget);

    // Кнопки действий стоят выше списка записей.
    final copyTop = tester.getTopLeft(find.text(ru.diagnosticsCoreLogCopy)).dy;
    final firstRowTop =
        tester.getTopLeft(find.text(ru.diagnosticsEventInitFailed)).dy;
    expect(copyTop, lessThan(firstRowTop));

    await tester.ensureVisible(find.text(ru.diagnosticsLogShowAll(8)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ru.diagnosticsLogShowAll(8)));
    await tester.pumpAndSettle();

    expect(find.text(ru.diagnosticsEventChannelsExhausted), findsOneWidget);
    expect(find.text(ru.diagnosticsEventTunnelConnected), findsOneWidget);
    expect(find.text(ru.diagnosticsEventCoreError), findsOneWidget);
    expect(find.text(ru.diagnosticsEventCoreWarning), findsOneWidget);
    expect(find.text(ru.diagnosticsEventExitConfirmed), findsNWidgets(1));
    expect(find.text(ru.diagnosticsLogCollapse), findsOneWidget);

    await tester.ensureVisible(find.text(ru.diagnosticsLogCollapse));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ru.diagnosticsLogCollapse));
    await tester.pumpAndSettle();
    expect(find.text(ru.diagnosticsEventChannelsExhausted), findsNothing);
    expect(find.text(ru.diagnosticsEventCoreError), findsNothing);
    expect(find.text(ru.diagnosticsLogShowAll(8)), findsOneWidget);
  });

  testWidgets('отчёт: действия сверху, длинный текст — по желанию',
      (tester) async {
    final controller = DiagnosticsController(
      builder: DiagnosticReportBuilder(
        snapshotProvider: _snapshot,
        appVersion: '1.7.0+34',
      ),
      probe: RealDelayProbe(probeImpl: (_, __) async => null),
      isTunnelActive: () => true,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _host(controller, const DiagnosticsReportSection()),
    );
    await tester.pumpAndSettle();

    expect(find.text(ru.reportCopy), findsOneWidget);
    expect(find.text(ru.reportShare), findsOneWidget);
    expect(find.text(ru.diagnosticsReportShow), findsOneWidget);
    expect(find.byType(SelectableText), findsNothing);

    // Действия идут раньше переключателя текста.
    final copyTop = tester.getTopLeft(find.text(ru.reportCopy)).dy;
    final toggleTop = tester.getTopLeft(find.text(ru.diagnosticsReportShow)).dy;
    expect(copyTop, lessThan(toggleTop));

    await tester.ensureVisible(find.text(ru.diagnosticsReportShow));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ru.diagnosticsReportShow));
    await tester.pumpAndSettle();

    expect(find.text(ru.diagnosticsReportHide), findsOneWidget);
    final preview = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(preview.data, contains('Fetu 1.7.0+34'));
    expect(preview.data, contains(ru.reportLineTunnelNoProtocol('Подключено')));

    await tester.ensureVisible(find.text(ru.diagnosticsReportHide));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ru.diagnosticsReportHide));
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsNothing);
  });

  testWidgets('панель диагностики при появлении обновляет журнал ядра',
      (tester) async {
    var loads = 0;
    final controller = DiagnosticsController(
      builder: DiagnosticReportBuilder(snapshotProvider: _snapshot),
      probe: RealDelayProbe(probeImpl: (_, __) async => null),
      isTunnelActive: () => true,
      nativeCoreLogsProvider: () async {
        loads++;
        return ['warn: handshake timeout 10.0.0.1'];
      },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_host(controller, const DiagnosticsPanel()));
    await tester.pumpAndSettle();

    expect(loads, 1);
    expect(find.byType(SensitiveContent), findsOneWidget);
    expect(find.text(ru.diagnosticsEventCoreWarning), findsOneWidget);
    // В интерфейсе нет сырых строк нативного лога и адресов.
    expect(find.textContaining('handshake'), findsNothing);
    expect(find.textContaining('10.0.0.1'), findsNothing);
    // Строка для копирования при этом остаётся машинной и обезличенной.
    expect(controller.formattedLogLines.join('\n'), contains('core_warning'));
    expect(
      controller.formattedLogLines.join('\n'),
      isNot(contains('10.0.0.1')),
    );
  });
}
