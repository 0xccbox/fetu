import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fetu/core/di/modules/captive_portal_coordinator.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/connection/widgets/home_protection_banner.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/servers/models/network_snapshot.dart';
import 'package:fetu/features/servers/services/network_probe_service.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/settings/screens/settings_screen.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/settings/widgets/dns_settings_sheet.dart';
import 'package:fetu/features/settings/widgets/settings_value_pill.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/subscription/models/subscription_dns.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

void main() {
  Future<SettingsController> createSettings({
    SubscriptionDnsConfig? subDns,
    Future<void> Function(bool enabled)? onKillSwitchApplied,
  }) async {
    final storage = TestStorage();
    final ctrl = SettingsController(
      service: SettingsService(storage: storage),
      subscriptionDnsProvider: subDns == null ? null : () => subDns,
      onKillSwitchApplied: onKillSwitchApplied,
    );
    await ctrl.initialize();
    return ctrl;
  }

  Widget wrapWithRu({
    required Widget child,
    SettingsController? settings,
    ConnectionController? connection,
    CaptivePortalCoordinator? captive,
    ThemeController? theme,
    SplitTunnelController? split,
    DiagnosticsController? diag,
  }) {
    return MultiProvider(
      providers: [
        if (settings != null)
          ChangeNotifierProvider<SettingsController>.value(value: settings),
        if (connection != null)
          ChangeNotifierProvider<ConnectionController>.value(value: connection),
        if (captive != null)
          ChangeNotifierProvider<CaptivePortalCoordinator>.value(
            value: captive,
          ),
        if (theme != null)
          ChangeNotifierProvider<ThemeController>.value(value: theme),
        if (split != null)
          ChangeNotifierProvider<SplitTunnelController>.value(value: split),
        if (diag != null)
          ChangeNotifierProvider<DiagnosticsController>.value(value: diag),
      ],
      child: MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    );
  }

  group('DnsSettingsSheet UI', () {
    testWidgets(
      'показывает статус подписки, фильтрует плашечки и переключает приоритет',
      (tester) async {
        const subDns = SubscriptionDnsConfig(
          primary: 'https://dns.provider.example/dns-query',
          label: 'Provider DNS',
        );
        final settings = await createSettings(subDns: subDns);
        await settings.setDnsSettings(
          const DnsSettings(
            presetId: 'cloudflare_standard',
            preferenceMode: DnsPreferenceMode.subscriptionFirst,
          ),
        );

        await tester.pumpWidget(
          wrapWithRu(
            settings: settings,
            child: const DnsSettingsSheet(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('DNS-серверы и защита'), findsOneWidget);
        expect(find.textContaining('Provider DNS'), findsWidgets);

        // Фильтрация по вкладке «Без рекламы» показывает AdGuard DNS.
        await tester.tap(find.text('Без рекламы').first);
        await tester.pumpAndSettle();

        expect(find.text('AdGuard DNS · По умолчанию'), findsOneWidget);

        // Тап по плашечке автопереключает subscriptionFirst -> alwaysSelected.
        await tester.tap(find.text('AdGuard DNS · По умолчанию'));
        await tester.pumpAndSettle();

        expect(settings.dnsSettings.presetId, 'adguard_default');
        expect(
          settings.dnsSettings.preferenceMode,
          DnsPreferenceMode.alwaysSelected,
        );
      },
    );

    testWidgets(
      'выбор плашки до появления DNS подписки фиксирует приоритет alwaysSelected',
      (tester) async {
        final settings = await createSettings();
        expect(
          settings.dnsSettings.preferenceMode,
          DnsPreferenceMode.subscriptionFirst,
        );

        await tester.pumpWidget(
          wrapWithRu(
            settings: settings,
            child: const DnsSettingsSheet(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Без рекламы').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('AdGuard DNS · По умолчанию'));
        await tester.pumpAndSettle();

        expect(settings.dnsSettings.presetId, 'adguard_default');
        expect(
          settings.dnsSettings.preferenceMode,
          DnsPreferenceMode.alwaysSelected,
        );
      },
    );

    testWidgets('валидирует NextDNS ID и пользовательский URL', (tester) async {
      final settings = await createSettings();
      await tester.pumpWidget(
        wrapWithRu(
          settings: settings,
          child: const DnsSettingsSheet(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Свой / NextDNS'));
      await tester.tap(find.text('Свой / NextDNS'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('NextDNS · Свой профиль'));
      await tester.pumpAndSettle();

      // Некорректный ID показывает ошибку.
      await tester.enterText(find.byType(TextField).first, '!');
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(find.textContaining('4–24'), findsOneWidget);

      // Валидный ID сохраняется в настройках.
      await tester.enterText(find.byType(TextField).first, 'fetu42');
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(settings.dnsSettings.nextDnsProfileId, 'fetu42');

      // Custom DNS отклоняет небезопасный http://.
      await tester.ensureVisible(find.text('Произвольный'));
      await tester.tap(find.text('Произвольный'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField).first);
      await tester.enterText(
        find.byType(TextField).first,
        'http://1.1.1.1/dns-query',
      );
      await tester.ensureVisible(find.text('Применить'));
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(find.textContaining('https://'), findsWidgets);

      // Валидный DoH URL принимается.
      await tester.enterText(
        find.byType(TextField).first,
        'https://dns.quad9.net/dns-query',
      );
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(
        settings.dnsSettings.customAddress,
        'https://dns.quad9.net/dns-query',
      );
    });
  });

  group('SettingsScreen Kill Switch & HomeProtectionBanner', () {
    testWidgets(
        'Kill Switch переключается тумблером на месте, DNS-капсула нейтральна',
        (tester) async {
      final storage = TestStorage();
      final theme = ThemeController(storage);
      await theme.initialize();
      bool? lastApplied;
      final settings = await createSettings(
        onKillSwitchApplied: (v) async => lastApplied = v,
      );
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
        wrapWithRu(
          settings: settings,
          theme: theme,
          split: split,
          diag: diag,
          child: const SettingsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Группы настроек свёрнуты: раскрываем «Сеть» (DNS) и «Защиту».
      await tester.tap(find.text('Сеть и подключение'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Защита и приватность'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.help_outline_rounded), findsNothing);
      final dnsPill = tester.widget<SettingsValuePill>(
        find.widgetWithText(SettingsValuePill, 'Cloudflare'),
      );
      // Выбранное значение — не защитное состояние: зелёный только у
      // реально включённых настроек/защиты.
      expect(dnsPill.active, isFalse);

      await tester.ensureVisible(find.text('Защита от утечек'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Защита от утечек'));
      await tester.pumpAndSettle();
      expect(settings.killSwitchEnabled, isTrue);
      expect(lastApplied, isTrue);
    });

    testWidgets('HomeProtectionBanner показывает Kill Switch и Captive Portal',
        (tester) async {
      final service = VpnConnectionService(
        mode: VpnServiceMode.mock,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async => true,
          attempts: 1,
          retryDelay: Duration.zero,
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);
      final connection = ConnectionController(service);
      addTearDown(connection.dispose);

      await service.engageKillSwitch();

      final probeService = NetworkProbeService(
        connectivityChecker: () async => const [ConnectivityResult.wifi],
        interfacesProvider: () async => const [],
        portalProbe: (_, __) async => 302,
      );
      final captive = CaptivePortalCoordinator(
        probeService: probeService,
        vpnService: service,
        killSwitchEnabled: () => true,
        autoPauseEnabled: () => true,
        setKillSwitchEnabled: (_) async {},
        recheckInterval: const Duration(seconds: 30),
      );
      addTearDown(captive.dispose);

      await captive.onCaptiveDetected(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:airport',
          ssid: 'Airport_Free',
          isCaptivePortal: true,
          timestamp: DateTime.now(),
        ),
      );

      await tester.pumpWidget(
        wrapWithRu(
          connection: connection,
          captive: captive,
          child: const HomeProtectionBanner(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Интернет остановлен для защиты'), findsOneWidget);
      expect(find.text('Отключиться и открыть сеть'), findsOneWidget);
      expect(find.text('Wi-Fi «Airport_Free» требует входа'), findsOneWidget);
      expect(find.text('Пауза VPN и войти'), findsOneWidget);

      await tester.pumpWidget(
        wrapWithRu(
          connection: connection,
          captive: captive,
          child: const HomeProtectionBanner(showGenericKillSwitch: false),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Интернет остановлен для защиты'), findsNothing);
      expect(find.text('Отключиться и открыть сеть'), findsNothing);
      expect(find.text('Wi-Fi «Airport_Free» требует входа'), findsOneWidget);
    });
  });
}
