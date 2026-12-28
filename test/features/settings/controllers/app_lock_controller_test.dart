import 'package:fetu/core/constants/app_lock_constants.dart';
import 'package:fetu/core/platform/biometric_auth_channel.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/features/settings/controllers/app_lock_attempts.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/models/app_lock_state.dart';
import 'package:fetu/features/settings/services/app_lock_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_secure_storage.dart';
import '../../../helpers/test_storage.dart';

class _FakeDeviceAuth implements DeviceAuthClient {
  BiometricCapability capability = const BiometricCapability(
    biometricAvailable: true,
    deviceCredentialAvailable: true,
    deviceAuthAvailable: true,
  );
  BiometricAuthOutcome nextOutcome = BiometricAuthOutcome.success;
  bool? lastAllowDeviceCredential;
  int callCount = 0;
  void Function()? duringPrompt;

  @override
  Future<BiometricCapability> getCapabilities() async => capability;

  @override
  Future<BiometricAuthOutcome> authenticate({
    required bool allowDeviceCredential,
    required String title,
    String? subtitle,
    required String negativeButton,
  }) async {
    callCount++;
    lastAllowDeviceCredential = allowDeviceCredential;
    duringPrompt?.call();
    return nextOutcome;
  }
}

const _prompt = DeviceAuthPrompt(
  title: 'Unlock Fetu',
  subtitle: 'Confirm',
  negativeButton: 'Cancel',
);

class _WriteFailingStorage implements KeyValueStorage {
  @override
  Future<String?> read({required String key}) async => null;

  @override
  Future<void> write({required String key, required String value}) =>
      Future<void>.error(StateError('storage unavailable'));

  @override
  Future<void> delete({required String key}) async {}
}

class _ReadFailingSecureStorage implements KeyValueStorage {
  @override
  Future<String?> read({required String key}) =>
      Future<String?>.error(StateError('keystore unavailable'));

  @override
  Future<void> write({required String key, required String value}) async {}

  @override
  Future<void> delete({required String key}) async {}
}

class _ThrowingAttemptsService extends AppLockService {
  _ThrowingAttemptsService()
      : super(secureStorage: TestStorage(), settingsStorage: TestStorage());

  @override
  Future<int> loadFailedAttempts() =>
      Future<int>.error(StateError('storage unavailable'));

  @override
  Future<DateTime?> loadRetryAt() async => null;
}

class _ClearFailingService extends AppLockService {
  _ClearFailingService({
    required super.secureStorage,
    required super.settingsStorage,
  });

  @override
  Future<void> clearPin() =>
      Future<void>.error(StateError('secure storage unavailable'));
}

class _WritingAttemptsService extends AppLockService {
  _WritingAttemptsService()
      : super(secureStorage: TestStorage(), settingsStorage: TestStorage());

  @override
  Future<void> saveFailedAttempts(int failedAttempts) =>
      Future<void>.error(StateError('storage unavailable'));
}

