/// Последовательная очередь операций над туннелем.
///
/// Инвариант №2: одновременно выполняется только одно изменение состояния.
library;

import 'dart:async';

/// Сериализует асинхронные операции, не блокируя очередь после ошибки.
class TunnelOperationQueue {
  Future<void>? _tail;

  /// Выполняет [action] после завершения предыдущей операции.
  Future<T> run<T>(Future<T> Function() action) async {
    final previous = _tail;
    final operation = Completer<void>();
    _tail = operation.future;

    // Хвост очереди завершается в finally и никогда не падает,
    // но защищаемся от ошибок предыдущей операции.
    await previous?.catchError((Object _) {});
    try {
      return await action();
    } finally {
      operation.complete();
    }
  }
}
