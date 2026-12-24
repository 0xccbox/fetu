import 'dart:convert';

import 'package:fetu/core/constants/app_lock_constants.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/features/settings/models/app_lock_state.dart';
import 'package:fetu/features/settings/services/app_lock_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_secure_storage.dart';
import '../../../helpers/test_storage.dart';

void main() {
  late FakeSecureStorage rawSecure;
  late SerializedSecureStorage secure;
  late TestStorage settingsStorage;
  late AppLockService service;

  setUp(() {
    rawSecure = FakeSecureStorage();
    secure = SerializedSecureStorage(rawSecure);
    settingsStorage = TestStorage();
    service = AppLockService(
      secureStorage: secure,
      settingsStorage: settingsStorage,
    );
  });

  test('PIN хранится только солёным Argon2id-хешем в защищённом хранилище',
      () async {
    await service.setPin('1234');

    final raw = await secure.read(key: AppLockConstants.pinStorageKey);
    expect(raw, isNotNull);
    final record = jsonDecode(raw!) as Map<String, dynamic>;
    expect(record['kdf'], 'argon2id');
    expect(record['v'], 1);
    expect(
      base64Decode(record['salt'] as String).length,
      AppLockConstants.saltBytes,
    );
    expect(
      base64Decode(record['hash'] as String).length,
      AppLockConstants.hashBytes,
    );
    expect(raw, isNot(contains('"pin"')));
    expect(raw, isNot(contains('1234')));
    expect(
      await settingsStorage.read(
        key: AppLockConstants.settingsStorageKey,
      ),
      isNull,
    );

    expect(await service.hasPin(), isTrue);
    expect(await service.verifyPin('1234'), isTrue);
    expect(await service.verifyPin('4321'), isFalse);
  });

  test('одинаковый PIN получает разную соль и хеш', () async {
    await service.setPin('1234');
    final first = await secure.read(key: AppLockConstants.pinStorageKey);
    await service.setPin('1234');
    final second = await secure.read(key: AppLockConstants.pinStorageKey);

    expect(first, isNot(second));
    expect(await service.verifyPin('1234'), isTrue);
  });

  test('неверный формат PIN отклоняется без записи', () async {
    await expectLater(service.setPin('123'), throwsArgumentError);
    await expectLater(service.setPin('12a4'), throwsArgumentError);
    await expectLater(service.setPin('123456789'), throwsArgumentError);
    expect(await service.hasPin(), isFalse);
    expect(await service.verifyPin('1234'), isFalse);
  });

  test('испорченная запись считается отсутствием PIN, а не падением', () async {
    await secure.write(
      key: AppLockConstants.pinStorageKey,
      value: '{"v":1,"kdf":"argon2id","memory":999999999}',
    );

    expect(await service.hasPin(), isFalse);
    expect(await service.verifyPin('1234'), isFalse);
  });

  test('настройки блокировки сохраняются и читаются', () async {
    const settings = AppLockSettings(
      enabled: true,
      returnDelay: AppLockReturnDelay.fiveMinutes,
      hideInRecents: true,
    );
    await service.saveSettings(settings);

    expect(await service.loadSettings(), settings);
  });

  test('битые настройки не превращаются молча в «выключено»', () async {
    await settingsStorage.write(
      key: AppLockConstants.settingsStorageKey,
      value: 'не json',
    );

    await expectLater(service.loadSettings(), throwsFormatException);
  });

  test('битое поле задержки не сбрасывает остальные настройки блокировки',
      () async {
    await settingsStorage.write(
      key: AppLockConstants.settingsStorageKey,
      value: '{"enabled":true,"return_delay":123,"hide_in_recents":true}',
    );

    final settings = await service.loadSettings();

    expect(settings.enabled, isTrue);
    expect(settings.returnDelay, AppLockReturnDelay.oneMinute);
    expect(settings.hideInRecents, isTrue);
  });

  test('небулево enabled считается повреждением и не снимает защиту', () async {
    await settingsStorage.write(
      key: AppLockConstants.settingsStorageKey,
      value: '{"enabled":"false"}',
    );

    await expectLater(service.loadSettings(), throwsFormatException);
  });

  test('PIN не попадает в debug-логи', () async {
    final logs = <String>[];
    final previous = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) logs.add(message);
    };
    try {
      await service.setPin('24681357');
      await service.verifyPin('00000000');
      await service.verifyPin('24681357');
      await service.clearPin();
    } finally {
      debugPrint = previous;
    }

    expect(logs.join('\n'), isNot(contains('24681357')));
    expect(logs.join('\n'), isNot(contains('00000000')));
  });
}
