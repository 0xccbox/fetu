import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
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
}) =>
    DiagnosticSnapshot(
      uiMode: UiExperienceMode.advanced,
      tunnelMode: tunnelMode,
      connectionState: connectionState,
      activeSplitRules: 0,
      totalSplitRules: 0,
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

  testWidgets('реальный режим отображает sing-box в строке ядра',
      (tester) async {
    await tester.pumpWidget(_host(_snapshot()));

    expect(find.text('sing-box'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('тестовый туннель не выдаётся за настоящее ядро', (tester) async {
    await tester.pumpWidget(_host(_snapshot(tunnelMode: 'mock')));

    expect(find.text(ru.tunnelModeMock), findsOneWidget);
    expect(find.text('sing-box'), findsNothing);
  });
}
