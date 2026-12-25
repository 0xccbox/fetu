import 'dart:math';

import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/network/device_identity.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStorage implements KeyValueStorage {
  _MemoryStorage({this.failReads = false, this.failWrites = false});

  final Map<String, String> data = <String, String>{};
  bool failReads;
  bool failWrites;
  int writeCalls = 0;

  @override
  Future<void> delete({required String key}) async => data.remove(key);

  @override
  Future<String?> read({required String key}) async {
    if (failReads) {
      throw StateError('storage read failure at secret-host.example');
    }
    return data[key];
  }

  @override
  Future<void> write({required String key, required String value}) async {
    writeCalls++;
    if (failWrites) throw StateError('storage write failure');
    data[key] = value;
  }
}

void main() {
  tearDown(CoreEventLog.instance.resetAll);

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

    test(
        'при ошибке чтения хранилища НЕ перезаписывает сохранённый HWID новым случайным',
        () async {
      final storage = _MemoryStorage(failReads: true);
      const originalId = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      storage.data[SubscriptionConstants.deviceIdStorageKey] = originalId;

      final identity = DeviceIdentity(storage: storage, random: Random(7));
      final sessionId = await identity.installId();

      expect(sessionId, isNot(originalId));
      expect(
        await identity.installId(),
        sessionId,
        reason: 'стабилен в сессии',
      );
      expect(storage.writeCalls, 0, reason: 'запись при сбое чтения запрещена');
      expect(
        storage.data[SubscriptionConstants.deviceIdStorageKey],
        originalId,
      );

      final messages =
          CoreEventLog.instance.entries.map((e) => e.message).join(' ');
      expect(messages, contains('device_id_read_failed'));
      expect(messages, isNot(contains('secret-host.example')));

      // После восстановления хранилища reset позволяет вернуть исходный HWID.
      storage.failReads = false;
      identity.reset();
      expect(await identity.installId(), originalId);
    });

    test('при ошибке записи нового ID использует его в сессии и не падает',
        () async {
      final storage = _MemoryStorage(failWrites: true);
      final identity = DeviceIdentity(storage: storage, random: Random(9));

      final id = await identity.installId();
      expect(id, hasLength(32));
      expect(await identity.installId(), id);
      expect(storage.data, isEmpty);

      final messages =
          CoreEventLog.instance.entries.map((e) => e.message).join(' ');
      expect(messages, contains('device_id_write_failed'));
    });
  });
}
