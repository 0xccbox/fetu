import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/features/connection/models/tunnel_core.dart';
import 'package:fetu/features/connection/models/tunnel_core_choice.dart';
import 'package:fetu/features/connection/services/tunnel_core_journal.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

const _preferred = TunnelCoreChoice(
  TunnelCore.shoes,
  TunnelCoreChoiceReason.preferred,
);
const _reality = TunnelCoreChoice.fallback(
  TunnelCoreChoiceReason.realityCamouflage,
);

/// Проводит сессию от начала до состояния «подключено».
Future<void> _connected(
  TunnelCoreJournal journal,
  TunnelCoreChoice choice,
) async {
  journal.sessionStarted(choice);
  await journal.sessionConnected();
}

/// Хранилище, которое не умеет писать и читать: подключение важнее счётчика.
class _BrokenStorage implements KeyValueStorage {
  @override
  Future<void> write({required String key, required String value}) async =>
      throw StateError('disk full');

  @override
  Future<String?> read({required String key}) async =>
      throw StateError('disk unreadable');

  @override
  Future<void> delete({required String key}) async {}
}

/// Хранилище с убывающей задержкой записи: у реализации без цепочки первая
/// запись завершается последней, и на диске остаётся счёт «1».
class _SlowStorage implements KeyValueStorage {
  final Map<String, String> _data = <String, String>{};
  int _startedWrites = 0;

  @override
  Future<void> write({required String key, required String value}) async {
    final ticket = ++_startedWrites;
    await Future<void>.delayed(Duration(milliseconds: 40 ~/ ticket));
    _data[key] = value;
  }

  @override
  Future<String?> read({required String key}) async => _data[key];

  @override
  Future<void> delete({required String key}) async {
    _data.remove(key);
  }
}

