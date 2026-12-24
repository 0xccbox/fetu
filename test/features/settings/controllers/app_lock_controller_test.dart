import 'package:fetu/core/constants/app_lock_constants.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/models/app_lock_state.dart';
import 'package:fetu/features/settings/services/app_lock_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_secure_storage.dart';
import '../../../helpers/test_storage.dart';

class _WriteFailingStorage implements KeyValueStorage {
  @override
  Future<String?> read({required String key}) async => null;

  @override
  Future<void> write({required String key, required String value}) =>
      Future<void>.error(StateError('storage unavailable'));

  @override
  Future<void> delete({required String key}) async {}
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
    expect(await controller.submitPin('1234'), AppLockResult.wrongPin);
    expect(controller.locked, isTrue);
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
}
