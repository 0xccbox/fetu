import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/onboarding/screens/mode_selection_screen.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/ui_experience_mode.dart';
import 'package:fetu/features/settings/screens/settings_screen.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/widgets/node_protocol_menu.dart';
import 'package:fetu/features/subscription/widgets/server_selection_tile.dart';
import 'package:fetu/features/subscription/widgets/subscription_qr_flow.dart';
import 'package:fetu/features/subscription/widgets/subscription_url_form.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:provider/provider.dart';

import '../../helpers/home_test_harness.dart';
import '../../helpers/subscription_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => setUpHomeDependencies());
  tearDown(() async => GetIt.instance.reset());

  testWidgets(
      'первый сервер получает фокус и D-pad навигация переключает/выбирает узел',
      (tester) async {
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    final sub = minimalSubscription(
      nodes: [
        {...validNode(id: 'n1'), 'name': 'Berlin-01', 'country': 'DE'},
        {...validNode(id: 'n2'), 'name': 'Warsaw-02', 'country': 'PL'},
      ],
    );
    await bootHome(
      tester,
      const Size(1280, 720),
      subscription: sub,
      service: session,
    );

    final firstTile =
        tester.widget<ServerSelectionTile>(serverRow('Berlin-01'));
    expect(firstTile.focusNode, isNotNull);
    expect(firstTile.focusNode!.hasFocus, isTrue);

    // ArrowDown перемещает фокус на второй сервер, Select активирует подключение.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();

    final secondElement = tester.element(serverRow('Warsaw-02'));
    expect(Focus.of(secondElement, scopeOk: true).hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(session.currentState, vpn.ConnectionState.connecting);
    expect(session.currentNode?.name, 'Warsaw-02');
    await settleConnection(tester);
    expect(session.currentState, vpn.ConnectionState.connected);

    await tester.runAsync(session.disconnect);
    await tester.pumpAndSettle();
  });

  testWidgets(
      'горячие клавиши F5 и Ctrl+, обновляют подписку и открывают настройки',
      (tester) async {
    var fetchCount = 0;
    await GetIt.instance.reset();
    await setUpHomeDependencies(
      fetcher: (_) async {
        fetchCount++;
        return asJson(minimalSubscription());
      },
    );
    await bootHome(
      tester,
      const Size(1280, 720),
      subscription: minimalSubscription(),
    );
    await tester.runAsync(
      () => GetIt.instance<SubscriptionController>()
          .addFromUrl('https://provider.example/sub'),
    );
    await tester.pumpAndSettle();
    final beforeF5 = fetchCount;

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.comma);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(fetchCount, greaterThan(beforeF5));

    // Даём завершиться 4-секундному таймеру сброса статуса обновления.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'экран выбора режима и ТВ-форма поддерживают D-pad autofocus и select',
      (tester) async {
    final settings = GetIt.instance<SettingsController>();
    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsController>.value(
        value: settings,
        child: const MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [Locale('ru'), Locale('en')],
          locale: Locale('ru'),
          home: ModeSelectionScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(settings.isModeSelected, isTrue);
    expect(settings.mode, UiExperienceMode.simple);

    var qrTriggered = false;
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
          body: SubscriptionUrlForm(
            tvModeOverride: true,
            onSubmit: (_) async => null,
            qrAction: (context, {required bool tvMode}) async {
              qrTriggered = tvMode;
              return const SubscriptionQrCancelled();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(qrTriggered, isTrue);
  });

  testWidgets('FocusHighlightBox рисует рамку фокуса в traditional режиме',
      (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: Scaffold(
          body: FocusHighlightBox(
            child: InkWell(
              focusNode: node,
              onTap: () {},
              child: const SizedBox(width: 100, height: 48),
            ),
          ),
        ),
      ),
    );

    node.requestFocus();
    await tester.pump();

    final box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(FocusHighlightBox),
        matching: find.byType(DecoratedBox),
      ),
    );
    final decoration = box.decoration as BoxDecoration;
    expect(decoration.border, isNotNull);
  });

  testWidgets(
      'ArrowRight фокусирует NodeProtocolMenu, connecting сохраняет фокус, корневой goBack безопасен',
      (tester) async {
    await GetIt.instance.reset();
    await setUpHomeDependencies();
    await GetIt.instance<SettingsController>()
        .setMode(UiExperienceMode.advanced);

    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    final sub = minimalSubscription(
      nodes: [
        {...validNode(id: 'n1'), 'name': 'Berlin-01', 'country': 'DE'},
        {...validNode(id: 'n2'), 'name': 'Warsaw-02', 'country': 'PL'},
      ],
    );
    await bootHome(
      tester,
      const Size(1280, 720),
      subscription: sub,
      service: session,
    );

    final firstTile =
        tester.widget<ServerSelectionTile>(serverRow('Berlin-01'));
    expect(firstTile.focusNode!.hasFocus, isTrue);

    // ArrowRight переводит фокус со строки на пилюлю выбора протокола.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    final protoElem = tester.element(find.byType(NodeProtocolMenu).first);
    expect(Focus.of(protoElem, scopeOk: true).hasFocus, isTrue);

    // ArrowLeft возвращает на строку сервера; при Select фокус не теряется на connecting.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(firstTile.focusNode!.hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(session.currentState, vpn.ConnectionState.connecting);
    expect(firstTile.focusNode!.hasFocus, isTrue);

    await settleConnection(tester);
    await tester.runAsync(session.disconnect);
    await tester.pumpAndSettle();

    // На корне HomeScreen клавиши escape и системный popRoute не ломают дерево.
    await tester.binding.handlePopRoute();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('DpadSingleLineFieldScope отпускает фокус TextField по ArrowDown',
      (tester) async {
    final ctrl = TextEditingController();
    final buttonNode = FocusNode();
    addTearDown(() {
      ctrl.dispose();
      buttonNode.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              DpadSingleLineFieldScope(
                controller: ctrl,
                child: TextField(controller: ctrl, autofocus: true),
              ),
              ElevatedButton(
                focusNode: buttonNode,
                onPressed: () {},
                child: const Text('Next'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(buttonNode.hasFocus, isTrue);
  });
}
