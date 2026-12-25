import 'package:fetu/core/platform/biometric_auth_channel.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/models/app_lock_state.dart';
import 'package:fetu/features/settings/services/app_lock_service.dart';
import 'package:fetu/features/settings/widgets/pin_setup_sheet.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

class _FakeDeviceAuth implements DeviceAuthClient {
  @override
  Future<BiometricCapability> getCapabilities() async =>
      const BiometricCapability(
        biometricAvailable: true,
        deviceCredentialAvailable: true,
        deviceAuthAvailable: true,
      );

  @override
  Future<BiometricAuthOutcome> authenticate({
    required bool allowDeviceCredential,
    required String title,
    String? subtitle,
    required String negativeButton,
  }) async =>
      BiometricAuthOutcome.success;
}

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

void main() {
  testWidgets('смена PIN проверяет текущий до перехода к новому', (
    tester,
  ) async {
    final controller = AppLockController(service: _FakeLockService());
    await controller.initialize();
    await controller.enablePin('1234');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppLockController>.value(
        value: controller,
        child: const MaterialApp(
          locale: Locale('ru'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: PinSetupSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final ru = AppLocalizations.of(
      tester.element(find.byType(PinSetupSheet)),
    )!;

    await tester.tap(find.text(ru.appLockChangePin));
    await tester.pumpAndSettle();
    expect(find.text(ru.appLockAskCurrent), findsOneWidget);

    for (final digit in ['0', '0', '0', '0']) {
      await tester.tap(find.widgetWithText(TextButton, digit));
      await tester.pump();
    }
    await tester.tap(find.text(ru.appLockContinue));
    await tester.pumpAndSettle();

    expect(find.text(ru.appLockAskCurrent), findsOneWidget);
    expect(find.text(ru.appLockAskNew), findsNothing);
    expect(find.text(ru.appLockWrongPin), findsOneWidget);
    expect(controller.failedAttempts, 1);

    for (final digit in ['1', '2', '3', '4']) {
      await tester.tap(find.widgetWithText(TextButton, digit));
      await tester.pump();
    }
    await tester.tap(find.text(ru.appLockContinue));
    await tester.pumpAndSettle();

    expect(find.text(ru.appLockAskNew), findsOneWidget);
    expect(controller.failedAttempts, 0);
  });

  testWidgets('при выключенной защите показаны оба режима входа', (
    tester,
  ) async {
    final controller = AppLockController(
      service: _FakeLockService(),
      deviceAuth: _FakeDeviceAuth(),
    );
    await controller.initialize();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppLockController>.value(
        value: controller,
        child: const MaterialApp(
          locale: Locale('ru'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: PinSetupSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final ru = AppLocalizations.of(
      tester.element(find.byType(PinSetupSheet)),
    )!;

    expect(find.text(ru.appLockModeDeviceTitle), findsOneWidget);
    expect(find.text(ru.appLockModePinTitle), findsOneWidget);
    await tester.tap(find.text(ru.appLockModeDeviceTitle));
    await tester.pumpAndSettle();
    expect(controller.isDeviceAuthActive, isTrue);
    expect(controller.hasPin, isFalse);
  });
}
