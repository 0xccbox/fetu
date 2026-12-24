import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/diagnostics/widgets/diagnostics_core_log_section.dart';
import 'package:fetu/features/diagnostics/widgets/diagnostics_report_section.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

DiagnosticSnapshot _snapshot() => const DiagnosticSnapshot(
      tunnelMode: 'real',
      connectionState: vpn.ConnectionState.connected,
      activeSplitRules: 0,
      totalSplitRules: 0,
    );

void main() {
  final ru = AppLocalizationsRu();

  testWidgets('копирование отчёта и лога идёт через буфер обмена',
      (tester) async {
    final copies = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments;
        if (args is Map) {
          copies.add(args['text'] as String? ?? '');
        }
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final controller = DiagnosticsController(
      builder: DiagnosticReportBuilder(snapshotProvider: _snapshot),
      probe: RealDelayProbe(probeImpl: (_, __) async => null),
      isTunnelActive: () => true,
      nativeCoreLogsProvider: () async => ['core_warn:handshake_timeout'],
    );
    await controller.refreshCoreLogs();

    await tester.pumpWidget(
      MaterialApp(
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
            child: const SingleChildScrollView(
              child: Column(
                children: [
                  DiagnosticsReportSection(),
                  DiagnosticsCoreLogSection(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text(ru.reportCopy));
    await tester.pump();
    expect(copies, isNotEmpty);
    expect(copies.last, isNotEmpty);

    await tester.tap(find.text(ru.diagnosticsCoreLogCopy));
    await tester.pump();
    expect(copies.last, contains('[native]'));
    expect(tester.takeException(), isNull);
  });
  testWidgets('сбой системного share копирует отчёт в буфер без исключения',
      (tester) async {
    final copies = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments;
        if (args is Map) {
          copies.add(args['text'] as String? ?? '');
        }
      }
      return null;
    });
    const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
    messenger.setMockMethodCallHandler(shareChannel, (call) async {
      throw PlatformException(
        code: 'UNAVAILABLE',
        message: 'No share target on this device',
      );
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      messenger.setMockMethodCallHandler(shareChannel, null);
    });

    final controller = DiagnosticsController(
      builder: DiagnosticReportBuilder(snapshotProvider: _snapshot),
      probe: RealDelayProbe(probeImpl: (_, __) async => null),
      isTunnelActive: () => true,
    );
    addTearDown(controller.dispose);
    await controller.refreshCoreLogs();

    await tester.pumpWidget(
      MaterialApp(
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
            child: const SingleChildScrollView(
              child: DiagnosticsReportSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text(ru.reportShare));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(copies, isNotEmpty);
    expect(copies.last, contains(ru.reportLineCore('sing-box')));
    expect(find.text(ru.reportCopied), findsOneWidget);
  });
}
