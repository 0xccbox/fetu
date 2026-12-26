import 'dart:io';

import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_metrics.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/widgets/connection_status_view.dart';
import 'package:fetu/features/connection/widgets/provider_links_bar.dart';
import 'package:fetu/features/connection/widgets/provider_quick_links.dart';
import 'package:fetu/features/connection/widgets/status_dashboard_card.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/settings/controllers/app_update_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/screens/settings_screen.dart';
import 'package:fetu/features/settings/services/app_update_checker.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/settings/services/signed_manifest_source.dart';
import 'package:fetu/features/settings/widgets/app_update_banner.dart';
import 'package:fetu/features/settings/widgets/app_update_sheet.dart';
import 'package:fetu/features/settings/widgets/dns_settings_sheet.dart';
import 'package:fetu/features/settings/widgets/settings_value_pill.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/subscription/models/provider_cabinet.dart';
import 'package:fetu/features/subscription/models/subscription_branding.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:fetu/features/subscription/services/tv_share_transport.dart';
import 'package:fetu/features/subscription/widgets/node_list_tile.dart';
import 'package:fetu/features/subscription/widgets/subscription_card.dart';
import 'package:fetu/features/subscription/widgets/subscription_url_form.dart';
import 'package:fetu/features/subscription/widgets/tv_qr_receive_dialog.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../helpers/subscription_fixtures.dart';
import '../helpers/test_storage.dart';

