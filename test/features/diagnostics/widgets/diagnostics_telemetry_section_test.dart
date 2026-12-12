import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/models/tunnel_core.dart';
import 'package:fetu/features/connection/models/tunnel_core_choice.dart';
import 'package:fetu/features/connection/models/tunnel_core_journal_summary.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/diagnostics/widgets/diagnostics_telemetry_section.dart';
import 'package:fetu/features/settings/models/ui_experience_mode.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

DiagnosticSnapshot _snapshot({
  String tunnelMode = 'real',
  vpn.ConnectionState connectionState = vpn.ConnectionState.connected,
  TunnelCore? tunnelCore,
  TunnelCoreChoiceReason? tunnelCoreReason,
  TunnelCoreJournalSummary? coreJournal,
}) =>
    DiagnosticSnapshot(
      uiMode: UiExperienceMode.advanced,
      tunnelMode: tunnelMode,
      connectionState: connectionState,
      activeSplitRules: 0,
      totalSplitRules: 0,
      tunnelCore: tunnelCore,
      tunnelCoreReason: tunnelCoreReason,
      coreJournal: coreJournal,
    );

Widget _host(DiagnosticSnapshot snapshot) => MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ru'), Locale('en')],
      locale: const Locale('ru'),
      home: Scaffold(
        body: ChangeNotifierProvider<DiagnosticsController>(
          create: (_) => DiagnosticsController(
            builder: DiagnosticReportBuilder(snapshotProvider: () => snapshot),
            probe: RealDelayProbe(probeImpl: (_, __) async => null),
            isTunnelActive: () => true,
          )..refresh(),
          child: const SingleChildScrollView(
            child: DiagnosticsTelemetrySection(),
          ),
        ),
      ),
    );

void main() {
  final ru = AppLocalizationsRu();

  testWidgets('отказ shoes объяснён рядом с ядром сессии', (tester) async {
    await tester.pumpWidget(
      _host(
        _snapshot(
          tunnelCore: TunnelCore.singBox,
          tunnelCoreReason: TunnelCoreChoiceReason.unsupportedRouting,
        ),
      ),
    );

    expect(
      find.text(
        ru.telemetryTunnelCoreValue(
          'sing-box',
          ru.coreReasonUnsupportedRouting,
        ),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('норма и выбор для следующего подключения идут без пояснений',
      (tester) async {
    await tester.pumpWidget(
      _host(
        _snapshot(
          tunnelCore: TunnelCore.shoes,
          tunnelCoreReason: TunnelCoreChoiceReason.preferred,
        ),
      ),
    );
    expect(find.text('shoes'), findsOneWidget);

    // Сессии нет: показано ядро следующего подключения, причина не выдумана.
    // Экран пересоздаём целиком: иначе поставщик отдаст прежний контроллер.
    await tester.pumpWidget(const SizedBox());
    // Сессии нет: это ещё не факт, а выбор для следующего подключения.
    await tester.pumpWidget(
      _host(
        _snapshot(
          connectionState: vpn.ConnectionState.disconnected,
          tunnelCore: TunnelCore.shoes,
        ),
      ),
    );
    expect(find.text(ru.telemetryTunnelCoreNext('shoes')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('журнал появляется только после первого подключения',
      (tester) async {
    await tester.pumpWidget(_host(_snapshot(tunnelCore: TunnelCore.shoes)));
    expect(find.text(ru.telemetryCoreChoices), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _host(
        _snapshot(
          tunnelCore: TunnelCore.shoes,
          coreJournal: TunnelCoreJournalSummary(
            counts: {
              const TunnelCoreChoice(
                TunnelCore.shoes,
                TunnelCoreChoiceReason.preferred,
              ): 3,
              const TunnelCoreChoice.fallback(
                TunnelCoreChoiceReason.unsupportedRouting,
              ): 7,
            },
          ),
        ),
      ),
    );

    expect(find.text(ru.telemetryCoreChoices), findsOneWidget);
    expect(find.text('sing-box: 7 · shoes: 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('тестовый туннель не выдаётся за настоящее ядро', (tester) async {
    await tester.pumpWidget(
      _host(_snapshot(tunnelMode: 'mock', tunnelCore: TunnelCore.shoes)),
    );

    expect(find.text(ru.tunnelModeMock), findsOneWidget);
    expect(find.text('shoes'), findsNothing);
  });
}
