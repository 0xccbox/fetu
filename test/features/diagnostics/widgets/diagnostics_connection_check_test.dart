import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/diagnostics/widgets/diagnostics_connection_check.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final ru = AppLocalizationsRu();

  testWidgets('успешный замер не остаётся зелёным после отключения VPN',
      (tester) async {
    var active = true;
    final controller = DiagnosticsController(
      builder: DiagnosticReportBuilder(
        snapshotProvider: () => const DiagnosticSnapshot(
          tunnelMode: 'real',
          connectionState: vpn.ConnectionState.connected,
          activeSplitRules: 0,
          totalSplitRules: 0,
        ),
      ),
      probe: RealDelayProbe(
        probeImpl: (_, __) async => const Duration(milliseconds: 42),
      ),
      isTunnelActive: () => active,
    );
    addTearDown(controller.dispose);

    await tester.runAsync(controller.measureRealDelay);

    await tester.pumpWidget(
      ChangeNotifierProvider<DiagnosticsController>.value(
        value: controller,
        child: const MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [Locale('ru'), Locale('en')],
          locale: Locale('ru'),
          home: Scaffold(
            body: SingleChildScrollView(
              child: DiagnosticsConnectionCheck(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(ru.realDelaySuccess), findsOneWidget);
    expect(find.text(ru.realDelayValue(42)), findsOneWidget);
    expect(find.text(ru.realDelayRecheck), findsOneWidget);

    active = false;
    controller.refresh();
    await tester.pumpAndSettle();

    expect(find.text(ru.realDelayNoTunnel), findsOneWidget);
    expect(find.text(ru.realDelaySuccess), findsNothing);
    expect(find.text(ru.realDelayValue(42)), findsNothing);
    expect(find.text(ru.realDelayRecheck), findsNothing);
    expect(find.text(ru.realDelayMeasure), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
