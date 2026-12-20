import 'package:fetu/features/connection/models/connection_metrics.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/diagnostics/widgets/diagnostics_telemetry_section.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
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

    // Сначала видны только главные данные, технические — по кнопке.
    expect(find.text('sing-box'), findsNothing);
    await tester.tap(find.text(ru.telemetryDetailsShow));
    await tester.pumpAndSettle();
    expect(find.text('sing-box'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('тестовый туннель не выдаётся за настоящее ядро', (tester) async {
    await tester.pumpWidget(_host(_snapshot(tunnelMode: 'mock')));

    await tester.tap(find.text(ru.telemetryDetailsShow));
    await tester.pumpAndSettle();
    expect(find.text(ru.tunnelModeMock), findsOneWidget);
    expect(find.text('sing-box'), findsNothing);
  });

  testWidgets('320dp + textScaler 2.0: метрики и все параметры без overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const snapshot = DiagnosticSnapshot(
      tunnelMode: 'real',
      connectionState: vpn.ConnectionState.connected,
      platformLabel: 'Android',
      protocol: ProtocolType.hysteria2,
      metrics: ConnectionMetrics(
        downloadSpeed: 4915,
        uploadSpeed: 512,
        connectionDuration: 804,
        latency: 247,
      ),
      routingMode: RoutingMode.smart,
      activeSplitRules: 2,
      totalSplitRules: 3,
      networkKind: NetworkKind.ethernet,
      providerName: 'Очень длинное имя провайдера для проверки переноса',
      subscriptionNodeCount: 123,
    );
    final controller = DiagnosticsController(
      builder: DiagnosticReportBuilder(snapshotProvider: () => snapshot),
      probe: RealDelayProbe(probeImpl: (_, __) async => null),
      isTunnelActive: () => true,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<DiagnosticsController>.value(
        value: controller,
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('ru'), Locale('en')],
          locale: const Locale('ru'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2.0),
            ),
            child: child!,
          ),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: DiagnosticsTelemetrySection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(ru.telemetryDownload), findsOneWidget);
    expect(find.text(ru.telemetryDuration), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text(ru.telemetryDetailsShow));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ru.telemetryDetailsShow));
    await tester.pumpAndSettle();
    expect(find.text(ru.telemetryDetailsHide), findsOneWidget);
    expect(
      find.textContaining('Очень длинное имя провайдера'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
