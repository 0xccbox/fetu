import 'dart:async';

import 'package:fetu/app.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/models/app_lock_state.dart';
import 'package:fetu/features/settings/services/app_lock_service.dart';
import 'package:fetu/features/settings/widgets/app_lock_screen.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/test_setup.dart';
import 'helpers/test_storage.dart';
import 'helpers/vpn_channel_stub.dart';

class _FakeAppLockService extends AppLockService {
  _FakeAppLockService(TestStorage storage)
      : super(secureStorage: storage, settingsStorage: storage);

  @override
  Future<AppLockSettings> loadSettings() async =>
      const AppLockSettings(enabled: true);

  @override
  Future<bool> hasPin() async => true;

  @override
  Future<int> loadFailedAttempts() async => 0;

  @override
  Future<DateTime?> loadRetryAt() async => null;

  @override
  Future<bool> verifyPin(String pin) async => pin == '1234';

  @override
  Future<void> saveFailedAttempts(int failedAttempts) async {}

  @override
  Future<void> saveRetryAt(DateTime? retryAt) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setupTestDependencies();
  });

  tearDownAll(() async {
    await GetIt.instance.reset();
  });

  testWidgets(
      'под PIN экраном Back и Escape не снимают скрытый экран навигатора',
      (tester) async {
    stubDisconnectedVpnChannel(tester);
    final storage = TestStorage();
    await storage.init();
    final controller = AppLockController(service: _FakeAppLockService(storage));
    await controller.initialize();
    // Холодный старт с включённым PIN сразу заперт — разблокируем для теста.
    expect(await controller.submitPin('1234'), AppLockResult.success);
    expect(controller.locked, isFalse);

    GetIt.instance.registerSingleton<AppLockController>(
      controller,
      dispose: (c) => c.dispose(),
    );
    tester.platformDispatcher.localesTestValue = const [Locale('ru', 'RU')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    addTearDown(() {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
    });

    await tester.pumpWidget(const FetuApp(initialIsTelevision: true));
    await tester.pumpAndSettle();
    expect(find.byType(AppLockScreen), findsNothing);

    final navigator =
        tester.state<NavigatorState>(find.byType(Navigator).first);
    Future<void> openHiddenRoute() async {
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(
              body: Center(child: Text('Скрытый экран')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Скрытый экран'), findsOneWidget);
    }

    // В обычном состоянии системный Back закрывает верхний экран как раньше.
    await openHiddenRoute();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Скрытый экран'), findsNothing);

    await openHiddenRoute();
    controller.lockNow();
    await tester.pumpAndSettle();
    expect(find.byType(AppLockScreen), findsOneWidget);
    expect(
      MediaQuery.of(tester.element(find.byType(AppLockScreen))).navigationMode,
      NavigationMode.directional,
      reason: 'на ТВ экран блокировки тоже должен получать D-pad навигацию',
    );
    expect(find.text('Скрытый экран', skipOffstage: false), findsOneWidget);

    // Системный Back (Android / пульт ТВ) не должен снимать скрытый экран.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      find.text('Скрытый экран', skipOffstage: false),
      findsOneWidget,
      reason: 'Back под замком не должен менять скрытый стек навигации',
    );

    // Escape/goBack с экрана блокировки тоже не снимает скрытый экран.
    final unlockLabel = AppLocalizationsRu().appLockUnlock;
    final unlock = find.text(unlockLabel);
    expect(unlock, findsOneWidget);
    Focus.of(tester.element(unlock)).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(
      find.text('Скрытый экран', skipOffstage: false),
      findsOneWidget,
      reason: 'Escape под замком не должен менять скрытый стек навигации',
    );

    // После разблокировки пользователь возвращается на тот же экран.
    expect(await controller.submitPin('1234'), AppLockResult.success);
    await tester.pumpAndSettle();
    expect(find.byType(AppLockScreen), findsNothing);
    expect(find.text('Скрытый экран'), findsOneWidget);
  });
}