Widget _narrowHost(Widget child) => MediaQuery(
      data: const MediaQueryData(
        size: Size(320, 568),
        textScaler: TextScaler.linear(2.0),
      ),
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: const [Locale('ru'), Locale('en')],
        locale: const Locale('ru'),
        home: Scaffold(body: child),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      '320dp + textScaler 2.0: StatusDashboardCard без overflow во всех состояниях',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final views = [
      const ConnectionStatusView(
        state: vpn.ConnectionState.connected,
        error: null,
        switching: false,
        duration: 3725,
        download: 12582912,
        upload: 6291456,
        totalTraffic: 987654321,
        ping: 42,
      ),
      const ConnectionStatusView(
        state: vpn.ConnectionState.disconnected,
        error: null,
        switching: false,
        duration: 0,
        download: 0,
        upload: 0,
        ping: null,
      ),
      const ConnectionStatusView(
        state: vpn.ConnectionState.error,
        error: ConnectionError.connectFailed,
        switching: false,
        duration: 0,
        download: 0,
        upload: 0,
        ping: null,
      ),
    ];

    for (final view in views) {
      await tester.pumpWidget(_narrowHost(StatusDashboardCard(view: view)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
      '320dp + textScaler 2.0: NodeListTile и SubscriptionCard без overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final node = SubscriptionNode.fromJson({
      ...validNode(id: 'de1'),
      'name': 'Frankfurt Ultra Low Latency Node 01',
    });
    final account = AccountInfo(
      planName: 'Премиальный безлимитный тариф для всей семьи',
      status: 'Истекает скоро',
      traffic:
          const TrafficInfo(usedBytes: 5368709120, limitBytes: 10737418240),
      devices: const DevicesInfo(currentCount: 2, maxLimit: 5),
      billing: const BillingInfo(balanceFormatted: '999 ₽'),
      expireAt: DateTime(2027, 1, 1),
    );

    await tester.pumpWidget(
      _narrowHost(
        ListView(
          children: [
            NodeListTile(
              node: node,
              badges: const {},
              actionLabel: 'Подключить прямо сейчас',
              onConnect: () {},
            ),
            SubscriptionCard(account: account),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '320dp + textScaler 2.0: SettingsScreen и PopoverTile без overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final storage = TestStorage();
    await storage.init();
    final theme = ThemeController(storage);
    await theme.initialize();
    final settings =
        SettingsController(service: SettingsService(storage: storage));
    await settings.initialize();
    final split = SplitTunnelController(storage: storage);
    final diag = DiagnosticsController(
      probe: RealDelayProbe(),
      builder: DiagnosticReportBuilder(
        snapshotProvider: () => const DiagnosticSnapshot(
          tunnelMode: 'mock',
          connectionState: vpn.ConnectionState.disconnected,
          activeSplitRules: 0,
          totalSplitRules: 0,
        ),
      ),
      isTunnelActive: () => false,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsController>.value(value: settings),
          ChangeNotifierProvider<ThemeController>.value(value: theme),
          ChangeNotifierProvider<SplitTunnelController>.value(value: split),
          ChangeNotifierProvider<DiagnosticsController>.value(value: diag),
        ],
        child: _narrowHost(const SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Группы свёрнуты: раскрываем по очереди и проверяем отсутствие overflow.
    for (final group in [
      'Внешний вид',
      'Сеть и подключение',
      'Защита и приватность',
      'Помощь и диагностика',
    ]) {
      await tester.scrollUntilVisible(
        find.text(group),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text(group));
      await tester.pumpAndSettle();
      await tester.tap(find.text(group));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (group == 'Внешний вид') {
        // Капсула на 320dp не должна занимать половину экрана (<= 120dp).
        final pillSize = tester.getSize(
          find.widgetWithText(SettingsValuePill, 'Тёмная'),
        );
        expect(pillSize.width, lessThanOrEqualTo(120));
      }
    }

    // Отдельная строка обновлений и раскрытые технические сведения внизу
    // тоже должны переживать узкий экран с двукратным шрифтом.
    await tester.scrollUntilVisible(
      find.text('Технические сведения'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Технические сведения'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Технические сведения'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // PopoverTile с длинным тегом в узком мини-окне.
    await tester.pumpWidget(
      _narrowHost(
        SizedBox(
          width: PopoverMetrics.width,
          child: PopoverTile.option(
            icon: Icons.bolt_rounded,
            title: 'Очень длинное название протокола или режима',
            tag: 'Сейчас работает',
            checked: true,
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '280dp + textScaler 2.0: ProviderQuickLinks и SubscriptionUrlForm без overflow',
      (tester) async {
    tester.view.physicalSize = const Size(280, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final links = ProviderLinksBar.forBranding(
      const SubscriptionBranding(
        websiteUrl: 'https://provider.example/panel',
        botUrl: 'https://t.me/example_bot',
        supportUrl: 'https://support.example.com',
        telegramUrl: 'https://t.me/example_channel',
      ),
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(280, 568),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const [Locale('ru'), Locale('en')],
          locale: const Locale('ru'),
          home: Scaffold(
            body: ListView(
              children: [
                ProviderQuickLinks(links: [links.first]),
                ProviderQuickLinks(links: links),
                SubscriptionUrlForm(enabled: true, onSubmit: (_) async => null),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '320dp + textScaler 2.0 + viewInsets: DnsSettingsSheet и TvQrReceiveDialog без overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final storage = TestStorage();
    await storage.init();
    final settings =
        SettingsController(service: SettingsService(storage: storage));
    await settings.initialize();

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsController>.value(
        value: settings,
        child: const MediaQuery(
          data: MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(2.0),
            viewInsets: EdgeInsets.only(bottom: 220),
          ),
          child: MaterialApp(
            localizationsDelegates: [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: [Locale('ru'), Locale('en')],
            locale: Locale('ru'),
            home: Scaffold(body: DnsSettingsSheet()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // TvQrReceiveDialog на узком портрете (280x568) и низком ландшафте (568x320).
    for (final size in const [Size(280, 568), Size(568, 320)]) {
      tester.view.physicalSize = size;
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: const TextScaler.linear(1.5),
            ),
            child: MaterialApp(
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: const [Locale('ru'), Locale('en')],
              locale: const Locale('ru'),
              home: Scaffold(
                body: TvQrReceiveDialog(
                  starter: () => TvShareReceiver.start(
                    resolveIp: () async => '192.168.1.50',
                    bindAddress: InternetAddress.loopbackIPv4,
                  ),
                ),
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
      await tester.runAsync(() => tester.pumpWidget(const SizedBox.shrink()));
    }
  });

  testWidgets(
      '320dp + textScaler 2.0: раскрытые «Помощь и диагностика», нижний блок и баннер обновления без overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final storage = TestStorage();
    await storage.init();
    final theme = ThemeController(storage);
    await theme.initialize();
    final settings =
        SettingsController(service: SettingsService(storage: storage));
    await settings.initialize();
    final split = SplitTunnelController(storage: storage);
    addTearDown(split.dispose);

    final log = CoreEventLog()
      ..record('tunnel', CoreLogLevel.info, 'state=connected')
      ..record('failover', CoreLogLevel.error, 'raw')
      ..record('strict_isolation', CoreLogLevel.info, 'exit_confirmed ')
      ..record('tunnel', CoreLogLevel.warn, 'state=error')
      ..record('auto_connect', CoreLogLevel.info, 'auto_connect_started');
    final diag = DiagnosticsController(
      builder: DiagnosticReportBuilder(
        snapshotProvider: () => const DiagnosticSnapshot(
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
        ),
      ),
      probe: RealDelayProbe(probeImpl: (_, __) async => null),
      isTunnelActive: () => true,
      eventLog: log,
    );
    addTearDown(diag.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsController>.value(value: settings),
          ChangeNotifierProvider<ThemeController>.value(value: theme),
          ChangeNotifierProvider<SplitTunnelController>.value(value: split),
          ChangeNotifierProvider<DiagnosticsController>.value(value: diag),
        ],
        child: MaterialApp(
          theme: darkTheme,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const [Locale('ru'), Locale('en')],
          locale: const Locale('ru'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2.0),
            ),
            child: child!,
          ),
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Убеждаемся, что тест действительно идёт с двукратным шрифтом.
    expect(
      MediaQuery.textScalerOf(
        tester.element(find.byType(SettingsScreen)),
      ).scale(14),
      28,
    );

    Future<void> openGroup(String title) async {
      await tester.scrollUntilVisible(
        find.text(title),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text(title));
      await tester.pumpAndSettle();
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'раскрытие «$title»');
    }

    await openGroup('Помощь и диагностика');

    // Раскрываем длинный текст отчёта и полный журнал на узком экране.
    for (final label in ['Показать текст отчёта', 'Показать все (5)']) {
      await tester.scrollUntilVisible(
        find.text(label),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
    }

    await tester.scrollUntilVisible(
      find.text('Технические сведения'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Технические сведения'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Технические сведения'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Технические сведения');

    // Баннер и шторка обновления на 320dp + 200% шрифте.
    final updateCtrl = AppUpdateController(
      playBuild: false,
      checker: AppUpdateChecker(
        currentVersionProvider: () => '1.8.10',
        signedManifestSource:
            SignedManifestSource(fetchBytes: (_, __) async => null),
        fetchJson: (_) async => {
          'tag_name': 'v1.9.0',
          'html_url': 'https://github.com/0xccbox/fetu/releases/tag/v1.9.0',
        },
      ),
    );
    addTearDown(updateCtrl.dispose);
    await updateCtrl.checkNow();

    await tester.pumpWidget(
      ChangeNotifierProvider<AppUpdateController>.value(
        value: updateCtrl,
        child: _narrowHost(const AppUpdateBanner()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'AppUpdateBanner');

    await tester.pumpWidget(
      _narrowHost(AppUpdateSheet(controller: updateCtrl)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'AppUpdateSheet');
  });
}
