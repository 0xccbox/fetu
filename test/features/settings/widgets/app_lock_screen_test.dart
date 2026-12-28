import 'package:fetu/core/platform/biometric_auth_channel.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/models/app_lock_state.dart';
import 'package:fetu/features/settings/services/app_lock_service.dart';
import 'package:fetu/features/settings/widgets/app_lock_screen.dart';
import 'package:fetu/features/settings/widgets/pin_pad.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

class _FakeLockService extends AppLockService {
  _FakeLockService()
      : super(secureStorage: TestStorage(), settingsStorage: TestStorage());

  String? pin;
  AppLockSettings settings = const AppLockSettings();

  @override
  Future<AppLockSettings> loadSettings() async => settings;

  @override
  Future<void> saveSettings(AppLockSettings next) async => settings = next;

  @override
  Future<bool> hasPin() async => pin != null;

  @override
  Future<void> setPin(String value) async => pin = value;

  @override
  Future<void> clearPin() async => pin = null;

  @override
  Future<bool> verifyPin(String value) async => pin != null && value == pin;

  @override
  Future<int> loadFailedAttempts() async => 0;

  @override
  Future<void> saveFailedAttempts(int failedAttempts) async {}

  @override
  Future<DateTime?> loadRetryAt() async => null;

  @override
  Future<void> saveRetryAt(DateTime? retryAt) async {}
}

class _FakeDeviceAuth implements DeviceAuthClient {
  BiometricCapability capability = const BiometricCapability(
    biometricAvailable: true,
    deviceCredentialAvailable: true,
    deviceAuthAvailable: true,
  );
  BiometricAuthOutcome nextOutcome = BiometricAuthOutcome.cancelled;
  int calls = 0;

  @override
  Future<BiometricCapability> getCapabilities() async => capability;

  @override
  Future<BiometricAuthOutcome> authenticate({
    required bool allowDeviceCredential,
    required String title,
    String? subtitle,
    required String negativeButton,
  }) async {
    calls++;
    return nextOutcome;
  }
}

const _prompt = DeviceAuthPrompt(
  title: 'Unlock Fetu',
  subtitle: 'Confirm',
  negativeButton: 'Cancel',
);

void main() {
  testWidgets('без валидной записи PIN показывает восстановление, а не ввод', (
    tester,
  ) async {
    final fake = _FakeLockService()
      ..settings = const AppLockSettings(enabled: true);
    final controller = AppLockController(service: fake);
    await controller.initialize();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppLockController>.value(
        value: controller,
        child: MaterialApp(
          theme: darkTheme,
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AppLockScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.needsPinRecovery, isTrue);
    expect(find.text('Сбросить приложение?'), findsOneWidget);
    expect(find.text('Открыть'), findsNothing);
    expect(find.byType(PinPad), findsNothing);
  });

  testWidgets(
      'режим deviceAuth запускает системный запрос и предлагает снятие, '
      'если блокировка телефона отключена', (tester) async {
    final auth = _FakeDeviceAuth();
    final controller = AppLockController(
      service: _FakeLockService(),
      deviceAuth: auth,
    );
    await controller.initialize();
    auth.nextOutcome = BiometricAuthOutcome.success;
    await controller.enableDeviceAuth(_prompt);
    auth.calls = 0;
    auth.capability = BiometricCapability.unavailable;
    auth.nextOutcome = BiometricAuthOutcome.unavailable;
    controller.lockNow();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppLockController>.value(
        value: controller,
        child: MaterialApp(
          theme: darkTheme,
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AppLockScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(auth.calls, 1);
    expect(find.byType(PrimaryButton), findsNothing);
    expect(find.text('Снять защиту Fetu'), findsOneWidget);
    await tester.tap(find.text('Снять защиту Fetu'));
    await tester.pumpAndSettle();
    expect(controller.locked, isFalse);
    expect(controller.settings.enabled, isFalse);
  });

  testWidgets('экран PIN с биометрией не использует иконку питания', (
    tester,
  ) async {
    final auth = _FakeDeviceAuth()..nextOutcome = BiometricAuthOutcome.success;
    final controller = AppLockController(
      service: _FakeLockService(),
      deviceAuth: auth,
    );
    await controller.initialize();
    await controller.enablePin('1234');
    await controller.setBiometricWithPin(true, prompt: _prompt);
    auth.calls = 0;
    auth.nextOutcome = BiometricAuthOutcome.cancelled;
    controller.lockNow();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppLockController>.value(
        value: controller,
        child: MaterialApp(
          theme: lightTheme,
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AppLockScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(auth.calls, 1);
    expect(find.byType(PrimaryButton), findsNothing);
    expect(find.byIcon(Icons.fingerprint_rounded), findsOneWidget);
    expect(find.byIcon(Icons.power_settings_new), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
