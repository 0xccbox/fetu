import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fetu/core/constants/app_constants.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/utils/app_version.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/diagnostics/widgets/diagnostics_core_log_section.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/services/network_probe_service.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/widgets/network_roaming_popover.dart';
import 'package:fetu/features/settings/controllers/app_update_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/app_update_checker.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/settings/services/signed_manifest_source.dart';
import 'package:fetu/features/settings/widgets/auto_connect_popover.dart';
import 'package:fetu/features/settings/widgets/settings_footer.dart';
import 'package:fetu/features/settings/widgets/settings_protection_group.dart';
import 'package:fetu/features/settings/widgets/settings_update_tile.dart';
import 'package:fetu/features/split_tunnel/controllers/app_picker_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/widgets/app_rules_section.dart';
import 'package:fetu/features/split_tunnel/widgets/routing_screen.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/screens/subscription_screen.dart';
import 'package:fetu/features/subscription/widgets/home_server_list.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../helpers/subscription_fixtures.dart';
import '../../helpers/test_storage.dart';

/// Старые тесты проверяют запасной путь через GitHub API без подписанного
/// манифеста: загрузка манифеста всегда возвращает «недоступно».
SignedManifestSource _legacyOnlyManifestSource() =>
    SignedManifestSource(fetchBytes: (_, __) async => null);

