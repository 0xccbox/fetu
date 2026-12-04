import 'dart:math';

import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/core/network/device_identity.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStorage implements KeyValueStorage {
  final Map<String, String> data = <String, String>{};

  @override
  Future<void> delete({required String key}) async => data.remove(key);

  @override
  Future<String?> read({required String key}) async => data[key];

  @override
  Future<void> write({required String key, required String value}) async =>
      data[key] = value;
}

void main() {
  group('DeviceIdentity', () {
    test('создаёт случайный hex-ID и сохраняет его между запусками', () async {
      final storage = _MemoryStorage();
      final first = DeviceIdentity(storage: storage, random: Random(1));
      final id = await first.installId();

      expect(id, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(
        storage.data[SubscriptionConstants.deviceIdStorageKey],
        id,
      );

      // Новый экземпляр (перезапуск) читает тот же ID, а не создаёт новый.
      final second = DeviceIdentity(storage: storage, random: Random(2));
      expect(await second.installId(), id);
    });

    test('без хранилища ID стабилен в пределах сессии', () async {
      final identity = DeviceIdentity(random: Random(3));
      expect(await identity.installId(), await identity.installId());
    });

    test('заголовки содержат HWID, ОС и модель; версия — только ASCII',
        () async {
      final identity = DeviceIdentity(
        storage: _MemoryStorage(),
        random: Random(4),
        osName: 'android',
        osVersion: 'Версия 14 (SDK 34)',
      );
      final headers = await identity.headers();

      expect(headers[SubscriptionConstants.hwidHeader], hasLength(32));
      expect(headers[SubscriptionConstants.deviceOsHeader], 'Android');
      expect(
        headers[SubscriptionConstants.deviceModelHeader],
        SubscriptionConstants.deviceModelLabel,
      );
      final version = headers[SubscriptionConstants.osVersionHeader]!;
      expect(RegExp(r'^[\x20-\x7E]+$').hasMatch(version), isTrue);
    });
  });
}
