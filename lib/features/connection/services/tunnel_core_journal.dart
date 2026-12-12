/// Локальный журнал решений «какое ядро везёт подключение и почему».
///
/// Хранит только счётчики по парам «ядро + причина»: без узлов, адресов и
/// времени отдельных подключений. Ничего никуда не отправляет — цифры видит
/// сам пользователь в диагностике, а разработчики лишь тогда, когда он
/// поделится отчётом. По причинам «почему не shoes» видно, какой пробел ядра
/// закрывать первым, прежде чем убирать sing-box.
///
/// Считаются только сессии, которые действительно подключились: неудачная
/// попытка — не подключение, иначе проблемное устройство, где ядро не
/// стартует, выглядело бы самым «на shoes».
///
/// Журнал никогда не мешает подключению: сбой хранилища теряет один счётчик,
/// а не сессию.
library;

import 'package:flutter/foundation.dart';

import '../../../core/storage/key_value_storage.dart';
import '../models/tunnel_core_choice.dart';
import '../models/tunnel_core_journal_summary.dart';

/// Счётчики подключившихся сессий по ядрам и причинам выбора.
class TunnelCoreJournal extends ChangeNotifier {
  /// Создаёт журнал поверх [storage] и сразу начинает читать сохранённые
  /// счётчики; [now] подменяется в тестах.
  TunnelCoreJournal({
    required KeyValueStorage storage,
    DateTime Function()? now,
  })  : _storage = storage,
        _now = now ?? DateTime.now {
    // Чтение стартует при создании, без отдельного шага «загрузи»: журнал
    // читают синхронно (диагностика), а сессия могла пережить перезапуск
    // приложения — её ядро известно только из сохранённой записи.
    _restoring = _restore();
  }

  /// Ключ хранилища.
  static const String storageKey = 'connection.tunnel_core_journal';

  final KeyValueStorage _storage;
  final DateTime Function() _now;
  final Map<TunnelCoreChoice, int> _counts = <TunnelCoreChoice, int>{};
  DateTime? _since;
  TunnelCoreChoice? _lastChoice;

  /// Выбор сессии, которая началась, но ещё не подключилась.
  TunnelCoreChoice? _pending;

  /// Чтение сохранённой записи — одно на журнал.
  late final Future<void> _restoring;
  bool _disposed = false;

  /// Цепочка записей: счётчики меняются и сохраняются строго по очереди,
  /// иначе две быстрые сессии могли бы затереть друг друга.
  Future<void> _writes = Future<void>.value();

  /// Завершается, когда сохранённые счётчики прочитаны.
  ///
  /// Ошибки хранилища не пробрасывает; повреждённая запись журнала
  /// обнуляет — это вспомогательные данные.
  Future<void> get restored => _restoring;

  /// Начата новая сессия с таким выбором ядра.
  ///
  /// Выбор виден сразу же ([lastChoice]): сессия может подключаться
  /// несколько секунд, а диагностика — открыться в это время. В счётчик он
  /// попадает только с [sessionConnected]. Не бросает и ничего не пишет.
  void sessionStarted(TunnelCoreChoice choice) {
    _lastChoice = choice;
    _pending = choice;
    // Запись может догнать закрытие приложения: слушателей уже нет.
    if (!_disposed) notifyListeners();
  }

  /// Сессия подключилась: её выбор уходит в счётчик и на диск.
  ///
  /// Завершается, когда счётчик записан; ошибки хранилища не пробрасываются
  /// (обезличенно попадают в отладочный журнал). Сессия, восстановленная
  /// после перезапуска приложения, считается заново только после нового
  /// [sessionStarted] — повторное «подключено» той же сессии счёт не меняет.
  Future<void> sessionConnected() {
    final choice = _pending;
    if (choice == null) return Future<void>.value();
    _pending = null;
    return _writes = _writes.then((_) async {
      await _restoring;
      _counts.update(choice, (count) => count + 1, ifAbsent: () => 1);
      _since ??= _now();
      if (!_disposed) notifyListeners();
      await _storage.write(key: storageKey, value: summary.encode());
    }).catchError((Object error) {
      debugPrint('[TunnelCoreJournal] save failed: ${error.runtimeType}');
    });
  }

  /// Число подключений, учтённых для [choice].
  int count(TunnelCoreChoice choice) => _counts[choice] ?? 0;

  /// Всего учтённых подключений.
  int get total => summary.total;

  /// Когда учтено первое подключение (null — журнал пуст).
  DateTime? get since => _since;

  /// Выбор последней начатой сессии: пока она подключается или жива —
  /// это её ядро и причина.
  ///
  /// null — сессий ещё не было.
  TunnelCoreChoice? get lastChoice => _lastChoice;

  /// Снимок счётчиков для диагностики.
  TunnelCoreJournalSummary get summary => TunnelCoreJournalSummary(
        counts: Map.unmodifiable(_counts),
        since: _since,
        last: _lastChoice,
      );

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> _restore() async {
    try {
      final raw = await _storage.read(key: storageKey);
      final saved = raw == null ? null : TunnelCoreJournalSummary.decode(raw);
      if (saved == null) return;
      _counts
        ..clear()
        ..addAll(saved.counts);
      _since = saved.since;
      // Сессия могла начаться до конца чтения: её выбор уже записан.
      _lastChoice ??= saved.last;
    } on Object catch (error) {
      debugPrint('[TunnelCoreJournal] restore failed: ${error.runtimeType}');
    }
  }
}
