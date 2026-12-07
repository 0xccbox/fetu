import 'dart:async';

import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart'
    as vpn_state;
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/exit_ip_probe.dart';
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/connection/widgets/home_app_bar.dart';
import 'package:fetu/features/connection/widgets/home_protection_banner.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/ui_experience_mode.dart';
import 'package:fetu/features/settings/screens/settings_screen.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/settings/widgets/settings_value_pill.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';
import '../../../mocks/mock_vpn_method_channel.dart';

void main() {
  const deNode = ServerNode(
    id: 'de-1',
    name: 'Berlin-01',
    countryCode: 'DE',
    address: '198.51.100.10',
    protocol: ProtocolType.hysteria2,
    config: {'port': 443, 'password': 'pw'},
  );

  Future<
      ({
        TestStorage storage,
        SettingsController settings,
        StrictIsolationCoordinator strict,
        ConnectionController connection,
        VpnConnectionService vpn,
        MockVpnMethodChannel channel,
        ThemeController theme,
        SplitTunnelController split,
        DiagnosticsController diag,
      })> createEnv({
    String traceBody = 'ip=203.0.113.42\nloc=DE\n',
    MockVpnMethodChannel? mockChannel,
  }) async {
    final storage = TestStorage();
    final theme = ThemeController(storage);
    await theme.initialize();
    final channel = mockChannel ?? MockVpnMethodChannel();
    late VpnConnectionService vpn;
    late StrictIsolationCoordinator strict;

    final settings = SettingsController(
      service: SettingsService(storage: storage),
      onKillSwitchApplied: (v) => vpn.setKillSwitchEnabled(v),
      onStrictIsolationApplied: (s) => strict.applySettings(s),
    );
    await settings.initialize();

    vpn = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
      killSwitchEnabled: () => settings.effectiveKillSwitchEnabled,
      connectivityVerifier: TunnelConnectivityVerifier(
        probe: (_) async => true,
        attempts: 1,
        retryDelay: Duration.zero,
      ),
      latencyFirstDelay: const Duration(hours: 1),
    );
    final connection = ConnectionController(vpn);
    final failover = FailoverOrchestrator(
      healthMonitor: ProtocolHealthMonitor(
        healthProbe: (_) async => true,
        canaryProbe: (_, __) async => true,
      ),
    );
    strict = StrictIsolationCoordinator(
      settings: settings,
      vpnService: vpn,
      connection: connection,
      failover: failover,
      exitProbe: ExitIpProbe(traceFetcher: (_, __) async => traceBody),
    )..start();

    final split = SplitTunnelController(storage: storage);
    final diag = DiagnosticsController(
      probe: RealDelayProbe(),
      builder: DiagnosticReportBuilder(
        snapshotProvider: () => const DiagnosticSnapshot(
          uiMode: UiExperienceMode.simple,
          tunnelMode: 'mock',
          connectionState: vpn_state.ConnectionState.disconnected,
          activeSplitRules: 0,
          totalSplitRules: 0,
        ),
      ),
      isTunnelActive: () => false,
    );

    return (
      storage: storage,
      settings: settings,
      strict: strict,
      connection: connection,
      vpn: vpn,
      channel: channel,
      theme: theme,
      split: split,
      diag: diag,
    );
  }

  Widget wrapRu({
    required SettingsController settings,
    required StrictIsolationCoordinator strict,
    required ConnectionController connection,
    required ThemeController theme,
    required SplitTunnelController split,
    required DiagnosticsController diag,
    PreferredSizeWidget? appBar,
    required Widget body,
  }) =>
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsController>.value(value: settings),
          ChangeNotifierProvider<StrictIsolationCoordinator>.value(
            value: strict,
          ),
          ChangeNotifierProvider<ConnectionController>.value(value: connection),
          ChangeNotifierProvider<ThemeController>.value(value: theme),
          ChangeNotifierProvider<SplitTunnelController>.value(value: split),
          ChangeNotifierProvider<DiagnosticsController>.value(value: diag),
        ],
        child: MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(appBar: appBar, body: body),
        ),
      );

  testWidgets(
      'HomeAppBar открывает поповер строгой изоляции без Text внутри AppBar',
      (tester) async {
    final env = await createEnv();
    addTearDown(env.channel.dispose);

    await tester.pumpWidget(
      wrapRu(
        settings: env.settings,
        strict: env.strict,
        connection: env.connection,
        theme: env.theme,
        split: env.split,
        diag: env.diag,
        appBar: const HomeAppBar(),
        body: const SizedBox.shrink(),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: find.byType(AppBar), matching: find.byType(Text)),
      findsNothing,
    );

    await tester.tap(find.byTooltip('Строгая изоляция'));
    await tester.pumpAndSettle();

    expect(find.text('Изоляция выключена'), findsOneWidget);
    expect(find.text('Только через VPN'), findsOneWidget);
    expect(find.text('Закрыть домашнюю сеть'), findsOneWidget);
    expect(find.text('Следить за адресом'), findsOneWidget);

    await tester.tap(find.text('Только через VPN'));
    await tester.pumpAndSettle();
    expect(env.settings.strictIsolationEnabled, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    env.strict.dispose();
    env.connection.dispose();
  });

  testWidgets('SettingsScreen отображает Строгую изоляцию и обновляет капсулу',
      (tester) async {
    final env = await createEnv();
    addTearDown(env.channel.dispose);

    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      wrapRu(
        settings: env.settings,
        strict: env.strict,
        connection: env.connection,
        theme: env.theme,
        split: env.split,
        diag: env.diag,
        body: const SettingsScreen(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Защита и приватность'));
    await tester.pumpAndSettle();

    expect(find.text('Строгая изоляция'), findsOneWidget);
    expect(
      find.widgetWithText(SettingsValuePill, 'Выкл.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Строгая изоляция'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Только через VPN'));
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(SettingsValuePill, 'Активна'),
      findsOneWidget,
    );
    expect(find.widgetWithText(SettingsValuePill, 'Выкл'), findsNothing);
    expect(find.widgetWithText(SettingsValuePill, 'Вкл'), findsOneWidget);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kill Switch'));
    await tester.pumpAndSettle();
    expect(find.text('Удерживается строгой изоляцией'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    env.strict.dispose();
    env.connection.dispose();
  });

  testWidgets(
      'StrictIsolationPopover честно предупреждает когда системный Kill Switch недоступен',
      (tester) async {
    final env = await createEnv(mockChannel: _UnsupportedKsChannel());
    addTearDown(env.channel.dispose);

    await tester.pumpWidget(
      wrapRu(
        settings: env.settings,
        strict: env.strict,
        connection: env.connection,
        theme: env.theme,
        split: env.split,
        diag: env.diag,
        appBar: const HomeAppBar(),
        body: const SizedBox.shrink(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Строгая изоляция'));
    await tester.pumpAndSettle();

    expect(find.text('Системный Kill Switch'), findsOneWidget);
    expect(find.text('Нужна системная служба'), findsOneWidget);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      wrapRu(
        settings: env.settings,
        strict: env.strict,
        connection: env.connection,
        theme: env.theme,
        split: env.split,
        diag: env.diag,
        body: const SettingsScreen(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Защита и приватность'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kill Switch'));
    await tester.pumpAndSettle();
    expect(find.text('Нужна системная служба'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    env.strict.dispose();
    env.connection.dispose();
  });

  testWidgets(
      'HomeProtectionBanner показывает смену выходного IP и позволяет подтвердить новый адрес',
      (tester) async {
    var trace = 'ip=203.0.113.10\nloc=DE\n';
    final storage = TestStorage();
    final theme = ThemeController(storage);
    await theme.initialize();
    final channel = MockVpnMethodChannel();
    late VpnConnectionService vpn;
    late StrictIsolationCoordinator strict;

    final settings = SettingsController(
      service: SettingsService(storage: storage),
      onKillSwitchApplied: (v) => vpn.setKillSwitchEnabled(v),
      onStrictIsolationApplied: (s) => strict.applySettings(s),
    );
    await settings.initialize();
    vpn = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
      killSwitchEnabled: () => settings.effectiveKillSwitchEnabled,
      connectivityVerifier: TunnelConnectivityVerifier(
        probe: (_) async => true,
        attempts: 1,
        retryDelay: Duration.zero,
      ),
      latencyFirstDelay: const Duration(hours: 1),
    );
    final connection = ConnectionController(vpn);
    final failover = FailoverOrchestrator(
      healthMonitor: ProtocolHealthMonitor(
        healthProbe: (_) async => true,
        canaryProbe: (_, __) async => true,
      ),
    );
    strict = StrictIsolationCoordinator(
      settings: settings,
      vpnService: vpn,
      connection: connection,
      failover: failover,
      exitProbe: ExitIpProbe(traceFetcher: (_, __) async => trace),
    )..start();

    addTearDown(() {
      strict.dispose();
      connection.dispose();
      channel.dispose();
    });

    await settings.setStrictIsolationEnabled(true);
    unawaited(connection.connect(deNode, fallbackNodes: const [deNode]));
    await tester.pump(const Duration(milliseconds: 200));

    trace = 'ip=198.51.100.55\nloc=NL\n';
    unawaited(strict.verifyExitIp());
    await tester.pump(const Duration(milliseconds: 50));

    final split = SplitTunnelController(storage: storage);
    final diag = DiagnosticsController(
      probe: RealDelayProbe(),
      builder: DiagnosticReportBuilder(
        snapshotProvider: () => const DiagnosticSnapshot(
          uiMode: UiExperienceMode.simple,
          tunnelMode: 'mock',
          connectionState: vpn_state.ConnectionState.error,
          activeSplitRules: 0,
          totalSplitRules: 0,
        ),
      ),
      isTunnelActive: () => false,
    );

    await tester.pumpWidget(
      wrapRu(
        settings: settings,
        strict: strict,
        connection: connection,
        theme: theme,
        split: split,
        diag: diag,
        body: const HomeProtectionBanner(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Выходной адрес изменился'), findsOneWidget);
    expect(find.textContaining('DE (203.0.•.10)'), findsOneWidget);
    expect(find.textContaining('NL (198.51.•.55)'), findsOneWidget);
    expect(find.text('Подтвердить новый адрес'), findsOneWidget);

    await tester.tap(find.text('Подтвердить новый адрес'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(strict.ipMismatch, isNull);
    expect(find.text('Выходной адрес изменился'), findsNothing);
    expect(vpn.currentState, vpn_state.ConnectionState.connected);
    expect(strict.pinnedExit?.countryCode, 'NL');

    // Снова ловим смену IP и проверяем кнопку «Отключиться и открыть сеть».
    trace = 'ip=198.51.100.88\nloc=FR\n';
    unawaited(strict.verifyExitIp());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('Выходной адрес изменился'), findsOneWidget);

    await tester.tap(find.text('Отключиться и открыть сеть'));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(vpn.currentState, vpn_state.ConnectionState.disconnected);
    expect(strict.ipMismatch, isNull);
    await tester.pump();
  });
}

class _UnsupportedKsChannel extends MockVpnMethodChannel {
  @override
  bool get supportsPostCrashKillSwitch => false;
}