Widget _ruHost(Widget child, {List<SingleChildWidget> providers = const []}) {
  final material = MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: const [Locale('ru'), Locale('en')],
    locale: const Locale('ru'),
    home: Scaffold(body: child),
  );
  if (providers.isEmpty) return material;
  return MultiProvider(providers: providers, child: material);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppVersionResolver & AppUpdateChecker', () {
    test('fallback version matches the release version', () {
      final declared = File('pubspec.yaml')
          .readAsLinesSync()
          .firstWhere((line) => line.startsWith('version:'));
      expect(
        declared.split(':').last.trim().split('+').first,
        AppConstants.appVersion,
      );
    });

    test('isNewerVersion compares semver cleanly', () {
      expect(AppVersionResolver.isNewerVersion('1.0.5', 'v1.0.6'), isTrue);
      expect(AppVersionResolver.isNewerVersion('1.0.5+8', 'v1.0.5'), isFalse);
      expect(AppVersionResolver.isNewerVersion('1.0.5-rc1', '1.0.5'), isTrue);
      expect(AppVersionResolver.isNewerVersion('1.0.5', '1.0.4'), isFalse);
    });

    test('AppUpdateChecker parses GitHub release and sanitizes release URL',
        () async {
      final checker = AppUpdateChecker(
        currentVersionProvider: () => '1.0.5',
        signedManifestSource: _legacyOnlyManifestSource(),
        fetchJson: (_) async => {
          'tag_name': 'v1.2.0',
          'html_url': 'http://evil.example/payload',
        },
      );
      final controller = AppUpdateController(checker: checker);
      addTearDown(controller.dispose);

      final result = await controller.checkNow();

      expect(result.status, AppUpdateStatus.available);
      expect(result.latestVersion, '1.2.0');
      expect(result.releaseUrl, AppConstants.latestReleaseWebUrl);
    });

    test('AppUpdateChecker accepts only releases from the Fetu repository',
        () async {
      final checker = AppUpdateChecker(
        currentVersionProvider: () => '1.0.5',
        signedManifestSource: _legacyOnlyManifestSource(),
        fetchJson: (_) async => {
          'tag_name': 'v1.2.0',
          'html_url': 'https://github.com/another/project/releases/tag/v1.2.0',
        },
      );

      final result = await checker.checkLatest();
      expect(result.releaseUrl, AppConstants.latestReleaseWebUrl);
    });

    testWidgets(
        'отдельная кнопка обновлений проверяет сразу без раскрытия и '
        'нижний блок не дублирует версию', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Future<void> pumpSection(AppUpdateController controller) async {
        await tester.pumpWidget(
          _ruHost(
            const SingleChildScrollView(
              child: Column(
                children: [
                  SettingsUpdateTile(playBuild: false),
                  SettingsFooter(),
                ],
              ),
            ),
            providers: [
              ChangeNotifierProvider<AppUpdateController>.value(
                value: controller,
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
      }

      final updateCtrl = AppUpdateController(playBuild: false);
      addTearDown(updateCtrl.dispose);
      await pumpSection(updateCtrl);

      final l10n =
          AppLocalizations.of(tester.element(find.byType(SettingsUpdateTile)))!;
      // Версия указана ровно один раз — в нижнем колонтитуле вместе с ядром.
      expect(
        find.textContaining('Fetu ${AppVersionResolver.fullVersion}'),
        findsOneWidget,
      );
      expect(find.text(l10n.settingsUpdateCheckButton), findsOneWidget);
      expect(find.text(l10n.settingsUpdateActionCheck), findsOneWidget);
      expect(find.text(l10n.settingsFactsTitle), findsNothing);

      final availCtrl = AppUpdateController(
        playBuild: false,
        checker: AppUpdateChecker(
          currentVersionProvider: () => '1.0.5',
          signedManifestSource: _legacyOnlyManifestSource(),
          fetchJson: (_) async => {
            'tag_name': 'v1.3.0',
            'html_url': 'https://github.com/example/releases/tag/v1.3.0',
          },
        ),
      );
      addTearDown(availCtrl.dispose);

      await pumpSection(availCtrl);
      await tester.tap(find.text(l10n.settingsUpdateCheckButton));
      await tester.pumpAndSettle();

      // Строка сразу переходит в режим скачивания — второй строки нет.
      expect(find.text(l10n.settingsUpdateAvailable('1.3.0')), findsOneWidget);
      expect(find.text(l10n.settingsUpdateDownloadShort), findsOneWidget);
      expect(find.text(l10n.settingsUpdateTapToDownload), findsOneWidget);
      expect(find.text(l10n.settingsUpdateDownload), findsNothing);

      final errCtrl = AppUpdateController(
        playBuild: false,
        checker: AppUpdateChecker(
          currentVersionProvider: () => '1.0.5',
          signedManifestSource: _legacyOnlyManifestSource(),
          fetchJson: (_) async => throw const HttpException('offline'),
        ),
      );
      addTearDown(errCtrl.dispose);

      await pumpSection(errCtrl);
      await tester.tap(find.text(l10n.settingsUpdateCheckButton));
      await tester.pumpAndSettle();

      expect(find.text(l10n.settingsUpdateError), findsOneWidget);
      expect(find.text(l10n.settingsUpdateActionRetry), findsOneWidget);
    });
  });

  group('DiagnosticsCoreLogSection', () {
    testWidgets('renders startup warnings, core events, and native logs',
        (tester) async {
      final eventLog = CoreEventLog()
        ..recordInitFailure('settingsController', const FormatException('x'))
        ..record('tunnel', CoreLogLevel.warn, 'handshake_timeout 1.2.3.4');

      final diag = DiagnosticsController(
        probe: RealDelayProbe(),
        builder: DiagnosticReportBuilder(
          snapshotProvider: () => DiagnosticSnapshot(
            tunnelMode: 'mock',
            connectionState: vpn.ConnectionState.disconnected,
            activeSplitRules: 0,
            totalSplitRules: 0,
            startupWarnings: eventLog.startupWarnings,
          ),
        ),
        isTunnelActive: () => false,
        eventLog: eventLog,
        nativeCoreLogsProvider: () async => ['error: core route fail 8.8.8.8'],
      );
      diag.refresh();
      await tester.pump();
      addTearDown(diag.dispose);

      await tester.pumpWidget(
        _ruHost(
          const SingleChildScrollView(child: DiagnosticsCoreLogSection()),
          providers: [
            ChangeNotifierProvider<DiagnosticsController>.value(value: diag),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(DiagnosticsCoreLogSection)),
      )!;
      expect(
        find.textContaining('settingsController'),
        findsAtLeast(1),
      );
      expect(find.text(l10n.diagnosticsStartupWarningsTitle), findsOneWidget);
      expect(find.text(l10n.diagnosticsEventInitFailed), findsOneWidget);
      expect(find.text(l10n.diagnosticsEventCoreError), findsOneWidget);
      expect(
        diag.formattedLogLines.join('\n'),
        isNot(contains('core route fail')),
      );
    });
  });

  group('Live Subscription Cabinet & Android AppRulesSection', () {
    testWidgets('live HomeServerList opens SubscriptionScreen via cabinet icon',
        (tester) async {
      final storage = TestStorage();
      final subCtrl = SubscriptionController(
        storage: storage,
        fetcher: (_) async => asJson(fullSubscription()),
      );
      await tester.runAsync(
        () => subCtrl.addFromRaw(asJson(fullSubscription())),
      );
      final full = subCtrl.subscription!;
      final providers = ProvidersController(
        primary: subCtrl,
        storage: storage,
        createExtra: (_) => subCtrl,
      );
      final vpnService = VpnConnectionService(mode: VpnServiceMode.mock);
      final conn = ConnectionController(vpnService);
      final split = SplitTunnelController(storage: storage);

      final focus = FocusNode();

      await tester.pumpWidget(
        _ruHost(
          CustomScrollView(
            slivers: [
              HomeServerList(
                subscription: full,
                activeNode: null,
                selectedNode: null,
                firstServerFocus: focus,
                sectionAnchor: const ValueKey('anchor'),
                loading: false,
                expired: false,
                restoreFailed: false,
                sessionOnly: false,
                onSelected: (_) {},
                onAdd: () {},
                onManage: () => Navigator.of(
                  tester.element(find.byType(HomeServerList)),
                ).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SubscriptionScreen(controller: subCtrl),
                  ),
                ),
              ),
            ],
          ),
          providers: [
            ChangeNotifierProvider<SubscriptionController>.value(
              value: subCtrl,
            ),
            ChangeNotifierProvider<ProvidersController>.value(value: providers),
            ChangeNotifierProvider<ConnectionController>.value(value: conn),
            ChangeNotifierProvider<SplitTunnelController>.value(value: split),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n =
          AppLocalizations.of(tester.element(find.byType(HomeServerList)))!;
      await tester.tap(find.byTooltip(l10n.subTooltipMoreActions));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.subTooltipCabinet));
      await tester.pumpAndSettle();

      expect(find.byType(SubscriptionScreen), findsOneWidget);
      expect(find.text('Pro Unlimited'), findsOneWidget);
      // «Устройства»: подпись плитки и кнопка управления.
      expect(find.text(l10n.subManageDevicesAction), findsWidgets);
      // «Продлить» не вынесено на плашку профиля: там кабинет, поддержка и\n      // устройства; оплата остаётся в веб-кабинете.\n      expect(find.text(l10n.subRenewAction), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      focus.dispose();
      providers.dispose();
      subCtrl.dispose();
      conn.dispose();
      vpnService.dispose();
      split.dispose();
    });

    testWidgets(
        'NetworkRoamingPopover toggles trusted network, custom MTU, and LAN bypass',
        (tester) async {
      final storage = TestStorage();
      final settings = SettingsController(
        service: SettingsService(storage: storage),
      );
      await settings.initialize();
      final split = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
      );
      await split.initialize();
      final mem = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () async => 'wifi:office',
        probeService: NetworkProbeService(
          connectivityChecker: () async => const <ConnectivityResult>[],
          interfacesProvider: () async => const <NetworkInterface>[],
          portalProbe: (_, __) async => 204,
          nativeCaptiveCheck: () async => false,
        ),
      );
      final roaming = NetworkRoamingController(memory: mem);
      await roaming.initialize();
      await roaming.updateSnapshot(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:office',
          ssid: 'OfficeWiFi',
          timestamp: DateTime.now(),
        ),
      );

      await tester.pumpWidget(
        _ruHost(
          Center(
            child: Builder(
              builder: (ctx) => FilledButton(
                onPressed: () => showNetworkRoamingPopover(ctx),
                child: const Text('OPEN'),
              ),
            ),
          ),
          providers: [
            ChangeNotifierProvider<NetworkRoamingController>.value(
              value: roaming,
            ),
            ChangeNotifierProvider<SettingsController>.value(value: settings),
            ChangeNotifierProvider<SplitTunnelController>.value(value: split),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.of(tester.element(find.text('OPEN')))!;
      await tester.tap(find.text(l10n.networkRoamingTrustedTitle));
      await tester.pumpAndSettle();
      expect(roaming.isTrustedFingerprint('wifi:office'), isTrue);

      final initialLan = split.bypassLocalNetwork;
      await tester.ensureVisible(find.text(l10n.routingBypassLanTitle));
      await tester.tap(find.text(l10n.routingBypassLanTitle));
      await tester.pumpAndSettle();
      expect(split.bypassLocalNetwork, !initialLan);

      // Авто-функции не показываются тумблерами — Fetu делает их сам.
      // Исключение: выбор «только TCP в сотовой сети» — настройка владельца.
      expect(find.text(l10n.networkRoamingSmartTitle), findsNothing);
      expect(
        find.text(l10n.networkRoamingCellularStealthTitle),
        findsOneWidget,
      );
      expect(find.text(l10n.networkRoamingCaptiveAutoPauseTitle), findsNothing);
      expect(find.text(l10n.networkRoamingMtuTitle), findsNothing);
      expect(find.text(l10n.networkRoamingAutoNote), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      roaming.dispose();
      split.dispose();
      settings.dispose();
    });

    testWidgets('AppRulesSection lists apps and stores per-app SplitRule',
        (tester) async {
      final storage = TestStorage();
      final split = SplitTunnelController(storage: storage);
      await split.initialize();
      final picker = AppPickerController(
        loadApps: ({bool includeSystem = false}) async => [
          const InstalledAppInfo(
            packageName: 'org.telegram.messenger',
            label: 'Telegram',
            isSystem: false,
          ),
          if (includeSystem)
            const InstalledAppInfo(
              packageName: 'com.android.system',
              label: 'System UI',
              isSystem: true,
            ),
        ],
        loadIcon: (_) async => null,
      );
      addTearDown(() {
        picker.dispose();
        split.dispose();
      });

      await tester.pumpWidget(
        _ruHost(
          CustomScrollView(
            slivers: [AppRulesSection(pickerController: picker)],
          ),
          providers: [
            ChangeNotifierProvider<SplitTunnelController>.value(value: split),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Telegram'), findsOneWidget);
      await tester.tap(find.text('Telegram'));
      await tester.pumpAndSettle();

      final l10n =
          AppLocalizations.of(tester.element(find.byType(AppRulesSection)))!;
      await tester.tap(find.text(l10n.appsPickerActionProxy));
      await tester.pumpAndSettle();

      expect(split.actionForApp('org.telegram.messenger'), RuleAction.proxy);
    });

    testWidgets('AutoConnectPopover toggles launch and untrusted Wi-Fi',
        (tester) async {
      final storage = TestStorage();
      final settings = SettingsController(
        service: SettingsService(storage: storage),
      );
      await settings.initialize();
      addTearDown(settings.dispose);

      await tester.pumpWidget(
        _ruHost(
          Center(
            child: Builder(
              builder: (ctx) => FilledButton(
                onPressed: () => showAutoConnectPopover(ctx),
                child: const Text('AUTO'),
              ),
            ),
          ),
          providers: [
            ChangeNotifierProvider<SettingsController>.value(value: settings),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('AUTO'));
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.of(tester.element(find.text('AUTO')))!;
      await tester.tap(find.text(l10n.settingsAutoConnectLaunchTitle));
      await tester.pumpAndSettle();
      expect(settings.autoConnectOnLaunch, isTrue);

      await tester.tap(find.text(l10n.settingsAutoConnectUntrustedTitle));
      await tester.pumpAndSettle();
      expect(settings.autoConnectUntrustedWifi, isTrue);
      expect(
        autoConnectValueLabel(l10n, settings),
        l10n.settingsAutoConnectBothLabel,
      );
    });

    testWidgets('группа «Защита и приватность»: IPv6 переключается тапом',
        (tester) async {
      final storage = TestStorage();
      final settings = SettingsController(
        service: SettingsService(storage: storage),
      );
      await settings.initialize();
      addTearDown(settings.dispose);

      await tester.pumpWidget(
        _ruHost(
          const SingleChildScrollView(
            child: SettingsProtectionGroup(divider: Divider(height: 1)),
          ),
          providers: [
            ChangeNotifierProvider<SettingsController>.value(value: settings),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(SettingsProtectionGroup)),
      )!;
      // IPv6 — в локальном блоке «Дополнительно» внутри группы защиты.
      expect(find.text(l10n.settingsIpv6Title), findsNothing);
      await tester.tap(find.text(l10n.settingsGroupProtection));
      await tester.pumpAndSettle();
      expect(find.text(l10n.settingsIpv6Title), findsNothing);

      await tester.ensureVisible(find.text(l10n.settingsAdvancedDisclosure));
      await tester.tap(find.text(l10n.settingsAdvancedDisclosure));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(l10n.settingsIpv6Title));
      await tester.pumpAndSettle();

      final initialIpv6 = settings.ipv6Enabled;
      await tester.tap(find.text(l10n.settingsIpv6Title));
      await tester.pumpAndSettle();
      expect(settings.ipv6Enabled, !initialIpv6);
    });

    testWidgets(
        'экран маршрутизации: вкладки видны, а обход LAN убран в роуминг',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final storage = TestStorage();
      final split = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
      );
      await split.initialize();
      addTearDown(split.dispose);

      await tester.pumpWidget(
        _ruHost(
          const RoutingScreen(showAppsOverride: true),
          providers: [
            ChangeNotifierProvider<SplitTunnelController>.value(value: split),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(RoutingScreen)),
      )!;
      expect(find.text(l10n.routingTabApps), findsOneWidget);
      expect(find.text(l10n.routingTabSites), findsOneWidget);
      expect(find.text(l10n.routingTabLists), findsOneWidget);

      await tester.tap(find.text(l10n.routingTabLists));
      await tester.pumpAndSettle();
      expect(find.text(l10n.routingBypassLanTitle), findsNothing);
    });

    test('AppPickerController ignores stale slower load after setIncludeSystem',
        () async {
      final firstLoad = Completer<List<InstalledAppInfo>>();
      final secondLoad = Completer<List<InstalledAppInfo>>();
      final picker = AppPickerController(
        loadApps: ({bool includeSystem = false}) =>
            includeSystem ? secondLoad.future : firstLoad.future,
        loadIcon: (_) async => null,
      );
      addTearDown(picker.dispose);

      final f1 = picker.load();
      final f2 = picker.setIncludeSystem(true);

      secondLoad.complete(const [
        InstalledAppInfo(
          packageName: 'com.android.system',
          label: 'System UI',
          isSystem: true,
        ),
      ]);
      await f2;
      expect(picker.isLoading, isFalse);
      expect(picker.apps.single.packageName, 'com.android.system');
      expect(picker.filteredApps.single.packageName, 'com.android.system');

      // Опоздавший ответ от первого вызова не должен перезаписать актуальный список.
      firstLoad.complete(const [
        InstalledAppInfo(
          packageName: 'com.stale.app',
          label: 'Stale',
          isSystem: false,
        ),
      ]);
      await f1;
      expect(picker.apps.single.packageName, 'com.android.system');
    });
  });
}