void main() {
  group('TunnelCoreJournal', () {
    test('считает подключения по ядру и причине', () async {
      final journal = TunnelCoreJournal(storage: TestStorage());
      await _connected(journal, _preferred);
      await _connected(journal, _preferred);
      await _connected(journal, _reality);

      expect(journal.count(_preferred), 2);
      expect(journal.count(_reality), 1);
      expect(journal.total, 3);
    });

    test('попытка, которая не подключилась, — не подключение', () async {
      // Ядро выбрали, а сессия не стартовала: счётчик shoes расти не должен,
      // иначе проблемное устройство выглядело бы самым «на shoes».
      final journal = TunnelCoreJournal(storage: TestStorage());
      journal.sessionStarted(_preferred);

      expect(journal.total, 0);
      expect(journal.since, isNull);
      // Пока сессия идёт, её выбор уже виден.
      expect(journal.lastChoice, _preferred);
    });

    test('повторное «подключено» в той же сессии счёт не задваивает', () async {
      final journal = TunnelCoreJournal(storage: TestStorage());
      journal.sessionStarted(_preferred);
      await journal.sessionConnected();
      await journal.sessionConnected();

      expect(journal.count(_preferred), 1);
    });

    test('сессия, восстановленная после перезапуска, не считается заново',
        () async {
      final storage = TestStorage();
      await _connected(TunnelCoreJournal(storage: storage), _reality);

      final journal = TunnelCoreJournal(storage: storage);
      await journal.restored;
      // Приложение запустилось, туннель жив и снова сообщил «подключено».
      await journal.sessionConnected();

      expect(journal.count(_reality), 1);
      expect(journal.lastChoice, _reality);
    });

    test('переживает перезапуск через хранилище', () async {
      final storage = TestStorage();
      final first = TunnelCoreJournal(
        storage: storage,
        now: () => DateTime.utc(2026, 12, 11, 12),
      );
      await _connected(first, _reality);
      await _connected(first, _reality);

      final second = TunnelCoreJournal(storage: storage);
      await second.restored;

      expect(second.count(_reality), 2);
      expect(second.total, 2);
      expect(second.since, DateTime.utc(2026, 12, 11, 12));
    });

    test('новый журнал сам читает прошлую запись — до первого подключения',
        () async {
      final storage = TestStorage();
      await _connected(TunnelCoreJournal(storage: storage), _reality);

      // Приложение перезапущено, сессия жива: журнал только создали,
      // подключений в этом запуске ещё не было. Никто не просил его читать.
      final journal = TunnelCoreJournal(storage: storage);
      await journal.restored;

      expect(journal.lastChoice, _reality);
      expect(journal.count(_reality), 1);
    });

    test('дата первого подключения не перезаписывается', () async {
      var now = DateTime.utc(2026, 12, 11, 12);
      final journal = TunnelCoreJournal(storage: TestStorage(), now: () => now);

      await _connected(journal, _preferred);
      now = now.add(const Duration(days: 3));
      await _connected(journal, _preferred);

      expect(journal.since, DateTime.utc(2026, 12, 11, 12));
    });

    test('одновременные сессии не теряются ни в памяти, ни на диске', () async {
      final storage = _SlowStorage();
      final journal = TunnelCoreJournal(storage: storage);

      await Future.wait<void>([
        for (var i = 0; i < 20; i++) _connected(journal, _preferred),
      ]);

      expect(journal.count(_preferred), 20);
      final reloaded = TunnelCoreJournal(storage: storage);
      await reloaded.restored;
      expect(reloaded.count(_preferred), 20);
    });

    test('повреждённая запись начинает журнал заново', () async {
      final storage = TestStorage();
      await storage.write(
        key: TunnelCoreJournal.storageKey,
        value: '{не json',
      );
      final journal = TunnelCoreJournal(storage: storage);

      await journal.restored;
      expect(journal.total, 0);

      await _connected(journal, _preferred);
      expect(journal.count(_preferred), 1);
    });

    test('незнакомые ядра и причины из старой записи пропускаются', () async {
      final storage = TestStorage();
      await storage.write(
        key: TunnelCoreJournal.storageKey,
        value: '{"v":1,"counts":{'
            '"openvpn|preferred":5,'
            '"singBox|y2k":7,'
            '"singBox|platformDefault":2}}',
      );
      final journal = TunnelCoreJournal(storage: storage);

      await journal.restored;

      expect(journal.total, 2);
      expect(
        journal.count(
          const TunnelCoreChoice(
            TunnelCore.singBox,
            TunnelCoreChoiceReason.platformDefault,
          ),
        ),
        2,
      );
    });

    test('сбой хранилища не ломает вызывающего и не теряет счёт в памяти',
        () async {
      final journal = TunnelCoreJournal(storage: _BrokenStorage());

      await expectLater(_connected(journal, _preferred), completes);
      await expectLater(_connected(journal, _preferred), completes);

      expect(journal.count(_preferred), 2);
    });

    test('уведомляет слушателей о начале и о подключении сессии', () async {
      final journal = TunnelCoreJournal(storage: TestStorage());
      var notified = 0;
      journal.addListener(() => notified++);

      await _connected(journal, _preferred);

      expect(notified, 2);
    });

    test('последний выбор виден сразу и переживает перезапуск', () async {
      final storage = TestStorage();
      final journal = TunnelCoreJournal(storage: storage);
      expect(journal.lastChoice, isNull);

      // Диагностика может открыться, пока сессия ещё подключается.
      journal.sessionStarted(_reality);
      expect(journal.lastChoice, _reality);
      await journal.sessionConnected();

      final reloaded = TunnelCoreJournal(storage: storage);
      await reloaded.restored;
      expect(reloaded.lastChoice, _reality);
    });

    test('подключение во время чтения хранилища не затирается старым выбором',
        () async {
      final storage = TestStorage();
      final previous = TunnelCoreJournal(storage: storage);
      await _connected(previous, _reality);

      // Новый процесс: чтение ещё идёт, а пользователь уже подключился.
      final journal = TunnelCoreJournal(storage: storage);
      await _connected(journal, _preferred);

      expect(journal.lastChoice, _preferred);
      expect(journal.count(_reality), 1);
      expect(journal.count(_preferred), 1);
    });

    test('запись, догнавшая закрытие журнала, сохраняется без сбоя', () async {
      final storage = TestStorage();
      final journal = TunnelCoreJournal(storage: storage);
      await _connected(journal, _preferred);

      // Приложение закрывается, а счётчик ещё записывается.
      journal.sessionStarted(_reality);
      final saving = journal.sessionConnected();
      journal.dispose();

      await expectLater(saving, completes);

      final reloaded = TunnelCoreJournal(storage: storage);
      await reloaded.restored;
      expect(reloaded.count(_reality), 1);
      expect(reloaded.lastChoice, _reality);
    });
  });
}
