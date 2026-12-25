/// Очередь слотов с приоритетом для ограничения одновременных сетевых зондов.
///
/// Гарантирует общий потолок [maxConcurrent] на всё приложение: видимые
/// провайдеры и ручная проверка (`priority = 0`) всегда проходят раньше
/// фоновой очереди (`priority = 1`). Поддерживает отмену и повышение
/// приоритета по [group] (попытка проверки конкретного провайдера).
library;

import 'dart:async';

/// Одноразовый маркер занятого слота [PriorityProbePool].
///
/// Повторный вызов [release] безопасен и не нарушает счётчик активных слотов.
class ProbeSlot {
  ProbeSlot._(this._pool);

  final PriorityProbePool _pool;
  bool _released = false;

  /// Освобождает слот ровно один раз.
  void release() {
    if (_released) return;
    _released = true;
    _pool._releaseOne();
  }
}

/// Ограничивает число одновременно работающих проверок с учётом приоритета.
class PriorityProbePool {
  /// Создаёт пул минимум на 1 и не более чем на [maxConcurrent] слотов.
  PriorityProbePool({required int maxConcurrent})
      : maxConcurrent = maxConcurrent < 1 ? 1 : maxConcurrent;

  /// Максимальное число одновременно занятых слотов.
  final int maxConcurrent;

  final List<_ProbeWaiter> _waiters = [];
  int _active = 0;
  int _nextSeq = 0;
  bool _disposed = false;

  /// Занимает слот с приоритетом [priority] (меньше число — выше приоритет).
  ///
  /// Возвращает `null`, если задача отменена через [cancelGroup] или пул
  /// уничтожен во время ожидания.
  Future<ProbeSlot?> acquire({int priority = 0, Object? group}) {
    if (_disposed) return Future<ProbeSlot?>.value();
    if (_active < maxConcurrent) {
      _active++;
      return Future<ProbeSlot?>.value(ProbeSlot._(this));
    }
    final completer = Completer<ProbeSlot?>();
    _waiters.add(_ProbeWaiter(priority, _nextSeq++, group, completer));
    return completer.future;
  }

  /// Повышает приоритет всех ожидающих задач группы [group] (меньше число — выше).
  void promoteGroup(Object group, int priority) {
    for (final waiter in _waiters) {
      if (identical(waiter.group, group) && priority < waiter.priority) {
        waiter.priority = priority;
      }
    }
  }

  /// Немедленно отменяет все ожидающие задачи группы [group].
  void cancelGroup(Object group) {
    _waiters.removeWhere((waiter) {
      if (!identical(waiter.group, group)) return false;
      if (!waiter.completer.isCompleted) waiter.completer.complete(null);
      return true;
    });
  }

  void _releaseOne() {
    if (_active > 0) _active--;
    while (!_disposed && _active < maxConcurrent && _waiters.isNotEmpty) {
      var bestIndex = 0;
      var best = _waiters[0];
      for (var i = 1; i < _waiters.length; i++) {
        final candidate = _waiters[i];
        if (candidate.priority < best.priority ||
            (candidate.priority == best.priority && candidate.seq < best.seq)) {
          bestIndex = i;
          best = candidate;
        }
      }
      _waiters.removeAt(bestIndex);
      _active++;
      if (!best.completer.isCompleted) {
        best.completer.complete(ProbeSlot._(this));
      } else {
        _active--;
      }
    }
  }

  /// Отменяет все ожидающие задачи, чтобы ни один Future не завис навсегда.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final waiter in _waiters) {
      if (!waiter.completer.isCompleted) waiter.completer.complete(null);
    }
    _waiters.clear();
  }
}

class _ProbeWaiter {
  _ProbeWaiter(this.priority, this.seq, this.group, this.completer);

  int priority;
  final int seq;
  final Object? group;
  final Completer<ProbeSlot?> completer;
}
