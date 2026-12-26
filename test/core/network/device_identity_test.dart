import 'dart:async';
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
  int readCalls = 0;
  Completer<void>? readGate;
  Completer<void>? deleteGate;
  bool holdReads = false;
  final List<Completer<void>> readGates = <Completer<void>>[];

  @override
  Future<void> delete({required String key}) async {
    final gate = deleteGate;
    if (gate != null) await gate.future;
    data.remove(key);
  }

  @override
  Future<String?> read({required String key}) async {
    readCalls++;
    if (holdReads) {
      final ownGate = Completer<void>();
      readGates.add(ownGate);
      await ownGate.future;
    }
    final gate = readGate;
    if (gate != null) await gate.future;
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

    test(
        'параллельные installId при первом запуске делят один ID и одну запись',
        () async {
      final gate = Completer<void>();
      final storage = _MemoryStorage()..readGate = gate;
      final identity = DeviceIdentity(storage: storage, random: Random(11));

      final pending = List.generate(6, (_) => identity.installId());
      await Future<void>.delayed(Duration.zero);
      gate.complete();
      final ids = await Future.wait(pending);

      expect(
        ids.toSet(),
        hasLength(1),
        reason: 'один общий HWID на все запросы',
      );
      expect(
        storage.writeCalls,
        1,
        reason: 'хранилище не перезаписывается гонкой',
      );
      expect(await identity.installId(), ids.first);
      final h1 = await identity.headers();
      final h2 = await identity.headers();
      expect(h1[SubscriptionConstants.hwidHeader], ids.first);
      expect(h2[SubscriptionConstants.hwidHeader], ids.first);
    });

    test('параллельные installId при сбое чтения делят один сессионный ID',
        () async {
      final gate = Completer<void>();
      final storage = _MemoryStorage(failReads: true)..readGate = gate;
      final identity = DeviceIdentity(storage: storage, random: Random(12));

      final pending = List.generate(5, (_) => identity.installId());
      await Future<void>.delayed(Duration.zero);
      gate.complete();
      final ids = await Future.wait(pending);

      expect(ids.toSet(), hasLength(1));
      expect(storage.writeCalls, 0);
      expect(await identity.installId(), ids.first);
    });

    test('reset и clearStored во время чтения отменяют запись устаревшего ID',
        () async {
      final gate = Completer<void>();
      final storage = _MemoryStorage()..readGate = gate;
      final identity = DeviceIdentity(storage: storage, random: Random(13));

      final staleFuture = identity.installId();
      await Future<void>.delayed(Duration.zero);
      await identity.clearStored();
      gate.complete();
      final staleId = await staleFuture;

      final freshId = await identity.installId();
      expect(
        staleId,
        freshId,
        reason: 'устаревший вызов присоединяется к актуальному ID, а не '
            'возвращает выброшенный случайный ID',
      );
      expect(
        storage.data[SubscriptionConstants.deviceIdStorageKey],
        freshId,
        reason: 'старый запрос не должен записать удалённый ID поверх сброса',
      );
      final afterRestart = DeviceIdentity(storage: storage, random: Random(99));
      expect(await afterRestart.installId(), freshId);
    });

    test(
      'завершение устаревшего запроса после reset не стирает новый общий запрос',
      () async {
        final storage = _MemoryStorage()..holdReads = true;
        final identity = DeviceIdentity(storage: storage, random: Random(14));

        final first = identity.installId();
        await Future<void>.delayed(Duration.zero);
        identity.reset();
        final second = identity.installId();
        await Future<void>.delayed(Duration.zero);

        // Первый (уже отменённый сбросом) запрос завершается, пока второй ещё ждёт.
        storage.readGates[0].complete();
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        final third = identity.installId();
        await Future<void>.delayed(Duration.zero);
        final readsWhileSecondPending = storage.readCalls;

        for (final gate in storage.readGates) {
          if (!gate.isCompleted) gate.complete();
        }
        final ids = await Future.wait(<Future<String>>[first, second, third]);

        expect(
          readsWhileSecondPending,
          2,
          reason: 'третий вызов обязан присоединиться ко второму запросу',
        );
        expect(
          ids.toSet(),
          hasLength(1),
          reason: 'после сброса все параллельные вызовы получают один ID',
        );
      },
    );

    test(
      'installId во время clearStored не оставляет удалённый ID в кэше после удаления',
      () async {
        const oldId = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
        final storage = _MemoryStorage();
        storage.data[SubscriptionConstants.deviceIdStorageKey] = oldId;
        final identity = DeviceIdentity(storage: storage, random: Random(15));
        expect(await identity.installId(), oldId);

        final gate = Completer<void>();
        storage.deleteGate = gate;
        final clearing = identity.clearStored();
        await Future<void>.delayed(Duration.zero);

        // Пока удаление ещё не дошло до защищённого хранилища, чтение видит старый ID.
        final duringId = await identity.installId();
        expect(duringId, oldId);

        gate.complete();
        await clearing;

        expect(
          storage.data[SubscriptionConstants.deviceIdStorageKey],
          isNull,
          reason: 'хранилище очищено',
        );
        final after = await identity.installId();
        expect(
          after,
          isNot(oldId),
          reason: 'после удаления из кэша не должен воскресать старый ID',
        );
        expect(await identity.installId(), after);
        expect(storage.data[SubscriptionConstants.deviceIdStorageKey], after);
      },
    );
  });
}
