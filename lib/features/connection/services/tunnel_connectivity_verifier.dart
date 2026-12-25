/// Верификация реального прохождения трафика через туннель.
///
/// Нативный слой сообщает «connected» сразу после поднятия TUN, но это не
/// значит, что канал до интернета жив. Зонд (HTTP 204 через общий пул,
/// AGENTS.md правило 3) закрывает дыру «Защищено, а интернета нет».
library;

import 'dart:async';

import '../../../core/constants/diagnostics_constants.dart';

/// Один зонд: true — трафик проходит, false — нет.
typedef TunnelConnectivityProbe = Future<bool> Function(Duration timeout);

/// Проверяет, что через туннель реально ходит трафик.
///
/// Пробует несколько раз с паузой: канал может подниматься не мгновенно.
class TunnelConnectivityVerifier {
  /// Создаёт верификатор.
  ///
  /// [probe] — транспорт зонда (в тестах подменяется).
  TunnelConnectivityVerifier({
    required TunnelConnectivityProbe probe,
    Duration timeout = DiagnosticsConstants.connectivityVerificationTimeout,
    int attempts = DiagnosticsConstants.connectivityVerificationAttempts,
    Duration retryDelay =
        DiagnosticsConstants.connectivityVerificationRetryDelay,
  })  : _probe = probe,
        _timeout = timeout,
        _attempts = attempts,
        _retryDelay = retryDelay;

  final TunnelConnectivityProbe _probe;
  final Duration _timeout;
  final int _attempts;
  final Duration _retryDelay;

  /// Гонка нескольких независимых зондов: true сразу после первого успеха,
  /// false — только если все зонды завершились неудачей.
  static Future<bool> raceProbes(
    Iterable<Future<bool> Function()> probes,
  ) {
    final items = probes.toList(growable: false);
    if (items.isEmpty) return Future<bool>.value(false);
    final completer = Completer<bool>();
    var remaining = items.length;
    for (final run in items) {
      unawaited(
        Future<bool>(() => run()).then((ok) {
          if (ok && !completer.isCompleted) {
            completer.complete(true);
          }
        }).catchError((Object _) {
          // Считаем конкретный зонд неуспешным, не роняя остальные.
        }).whenComplete(() {
          remaining--;
          if (remaining == 0 && !completer.isCompleted) {
            completer.complete(false);
          }
        }),
      );
    }
    return completer.future;
  }

  /// Выполняет серию попыток.
  ///
  /// Returns: true, если хотя бы один зонд прошёл успешно.
  Future<bool> verify() async {
    for (var attempt = 0; attempt < _attempts; attempt++) {
      if (attempt > 0) await Future<void>.delayed(_retryDelay);
      try {
        if (await _probe(_timeout)) return true;
      } catch (_) {
        // Зонд упал — считаем попытку неуспешной и продолжаем.
      }
    }
    return false;
  }

  /// Один зонд с жёстким внешним пределом времени (на случай зависшего сокета).
  Future<bool> probeOnce(Duration timeout) =>
      Future<bool>.sync(() => _probe(timeout))
          .timeout(timeout, onTimeout: () => false)
          .then((value) => value == true, onError: (_) => false);
}