void main() {
  late TestStorage settingsStorage;
  late FakeSecureStorage rawSecure;
  late SerializedSecureStorage secure;
  late AppLockService service;
  late DateTime now;

  setUp(() {
    settingsStorage = TestStorage();
    rawSecure = FakeSecureStorage();
    secure = SerializedSecureStorage(rawSecure);
    service = AppLockService(
      secureStorage: secure,
      settingsStorage: settingsStorage,
    );
    now = DateTime(2026, 12, 19, 12);
  });

  AppLockController create() =>
      AppLockController(service: service, now: () => now);

  test('холодный старт с PIN сразу закрывает приложение', () async {
    final first = create();
    await first.initialize();
    expect(first.isReady, isTrue);
    expect(first.locked, isFalse);
    expect(await first.enablePin('1234'), AppLockResult.success);

    final second = create();
    await second.initialize();

    expect(second.locked, isTrue);
    expect(await second.submitPin('0000'), AppLockResult.wrongPin);
    expect(second.locked, isTrue);
    expect(await second.submitPin('1234'), AppLockResult.success);
    expect(second.locked, isFalse);
  });

  test('после возврата запирает по выбранной задержке', () async {
    final controller = create();
    await controller.initialize();
    await controller.enablePin('1234');
    await controller.setReturnDelay(AppLockReturnDelay.oneMinute);

    controller.noteHidden();
    now = now.add(const Duration(seconds: 30));
    controller.noteResumed();
    expect(controller.locked, isFalse);

    controller.noteHidden();
    now = now.add(const Duration(minutes: 1, seconds: 1));
    controller.noteResumed();
    expect(controller.locked, isTrue);
  });

  test('задержка «сразу» запирает при любом возврате', () async {
    final controller = create();
    await controller.initialize();
    await controller.enablePin('1234');
    await controller.setReturnDelay(AppLockReturnDelay.immediate);

    controller.noteHidden();
    controller.noteResumed();

    expect(controller.locked, isTrue);
  });

  test('задержка после ошибок переживает перезапуск', () async {
    final first = create();
    await first.initialize();
    await first.enablePin('1234');
    first.lockNow();
    for (var i = 0; i < 3; i++) {
      expect(await first.submitPin('0000'), AppLockResult.wrongPin);
    }
    expect(first.isBlocked, isTrue);

    final second = create();
    await second.initialize();

    expect(second.locked, isTrue);
    expect(second.failedAttempts, 3);
    expect(second.isBlocked, isTrue);
    expect(await second.submitPin('1234'), AppLockResult.blocked);

    now = now.add(const Duration(seconds: 2));
    expect(await second.submitPin('1234'), AppLockResult.success);
  });

  test('после неудач включается нарастающая задержка', () async {
    final controller = create();
    await controller.initialize();
    await controller.enablePin('1234');
    controller.lockNow();

    expect(await controller.submitPin('0000'), AppLockResult.wrongPin);
    expect(await controller.submitPin('0000'), AppLockResult.wrongPin);
    expect(controller.isBlocked, isFalse);
    expect(await controller.submitPin('0000'), AppLockResult.wrongPin);
    expect(controller.failedAttempts, 3);
    expect(controller.isBlocked, isTrue);
    expect(controller.retryRemaining, const Duration(seconds: 2));

    expect(await controller.submitPin('1234'), AppLockResult.blocked);
    expect(controller.failedAttempts, 3);
    expect(controller.locked, isTrue);

    now = now.add(const Duration(seconds: 2));
    expect(controller.isBlocked, isFalse);
    expect(await controller.submitPin('1234'), AppLockResult.success);
    expect(controller.failedAttempts, 0);
  });

  test('смена и выключение требуют текущий PIN', () async {
    final controller = create();
    await controller.initialize();
    await controller.enablePin('1234');
    expect(
      await controller.changePin(currentPin: '0000', newPin: '5678'),
      AppLockResult.wrongPin,
    );
    expect(
      await controller.changePin(currentPin: '1234', newPin: '56'),
      AppLockResult.invalidPin,
    );

    expect(
      await controller.changePin(currentPin: '1234', newPin: '5678'),
      AppLockResult.success,
    );
    expect(controller.failedAttempts, 0);
    expect(await controller.disablePin('0000'), AppLockResult.wrongPin);
    expect(await controller.disablePin('5678'), AppLockResult.success);
    expect(controller.hasPin, isFalse);
    expect(controller.settings.enabled, isFalse);
  });

  test('ранняя проверка текущего PIN считает ошибки и сбрасывает их', () async {
    final controller = create();
    await controller.initialize();
    await controller.enablePin('1234');

    expect(
      await controller.verifyCurrentPin('0000'),
      AppLockResult.wrongPin,
    );
    expect(controller.failedAttempts, 1);
    expect(await controller.verifyCurrentPin('123'), AppLockResult.invalidPin);
    expect(await controller.verifyCurrentPin('1234'), AppLockResult.success);
    expect(controller.failedAttempts, 0);
    expect(controller.retryRemaining, Duration.zero);
  });

  test('выключение без PIN сбрасывает старый счётчик неудач', () async {
    await settingsStorage.write(
      key: AppLockConstants.failedAttemptsStorageKey,
      value: '2',
    );
    await settingsStorage.write(
      key: AppLockConstants.retryAtStorageKey,
      value:
          '${now.add(const Duration(seconds: 5)).toUtc().millisecondsSinceEpoch}',
    );
    final controller = create();
    await controller.initialize();
    expect(controller.failedAttempts, 2);
    expect(controller.isBlocked, isTrue);

    expect(await controller.disablePin('1234'), AppLockResult.success);

    expect(controller.failedAttempts, 0);
    expect(controller.isBlocked, isFalse);
    expect(await service.loadRetryAt(), isNull);
  });

  test('повторная установка PIN и смена без PIN дают явный итог', () async {
    final controller = create();
    await controller.initialize();
    expect(
      await controller.changePin(currentPin: '1234', newPin: '5678'),
      AppLockResult.notConfigured,
    );
    await controller.enablePin('1234');
    expect(await controller.enablePin('5678'), AppLockResult.alreadyConfigured);
    expect(await controller.submitPin('123'), AppLockResult.invalidPin);
  });

  test('после полного сброса состояние блокировки снимается', () async {
    final controller = create();
    await controller.initialize();
    await controller.enablePin('1234');
    await controller.setHideInRecents(true);
    controller.lockNow();
    await secure.deleteAll();
    await settingsStorage.clear();

    controller.resetAfterStorageClear();

    expect(controller.locked, isFalse);
    expect(controller.hasPin, isFalse);
    expect(controller.settings, const AppLockSettings());
  });

  test('«включено без PIN» остаётся закрытым до полного сброса', () async {
    await service.saveSettings(const AppLockSettings(enabled: true));
    final controller = create();

    await controller.initialize();

    expect(controller.locked, isTrue);
    expect(controller.hasPin, isFalse);
    expect(controller.settings.enabled, isTrue);
    expect(controller.needsPinRecovery, isTrue);
    expect(
      await controller.submitPin('1234'),
      AppLockResult.pinRecoveryRequired,
    );
    expect(
      await controller.disablePin('1234'),
      AppLockResult.pinRecoveryRequired,
    );
    expect(controller.locked, isTrue);
    expect(controller.settings.enabled, isTrue);
  });

  test('PIN, ставший доступным позже, открывает и восстанавливает состояние',
      () async {
    await service.saveSettings(const AppLockSettings(enabled: true));
    final controller = create();
    await controller.initialize();
    expect(controller.locked, isTrue);
    expect(controller.hasPin, isFalse);

    await service.setPin('1234');

    expect(await controller.submitPin('1234'), AppLockResult.success);
    expect(controller.locked, isFalse);
    expect(controller.hasPin, isTrue);
    expect(await controller.disablePin('1234'), AppLockResult.success);
  });

  test('повреждённые настройки не снимают PIN молча', () async {
    await settingsStorage.write(
      key: AppLockConstants.settingsStorageKey,
      value: 'не json',
    );
    final controller = create();

    await controller.initialize();

    expect(controller.locked, isTrue);
    expect(controller.settings.enabled, isTrue);
  });

  test('выключенный PIN со старым хешем можно задать заново', () async {
    await service.setPin('1234');
    final controller = create();
    await controller.initialize();

    expect(controller.locked, isFalse);
    expect(controller.hasPin, isTrue);
    expect(await controller.enablePin('5678'), AppLockResult.success);
    expect(await controller.disablePin('5678'), AppLockResult.success);
    expect(controller.hasPin, isFalse);
  });

  test('сбой защищённого хранилища не запирает и даёт storageError', () async {
    final failingService = AppLockService(
      secureStorage: _WriteFailingStorage(),
      settingsStorage: settingsStorage,
    );
    final controller = AppLockController(
      service: failingService,
      now: () => now,
    );
    await controller.initialize();

    expect(await controller.enablePin('1234'), AppLockResult.storageError);
    expect(controller.hasPin, isFalse);
    expect(controller.locked, isFalse);
  });

  test('константы задержки растут и упираются в потолок', () {
    expect(AppLockConstants.failureDelay(1), Duration.zero);
    expect(AppLockConstants.failureDelay(2), Duration.zero);
    expect(AppLockConstants.failureDelay(3), const Duration(seconds: 2));
    expect(AppLockConstants.failureDelay(4), const Duration(seconds: 4));
    expect(
      AppLockConstants.failureDelay(100),
      AppLockConstants.failureDelayMax,
    );
  });

  test('старый JSON настроек без mode читается как PIN без биометрии', () {
    final parsed = AppLockSettings.tryFromJsonString(
      '{"enabled":true,"return_delay":"fiveMinutes","hide_in_recents":true}',
    );
    expect(parsed, isNotNull);
    expect(parsed!.enabled, isTrue);
    expect(parsed.mode, AppLockMode.pin);
    expect(parsed.biometricWithPin, isFalse);
    expect(parsed.returnDelay, AppLockReturnDelay.fiveMinutes);
    expect(parsed.hideInRecents, isTrue);
  });

  test('режим deviceAuth работает без PIN и переживает перезапуск', () async {
    final auth = _FakeDeviceAuth();
    final first = AppLockController(
      service: service,
      deviceAuth: auth,
      now: () => now,
    );
    await first.initialize();
    expect(first.canUseDeviceAuth, isTrue);

    auth.nextOutcome = BiometricAuthOutcome.cancelled;
    expect(await first.enableDeviceAuth(_prompt), AppLockResult.cancelled);
    expect(first.isDeviceAuthActive, isFalse);

    auth.nextOutcome = BiometricAuthOutcome.success;
    expect(await first.enableDeviceAuth(_prompt), AppLockResult.success);
    expect(first.isDeviceAuthActive, isTrue);
    expect(first.hasPin, isFalse);
    expect(first.locked, isFalse);
    expect(auth.lastAllowDeviceCredential, isTrue);

    final second = AppLockController(
      service: service,
      deviceAuth: auth,
      now: () => now,
    );
    await second.initialize();
    expect(second.isDeviceAuthActive, isTrue);
    expect(second.locked, isTrue);

    auth.nextOutcome = BiometricAuthOutcome.lockout;
    expect(
      await second.unlockWithSystemAuth(_prompt),
      AppLockResult.biometricLockout,
    );
    expect(second.locked, isTrue);

    auth.nextOutcome = BiometricAuthOutcome.success;
    expect(await second.unlockWithSystemAuth(_prompt), AppLockResult.success);
    expect(second.locked, isFalse);
  });

  test('системный диалог отпечатка не вызывает самоблокировку при возврате',
      () async {
    final auth = _FakeDeviceAuth();
    final controller = AppLockController(
      service: service,
      deviceAuth: auth,
      now: () => now,
    );
    await controller.initialize();
    await controller.enableDeviceAuth(_prompt);
    await controller.setReturnDelay(AppLockReturnDelay.immediate);

    auth.duringPrompt = () {
      controller.noteHidden();
      now = now.add(const Duration(seconds: 5));
      controller.noteResumed();
    };
    expect(await controller.verifyDeviceAuth(_prompt), AppLockResult.success);
    expect(controller.locked, isFalse);
  });

  test('уход в фон во время системного диалога не теряется', () async {
    final auth = _FakeDeviceAuth();
    final controller = AppLockController(
      service: service,
      deviceAuth: auth,
      now: () => now,
    );
    await controller.initialize();
    await controller.enableDeviceAuth(_prompt);
    await controller.setReturnDelay(AppLockReturnDelay.immediate);

    auth.nextOutcome = BiometricAuthOutcome.cancelled;
    auth.duringPrompt = () {
      controller.noteHidden();
      now = now.add(const Duration(seconds: 5));
    };
    expect(await controller.verifyDeviceAuth(_prompt), AppLockResult.cancelled);

    controller.noteResumed();

    expect(controller.locked, isTrue);
  });

  test('отпечаток поверх PIN строго запрещает запасной код телефона', () async {
    final auth = _FakeDeviceAuth();
    final controller = AppLockController(
      service: service,
      deviceAuth: auth,
      now: () => now,
    );
    await controller.initialize();
    await controller.enablePin('1234');

    expect(
      await controller.setBiometricWithPin(true, prompt: _prompt),
      AppLockResult.success,
    );
    expect(auth.lastAllowDeviceCredential, isFalse);
    expect(controller.canUnlockPinWithBiometric, isTrue);

    controller.lockNow();
    auth.nextOutcome = BiometricAuthOutcome.success;
    expect(
      await controller.unlockWithSystemAuth(_prompt),
      AppLockResult.success,
    );
    expect(auth.lastAllowDeviceCredential, isFalse);
    expect(controller.locked, isFalse);
  });

  test('clearUnavailableDeviceAuth снимает защиту только если её нет у ОС',
      () async {
    final auth = _FakeDeviceAuth();
    final controller = AppLockController(
      service: service,
      deviceAuth: auth,
      now: () => now,
    );
    await controller.initialize();
    await controller.enableDeviceAuth(_prompt);
    controller.lockNow();

    expect(
      await controller.clearUnavailableDeviceAuth(),
      AppLockResult.biometricUnavailable,
    );
    expect(controller.locked, isTrue);

    auth.capability = BiometricCapability.unknown;
    expect(
      await controller.clearUnavailableDeviceAuth(),
      AppLockResult.biometricUnavailable,
    );
    expect(controller.locked, isTrue);

    auth.capability = BiometricCapability.unavailable;
    expect(
      await controller.clearUnavailableDeviceAuth(),
      AppLockResult.success,
    );
    expect(controller.settings.enabled, isFalse);
    expect(controller.locked, isFalse);
  });

  test('переключение режимов требует подтверждения текущего способа', () async {
    final auth = _FakeDeviceAuth();
    final controller = AppLockController(
      service: service,
      deviceAuth: auth,
      now: () => now,
    );
    await controller.initialize();
    await controller.enablePin('1234');
    expect(
      await controller.enableDeviceAuth(_prompt),
      AppLockResult.alreadyConfigured,
    );
    await controller.disablePin('1234');

    await controller.enableDeviceAuth(_prompt);
    expect(await controller.submitPin('1234'), AppLockResult.notConfigured);
    expect(await controller.enablePin('5678'), AppLockResult.alreadyConfigured);
    expect(await controller.verifyDeviceAuth(_prompt), AppLockResult.success);
    expect(await controller.enablePin('5678'), AppLockResult.success);
    expect(controller.isPinActive, isTrue);
    expect(controller.settings.biometricWithPin, isFalse);
  });

  test('ошибка чтения PIN не позволяет снять защиту без проверки', () async {
    await settingsStorage.write(
      key: AppLockConstants.settingsStorageKey,
      value: const AppLockSettings(enabled: true).toJsonString(),
    );
    final failingService = AppLockService(
      secureStorage: _ReadFailingSecureStorage(),
      settingsStorage: settingsStorage,
    );
    final controller = AppLockController(
      service: failingService,
      now: () => now,
    );

    await controller.initialize();

    expect(controller.locked, isTrue);
    // Раньше ошибка чтения превращалась в «PIN не задан» и снимала защиту
    // без ввода PIN — теперь это честная ошибка хранилища.
    expect(await controller.disablePin('1234'), AppLockResult.storageError);
    expect(controller.settings.enabled, isTrue);
    expect(controller.locked, isTrue);
  });

  test('ошибка чтения счётчика попыток не сбрасывает задержку в ноль',
      () async {
    final attempts = AppLockAttempts(
      _ThrowingAttemptsService(),
      () => now,
    );

    await attempts.initialize();

    expect(
      attempts.failedAttempts,
      greaterThan(AppLockConstants.failureFreeAttempts),
    );
    expect(attempts.isBlocked, isTrue);
    expect(attempts.retryRemaining, greaterThan(Duration.zero));
  });

  test('ошибка удаления PIN возвращает защиту и запирает экран', () async {
    final failing = _ClearFailingService(
      secureStorage: secure,
      settingsStorage: settingsStorage,
    );
    final controller = AppLockController(service: failing, now: () => now);
    await controller.initialize();
    await controller.enablePin('1234');
    expect(controller.locked, isFalse);

    expect(await controller.disablePin('1234'), AppLockResult.storageError);

    expect(controller.settings.enabled, isTrue);
    expect(controller.hasPin, isTrue);
    expect(controller.locked, isTrue);
  });

  test('попытка PIN учитывается до проверки и при сбое верификации', () async {
    final failingVerify = _VerifyFailingService(
      secureStorage: secure,
      settingsStorage: settingsStorage,
    );
    final attemptController = AppLockController(
      service: failingVerify,
      now: () => now,
    );
    await attemptController.initialize();
    await attemptController.enablePin('1234');
    attemptController.lockNow();

    expect(
      await attemptController.submitPin('0000'),
      AppLockResult.storageError,
    );
    expect(attemptController.failedAttempts, 1);
    expect(attemptController.locked, isTrue);
  });

  test('сбой записи счётчика не позволяет продолжать перебор без записи',
      () async {
    final attempts = AppLockAttempts(
      _WritingAttemptsService(),
      () => now,
    );

    expect(await attempts.beginAttempt(), isFalse);
    expect(attempts.isBlocked, isTrue);
    expect(attempts.retryRemaining, AppLockConstants.failureDelayMax);
  });
}

class _VerifyFailingService extends AppLockService {
  _VerifyFailingService({
    required super.secureStorage,
    required super.settingsStorage,
  });

  @override
  Future<bool> verifyPin(String pin) =>
      Future<bool>.error(StateError('keystore unavailable'));
}
