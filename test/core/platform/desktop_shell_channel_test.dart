import 'dart:async';

import 'package:fetu/core/di/modules/desktop_tray_coordinator.dart';
import 'package:fetu/core/platform/desktop_shell_channel.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/services/last_server_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/settings/controllers/desktop_autostart_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:fetu/features/settings/widgets/desktop_integration_rows.dart';
import 'package:fetu/features/settings/widgets/settings_card.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import '../../helpers/subscription_fixtures.dart';
import '../../helpers/test_setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DesktopShellChannel', () {
    test('отправляет методы трея/автозапуска и принимает события трея',
        () async {
      const codec = StandardMethodCodec();
      const methodChannel = MethodChannel('test/desktop-shell');
      final calls = <MethodCall>[];
      var autostart = false;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methodChannel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'isAutostartEnabled' => autostart,
          'setAutostartEnabled' => () {
              autostart = (call.arguments as Map)['enabled'] as bool;
              return true;
            }(),
          _ => null,
        };
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(methodChannel, null),
      );

      final shell = DesktopShellChannel(channel: methodChannel);
      addTearDown(shell.dispose);

      await shell.updateTrayState(
        statusLabel: 'Fetu · Отключено',
        showLabel: 'Открыть Fetu',
        toggleLabel: 'Подключить',
        quitLabel: 'Выйти',
        canToggle: true,
      );
      expect(await shell.isAutostartEnabled(), isFalse);
      expect(await shell.setAutostartEnabled(true), isTrue);
      expect(await shell.isAutostartEnabled(), isTrue);
      await shell.showWindow();
      await shell.confirmQuit();

      expect(
        calls.map((c) => c.method),
        [
          'updateTrayState',
          'isAutostartEnabled',
          'setAutostartEnabled',
          'isAutostartEnabled',
          'showWindow',
          'confirmQuit',
        ],
      );

      final actions = <DesktopTrayAction>[];
      final sub = shell.trayActions.listen(actions.add);
      addTearDown(sub.cancel);

      for (final arg in ['show', 'toggle', 'quit']) {
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
          methodChannel.name,
          codec.encodeMethodCall(MethodCall('onTrayAction', arg)),
          (_) {},
        );
      }

      expect(actions, [
        DesktopTrayAction.show,
        DesktopTrayAction.toggle,
        DesktopTrayAction.quit,
      ]);
    });
  });

  group('DesktopTrayCoordinator', () {
    test('обновляет трей, переключает туннель и аккуратно завершает работу',
        () async {
      await GetIt.instance.reset();
      await setupTestDependencies();
      addTearDown(() async => GetIt.instance.reset());

      const methodChannel = MethodChannel('test/desktop-tray-coord');
      final trayStates = <Map<Object?, Object?>>[];
      final quitCompleter = Completer<void>();

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methodChannel, (call) async {
        if (call.method == 'updateTrayState') {
          trayStates.add(Map<Object?, Object?>.from(call.arguments as Map));
        } else if (call.method == 'confirmQuit') {
          if (!quitCompleter.isCompleted) quitCompleter.complete();
        }
        return null;
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(methodChannel, null),
      );

      final shell = DesktopShellChannel(channel: methodChannel);
      final vpnService = VpnConnectionService(mode: VpnServiceMode.mock);
      final connection = ConnectionController(vpnService);
      final settings = GetIt.instance<SettingsController>();
      await settings.setLanguage(AppLanguageMode.en);
      await GetIt.instance<SubscriptionController>().addFromRaw(
        asJson(minimalSubscription()),
      );

      var disconnectedOnQuit = false;
      final coordinator = DesktopTrayCoordinator(
        shell: shell,
        vpn: vpnService,
        connection: connection,
        settings: settings,
        providers: GetIt.instance<ProvidersController>(),
        servers: GetIt.instance<ServerListController>(),
        protocolPreferences: GetIt.instance<NodeProtocolPreferenceController>(),
        onStandaloneDisconnect: () async {
          disconnectedOnQuit = true;
          await vpnService.disconnect();
        },
      )..start();
      addTearDown(() {
        coordinator.dispose();
        connection.dispose();
        shell.dispose();
      });

      await Future<void>.delayed(Duration.zero);
      expect(trayStates, isNotEmpty);
      expect(trayStates.last['canToggle'], isTrue);
      expect(trayStates.last['quitLabel'], 'Quit');

      const codec = StandardMethodCodec();
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        methodChannel.name,
        codec.encodeMethodCall(const MethodCall('onTrayAction', 'toggle')),
        (_) {},
      );
      await vpnService.stateStream
          .firstWhere((s) => s == vpn.ConnectionState.connected)
          .timeout(const Duration(seconds: 5));
      await Future<void>.delayed(Duration.zero);
      expect(connection.state, vpn.ConnectionState.connected);
      expect(trayStates.last['toggleLabel'], 'Disconnect');

      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        methodChannel.name,
        codec.encodeMethodCall(const MethodCall('onTrayAction', 'quit')),
        (_) {},
      );
      await quitCompleter.future.timeout(const Duration(seconds: 3));
      expect(disconnectedOnQuit, isTrue);
      expect(quitCompleter.isCompleted, isTrue);
    });

    test(
        'quit при connecting вызывает disconnect, дедуплицирует payload и реагирует на смену языка',
        () async {
      await GetIt.instance.reset();
      await setupTestDependencies();
      addTearDown(() async => GetIt.instance.reset());

      const methodChannel = MethodChannel('test/desktop-tray-connecting');
      final trayStates = <Map<Object?, Object?>>[];
      final quitCompleter = Completer<void>();

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methodChannel, (call) async {
        if (call.method == 'updateTrayState') {
          trayStates.add(Map<Object?, Object?>.from(call.arguments as Map));
        } else if (call.method == 'confirmQuit') {
          if (!quitCompleter.isCompleted) quitCompleter.complete();
        }
        return null;
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(methodChannel, null),
      );

      final shell = DesktopShellChannel(channel: methodChannel);
      final vpnService = VpnConnectionService(mode: VpnServiceMode.mock);
      final connection = ConnectionController(vpnService);
      final settings = GetIt.instance<SettingsController>();
      await settings.setLanguage(AppLanguageMode.en);
      await GetIt.instance<SubscriptionController>().addFromRaw(
        asJson(minimalSubscription()),
      );

      var disconnectedOnQuit = false;
      final coordinator = DesktopTrayCoordinator(
        shell: shell,
        vpn: vpnService,
        connection: connection,
        settings: settings,
        providers: GetIt.instance<ProvidersController>(),
        servers: GetIt.instance<ServerListController>(),
        protocolPreferences: GetIt.instance<NodeProtocolPreferenceController>(),
        onStandaloneDisconnect: () async {
          disconnectedOnQuit = true;
          await vpnService.disconnect();
        },
      )..start();
      addTearDown(() {
        coordinator.dispose();
        connection.dispose();
        shell.dispose();
      });

      await Future<void>.delayed(Duration.zero);
      final countBefore = trayStates.length;
      // Повторное уведомление без смены состояния не должно слать дубликат.
      connection.notifyListeners();
      await Future<void>.delayed(Duration.zero);
      expect(trayStates.length, countBefore);

      // Смена языка обновляет метки трея на лету.
      await settings.setLanguage(AppLanguageMode.ru);
      await Future<void>.delayed(Duration.zero);
      expect(trayStates.last['quitLabel'], 'Выйти');

      // Quit во время подключения обязан вызвать shutdown-disconnect до confirmQuit.
      const codec = StandardMethodCodec();
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        methodChannel.name,
        codec.encodeMethodCall(const MethodCall('onTrayAction', 'toggle')),
        (_) {},
      );
      if (vpnService.currentState != vpn.ConnectionState.connecting) {
        await vpnService.stateStream
            .firstWhere((s) => s == vpn.ConnectionState.connecting)
            .timeout(const Duration(seconds: 3));
      }
      expect(vpnService.currentState, vpn.ConnectionState.connecting);

      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        methodChannel.name,
        codec.encodeMethodCall(const MethodCall('onTrayAction', 'quit')),
        (_) {},
      );
      await quitCompleter.future.timeout(const Duration(seconds: 3));
      expect(disconnectedOnQuit, isTrue);
      expect(quitCompleter.isCompleted, isTrue);
    });

    test(
        'toggle защищён от двойного нажатия и находит lastServerNodeId в другой подписке',
        () async {
      await GetIt.instance.reset();
      await setupTestDependencies(
        fetcher: (url) async => url.contains('extra')
            ? asJson(minimalSubscription(nodes: [validNode(id: 'extra-2')]))
            : asJson(minimalSubscription(nodes: [validNode(id: 'primary-1')])),
      );
      addTearDown(() async => GetIt.instance.reset());

      const methodChannel = MethodChannel('test/desktop-tray-multi');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methodChannel, (_) async => null);
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(methodChannel, null),
      );

      final shell = DesktopShellChannel(channel: methodChannel);
      final vpnService = VpnConnectionService(mode: VpnServiceMode.mock);
      final connection = ConnectionController(vpnService);
      final settings = GetIt.instance<SettingsController>();
      final providers = GetIt.instance<ProvidersController>();
      await providers.addFromUrl('https://primary.example/sub');
      await providers.addFromUrl('https://extra.example/sub');
      final lastMemory = LastServerMemory();
      final servers = ServerListController(
        pingService: GetIt.instance<PingService>(),
        scorer: GetIt.instance<SmartNodeScorer>(),
        lastServerMemory: lastMemory,
      );
      addTearDown(servers.dispose);
      final extraNode =
          providers.extras.first.subscription!.selectableNodes.first;
      await servers.rememberServer(extraNode);

      final coordinator = DesktopTrayCoordinator(
        shell: shell,
        vpn: vpnService,
        connection: connection,
        settings: settings,
        providers: providers,
        servers: servers,
        protocolPreferences: GetIt.instance<NodeProtocolPreferenceController>(),
      )..start();
      addTearDown(() {
        coordinator.dispose();
        connection.dispose();
        shell.dispose();
      });
      await Future<void>.delayed(Duration.zero);

      const codec = StandardMethodCodec();
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        methodChannel.name,
        codec.encodeMethodCall(const MethodCall('onTrayAction', 'toggle')),
        (_) {},
      );
      // Второй быстрый toggle игнорируется, пока первый ещё в connecting.
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        methodChannel.name,
        codec.encodeMethodCall(const MethodCall('onTrayAction', 'toggle')),
        (_) {},
      );

      await vpnService.stateStream
          .firstWhere((s) => s == vpn.ConnectionState.connected)
          .timeout(const Duration(seconds: 5));
      expect(vpnService.currentNode?.id, 'extra-2');
      await vpnService.disconnect();
    });
  });

  group('DesktopIntegrationRows', () {
    testWidgets('читает и переключает автозапуск, показывает ошибку при отказе',
        (tester) async {
      const channel = MethodChannel('test/desktop-autostart-widget');
      var enabled = false;
      var shouldFail = false;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        return switch (call.method) {
          'isAutostartEnabled' => enabled,
          'setAutostartEnabled' => () {
              if (shouldFail) return false;
              enabled = (call.arguments as Map)['enabled'] as bool;
              return true;
            }(),
          _ => null,
        };
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final controller = DesktopAutostartController(
        shell: DesktopShellChannel(channel: channel),
      );
      addTearDown(controller.dispose);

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
            body: SettingsCard(
              child: DesktopIntegrationRows(controller: controller),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Запуск при входе в систему'), findsOneWidget);
      expect(controller.isEnabled, isFalse);

      await tester.tap(find.text('Запуск при входе в систему'));
      await tester.pumpAndSettle();
      expect(controller.isEnabled, isTrue);
      expect(enabled, isTrue);

      shouldFail = true;
      await tester.tap(find.text('Запуск при входе в систему'));
      await tester.pumpAndSettle();
      expect(controller.isEnabled, isTrue);
      expect(find.text('Не удалось изменить автозапуск'), findsOneWidget);
    });

    testWidgets(
        'строка автозапуска имеет единый toggled-Semantics и защиту от двойного тапа',
        (tester) async {
      final semHandle = tester.ensureSemantics();
      try {
        const channel = MethodChannel('test/desktop-autostart-debounce');
        final pendingSet = Completer<bool>();
        var setCalls = 0;

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
          return switch (call.method) {
            'isAutostartEnabled' => setCalls > 0,
            'setAutostartEnabled' => () {
                setCalls++;
                return pendingSet.future;
              }(),
            _ => null,
          };
        });
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null),
        );

        final controller = DesktopAutostartController(
          shell: DesktopShellChannel(channel: channel),
        );
        addTearDown(controller.dispose);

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
              body: SettingsCard(
                child: DesktopIntegrationRows(controller: controller),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(find.text('Запуск при входе в систему')),
          matchesSemantics(
            hasToggledState: true,
            isToggled: false,
            hasEnabledState: true,
            isEnabled: true,
            hasTapAction: true,
            isFocusable: true,
            label:
                'Запуск при входе в систему\nЗапускать Fetu после входа; крестик сворачивает окно в трей',
          ),
        );

        // Два быстрых тапа во время ожидания ОС порождают ровно один нативный вызов.
        await tester.tap(find.text('Запуск при входе в систему'));
        await tester.pump();
        await tester.tap(find.text('Запуск при входе в систему'));
        await tester.pump();
        expect(setCalls, 1);

        pendingSet.complete(true);
        await tester.pumpAndSettle();
        expect(controller.isEnabled, isTrue);
      } finally {
        semHandle.dispose();
      }
    });
  });
}
