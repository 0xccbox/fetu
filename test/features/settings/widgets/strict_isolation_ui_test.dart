import 'dart:async';

import 'package:fetu/core/di/modules/protection_template_controller.dart';
import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/core/di/modules/system_lockdown_controller.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/core/platform/windows/windows_vpn_channel.dart';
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
import 'package:fetu/features/settings/models/strict_isolation_status.dart';
import 'package:fetu/features/settings/screens/settings_screen.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/settings/widgets/protection_environment_chips.dart';
import 'package:fetu/features/settings/widgets/strict_isolation_status_card.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
        VpnMethodChannel channel,
        ThemeController theme,
        SplitTunnelController split,
        DiagnosticsController diag,
      })> createEnv({
    String traceBody = 'ip=203.0.113.42\nloc=DE\n',
    VpnMethodChannel? mockChannel,
    ExitIpProbe? exitProbe,
  }) async {
    final storage = TestStorage();
    final theme = ThemeController(storage);
    await theme.initialize();
    final channel = mockChannel ?? MockVpnMethodChannel();
    late VpnConnectionService vpn;
    late StrictIsolationCoordinator strict;
    late SettingsController settings;

    settings = SettingsController(
      service: SettingsService(storage: storage),
      onKillSwitchApplied: (v) => vpn.setKillSwitchEnabled(v),
      onStrictIsolationApplied: (s) => strict.applySettings(s),
      killSwitchSupported: () => vpn.isKillSwitchSupported,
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
      exitProbe:
          exitProbe ?? ExitIpProbe(traceFetcher: (_, __) async => traceBody),
    )..start();

    final split = SplitTunnelController(storage: storage);
    final diag = DiagnosticsController(
      probe: RealDelayProbe(),
      builder: DiagnosticReportBuilder(
        snapshotProvider: () => const DiagnosticSnapshot(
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
    SystemLockdownController? lockdown,
    ProtectionTemplateController? templates,
    PreferredSizeWidget? appBar,
    required Widget body,
  }) =>
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsController>.value(value: settings),
          ChangeNotifierProvider<StrictIsolationCoordinator>.value(
            value: strict,
          ),
          if (lockdown != null)
            ChangeNotifierProvider<SystemLockdownController>.value(
              value: lockdown,
            ),
          if (templates != null)
            ChangeNotifierProvider<ProtectionTemplateController>.value(
              value: templates,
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
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(appBar: appBar, body: body),
        ),
      );

  testWidgets(
      'HomeAppBar открывает единый конструктор из 3 переключателей без IPv6 и чипов',
      (tester) async {
    final env = await createEnv();
    final templates = ProtectionTemplateController(
      settings: env.settings,
      splitTunnel: env.split,
      isTunnelActive: () => env.strict.isTunnelConnected,
    );
    addTearDown(() {
      templates.dispose();
      env.channel.dispose();
    });

    await tester.pumpWidget(
      wrapRu(
        settings: env.settings,
        strict: env.strict,
        connection: env.connection,
        theme: env.theme,
        split: env.split,
        diag: env.diag,
        templates: templates,
        appBar: const HomeAppBar(),
        body: const SizedBox.shrink(),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: find.byType(AppBar), matching: find.byType(Text)),
      findsNothing,
    );

    await tester.tap(find.byTooltip('Защита и приватность'));
    await tester.pumpAndSettle();

    // Во всех режимах видны все 3 переключателя одного формата, без IPv6/чипов.
    expect(find.text('Режим: Местные напрямую'), findsOneWidget);
    expect(find.text('Защита от утечек'), findsOneWidget);
    expect(find.text('Следить за адресом'), findsOneWidget);
    expect(find.text('Скрыть от устройств в Wi-Fi'), findsOneWidget);
    expect(find.text('Дополнительно'), findsNothing);
    expect(find.text('Полная защита'), findsNothing);
    expect(find.text('Новые адреса (IPv6)'), findsNothing);
    expect(find.text('Если Fetu закроет телефон'), findsNothing);
    expect(find.byType(ProtectionEnvironmentChips), findsNothing);

    // Переключатели работают и вне «Максимума».
    await tester.tap(find.text('Следить за адресом'));
    await tester.tap(find.text('Скрыть от устройств в Wi-Fi'));
    await tester.pumpAndSettle();
    expect(env.settings.strictIsolationEnabled, isFalse);
    expect(env.settings.strictIsolationSettings.pinExitIpAlways, isTrue);
    expect(env.settings.strictIsolationSettings.blockLanAlways, isTrue);

    // В «Максимуме» нет мёртвой стрелки: защита от утечек показана ярким замкнутым тумблером.
    await env.settings.setStrictIsolationEnabled(true);
    await tester.pumpAndSettle();
    expect(env.settings.strictIsolationEnabled, isTrue);
    expect(find.text('Включено режимом «Максимум»'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
    expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
    expect(find.text('Дополнительно'), findsNothing);
    expect(find.text('Новые адреса (IPv6)'), findsNothing);
    expect(find.byType(ProtectionEnvironmentChips), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    env.strict.dispose();
    env.connection.dispose();
  });

  testWidgets(
      'Windows без службы честно просит установку «Для всех пользователей»',
      (tester) async {
    final standaloneChannel = WindowsVpnChannel(
      locateCore: () => null,
      isElevated: () => false,
    );
    final env = await createEnv(mockChannel: standaloneChannel);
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

    await tester.tap(find.byTooltip('Защита и приватность'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Нужна установка «Для всех пользователей» — запустите установщик Fetu ещё раз',
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    env.strict.dispose();
    env.connection.dispose();
  });

  testWidgets(
      'SettingsScreen показывает единые тумблеры защиты, блокирует IPv6 и удерживает Kill Switch при изоляции',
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

    expect(find.text('Защита от утечек'), findsOneWidget);
    expect(find.text('Следить за адресом'), findsOneWidget);
    expect(find.text('Скрыть от устройств в Wi-Fi'), findsOneWidget);
    expect(find.text('Полная защита'), findsOneWidget);
    expect(find.text('Новые адреса (IPv6)'), findsNothing);

    await tester.tap(find.text('Полная защита'));
    await tester.pumpAndSettle();

    expect(env.settings.strictIsolationEnabled, isTrue);
    expect(
      find.text('Включено режимом «Максимум»'),
      findsOneWidget,
    );
    expect(find.textContaining('Полная защита'), findsWidgets);

    // Технические строки и проверка окружения — в локальном блоке «Дополнительно».
    expect(find.text('Новые адреса (IPv6)'), findsNothing);
    unawaited(env.connection.connect(deNode, fallbackNodes: const [deNode]));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Дополнительно'));
    await tester.tap(find.text('Дополнительно'));
    await tester.pumpAndSettle();
    expect(find.text('Новые адреса (IPv6)'), findsOneWidget);
    expect(
      find.text('Отключено режимом «Максимум»'),
      findsOneWidget,
    );
    expect(find.text('Проверка адреса и окружения'), findsOneWidget);
    await tester.ensureVisible(find.text('Проверка адреса и окружения'));
    await tester.tap(find.text('Проверка адреса и окружения'));
    await tester.pumpAndSettle();
    expect(find.byType(ProtectionEnvironmentChips), findsOneWidget);
    expect(find.text('IP закреплён'), findsOneWidget);
    expect(find.text('Тип IP не указан'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    env.strict.dispose();
    env.connection.dispose();
  });

  testWidgets(
      'Kill Switch заблокирован и честно объясняет причину без системной службы',
      (tester) async {
    final env = await createEnv(mockChannel: _UnsupportedKsChannel());
    await env.settings.setKillSwitch(true); // Попытка включить без службы
    addTearDown(env.channel.dispose);

    expect(env.settings.killSwitchEnabled, isFalse);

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

    await tester.tap(find.byTooltip('Защита и приватность'));
    await tester.pumpAndSettle();

    expect(find.text('Не поддерживается на этой системе'), findsOneWidget);
    await tester.tap(find.text('Защита от утечек'));
    await tester.pumpAndSettle();
    expect(env.settings.killSwitchEnabled, isFalse);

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

    expect(find.text('Не поддерживается на этой системе'), findsOneWidget);
    await tester.tap(find.text('Защита от утечек'));
    await tester.pumpAndSettle();
    expect(env.settings.killSwitchEnabled, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    env.strict.dispose();
    env.connection.dispose();
  });

  testWidgets(
      'Windows без службы и Android Always-on корректно отображаются в защите',
      (tester) async {
    final standalone = WindowsVpnChannel(
      locateCore: () => null,
      isElevated: () => false,
    );
    final winEnv = await createEnv(mockChannel: standalone);
    addTearDown(winEnv.channel.dispose);

    await tester.pumpWidget(
      wrapRu(
        settings: winEnv.settings,
        strict: winEnv.strict,
        connection: winEnv.connection,
        theme: winEnv.theme,
        split: winEnv.split,
        diag: winEnv.diag,
        appBar: const HomeAppBar(),
        body: const SizedBox.shrink(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Защита и приватность'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Нужна установка «Для всех пользователей» — запустите установщик Fetu ещё раз',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    winEnv.strict.dispose();
    winEnv.connection.dispose();

    // Android с системной блокировкой Always-on отображает строку Android в обоих местах.
    final androidChannel = MockVpnMethodChannel()
      ..systemVpnLockdown = const VpnLockdownState(
        alwaysOn: true,
        lockdown: true,
      );
    final androidEnv = await createEnv(mockChannel: androidChannel);
    final lockdown = SystemLockdownController(channel: androidChannel);
    await lockdown.refresh();
    addTearDown(() {
      lockdown.dispose();
      androidEnv.channel.dispose();
    });

    // В щите строка Android видна сразу; в настройках — в «Дополнительно».
    await tester.pumpWidget(
      wrapRu(
        settings: androidEnv.settings,
        strict: androidEnv.strict,
        connection: androidEnv.connection,
        theme: androidEnv.theme,
        split: androidEnv.split,
        diag: androidEnv.diag,
        lockdown: lockdown,
        appBar: const HomeAppBar(),
        body: const SizedBox.shrink(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Защита и приватность'));
    await tester.pumpAndSettle();
    expect(find.text('Если Fetu закроет телефон'), findsNothing);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      wrapRu(
        settings: androidEnv.settings,
        strict: androidEnv.strict,
        connection: androidEnv.connection,
        theme: androidEnv.theme,
        split: androidEnv.split,
        diag: androidEnv.diag,
        lockdown: lockdown,
        body: const SettingsScreen(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Защита и приватность'));
    await tester.pumpAndSettle();
    expect(find.text('Если Fetu закроет телефон'), findsNothing);
    await tester.ensureVisible(find.text('Дополнительно'));
    await tester.tap(find.text('Дополнительно'));
    await tester.pumpAndSettle();
    expect(find.text('Если Fetu закроет телефон'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    androidEnv.strict.dispose();
    androidEnv.connection.dispose();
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
    late SettingsController settings;

    settings = SettingsController(
      service: SettingsService(storage: storage),
      onKillSwitchApplied: (v) => vpn.setKillSwitchEnabled(v),
      onStrictIsolationApplied: (s) => strict.applySettings(s),
      killSwitchSupported: () => vpn.isKillSwitchSupported,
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

    expect(find.text('Ваш адрес в интернете изменился'), findsOneWidget);
    expect(find.textContaining('DE (203.0.•.10)'), findsOneWidget);
    expect(find.textContaining('NL (198.51.•.55)'), findsOneWidget);
    expect(find.text('Подтвердить новый адрес'), findsOneWidget);

    await tester.tap(find.text('Подтвердить новый адрес'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(strict.ipMismatch, isNull);
    expect(find.text('Ваш адрес в интернете изменился'), findsNothing);
    expect(vpn.currentState, vpn_state.ConnectionState.connected);
    expect(strict.pinnedExit?.countryCode, 'NL');

    // Снова ловим смену IP и проверяем кнопку «Отключиться и открыть сеть».
    trace = 'ip=198.51.100.88\nloc=FR\n';
    unawaited(strict.verifyExitIp());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('Ваш адрес в интернете изменился'), findsOneWidget);

    await tester.tap(find.text('Отключиться и открыть сеть'));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(vpn.currentState, vpn_state.ConnectionState.disconnected);
    expect(strict.ipMismatch, isNull);
    await tester.pump();
  });

  testWidgets(
      'HomeAppBar работает без SettingsController и обновляет иконку при Kill Switch',
      (tester) async {
    final env = await createEnv();
    addTearDown(env.channel.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<StrictIsolationCoordinator>.value(
        value: env.strict,
        child: const MaterialApp(
          locale: Locale('ru'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(appBar: HomeAppBar(), body: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.shield_outlined), findsOneWidget);

    await env.settings.setKillSwitch(true);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.shield_rounded), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    env.strict.dispose();
    env.connection.dispose();
  });

  testWidgets(
      'StrictIsolationStatusCard приоритетно показывает Kill Switch Hold, честный текст mismatch без Kill Switch и Semantics бейджей',
      (tester) async {
    final env = await createEnv();
    addTearDown(env.channel.dispose);

    await env.settings.setStrictIsolationEnabled(true);
    unawaited(env.connection.connect(deNode, fallbackNodes: const [deNode]));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();

    // 1. Семантика карточки включает текст бейджей окружения.
    await tester.pumpWidget(
      wrapRu(
        settings: env.settings,
        strict: env.strict,
        connection: env.connection,
        theme: env.theme,
        split: env.split,
        diag: env.diag,
        body: StrictIsolationStatusCard(
          status: StrictIsolationStatus.resolve(
            enabled: true,
            isTunnelConnected: true,
            isChecking: false,
            hasMismatch: false,
            readiness: env.strict.readiness,
            includeEnvironmentWarnings: true,
          ),
          readiness: env.strict.readiness,
          showEnvironmentChips: true,
          onVerify: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final semanticsHandle = tester.ensureSemantics();
    final label =
        tester.getSemantics(find.byType(StrictIsolationStatusCard)).label;
    expect(label, contains('IP закреплён'));
    expect(label, isNot(contains('Тип IP не указан')));
    semanticsHandle.dispose();

    // 2. При включённой изоляции удержание Kill Switch не прячется за спокойным статусом.
    await tester.pumpWidget(
      wrapRu(
        settings: env.settings,
        strict: env.strict,
        connection: env.connection,
        theme: env.theme,
        split: env.split,
        diag: env.diag,
        body: StrictIsolationStatusCard(
          status: StrictIsolationStatus.resolve(
            enabled: true,
            isTunnelConnected: false,
            isChecking: false,
            hasMismatch: false,
            readiness: null,
          ),
          killSwitchHold: true,
          onVerify: null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Интернет остановлен для защиты'), findsOneWidget);

    // 3. Mismatch без системного удержания честно сообщает об остановке туннеля.
    await tester.pumpWidget(
      wrapRu(
        settings: env.settings,
        strict: env.strict,
        connection: env.connection,
        theme: env.theme,
        split: env.split,
        diag: env.diag,
        body: StrictIsolationStatusCard(
          status: StrictIsolationStatus.resolve(
            enabled: true,
            isTunnelConnected: false,
            isChecking: false,
            hasMismatch: true,
            readiness: null,
          ),
          killSwitchHold: false,
          onVerify: null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Туннель остановлен — подтвердите новый адрес'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    env.strict.dispose();
    env.connection.dispose();
  });

  test('включение полной защиты не ждёт медленную проверку внешнего IP',
      () async {
    final gate = Completer<void>();
    var probeStarted = false;
    final env = await createEnv(
      exitProbe: ExitIpProbe(
        traceFetcher: (_, __) async {
          probeStarted = true;
          await gate.future;
          return 'ip=203.0.113.42\nloc=DE\n';
        },
      ),
    );
    addTearDown(() {
      env.strict.dispose();
      env.connection.dispose();
      env.channel.dispose();
    });
    await env.connection.connect(deNode, fallbackNodes: const [deNode]);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(env.vpn.currentState, vpn_state.ConnectionState.connected);
    probeStarted = false;

    var saved = false;
    unawaited(
      env.settings.setStrictIsolationEnabled(true).then((_) => saved = true),
    );
    // Даём политике примениться и дойти до проверки IP.
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(probeStarted, isTrue);
    expect(saved, isTrue);
    expect(env.settings.strictIsolationEnabled, isTrue);
    expect(env.strict.isCheckingExit, isTrue);

    // Выключение во время фоновой проверки не должно оставлять её «занятой».
    await env.settings.setStrictIsolationEnabled(false);
    expect(env.settings.strictIsolationEnabled, isFalse);
    expect(env.strict.isCheckingExit, isFalse);

    gate.complete();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(env.strict.isCheckingExit, isFalse);
  });
}

class _UnsupportedKsChannel extends MockVpnMethodChannel {
  @override
  bool get supportsPostCrashKillSwitch => false;
}
