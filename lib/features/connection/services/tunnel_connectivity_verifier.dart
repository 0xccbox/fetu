/// Верификация реального прохождения трафика через туннель.
///
/// Нативный слой сообщает «connected» сразу после поднятия TUN, но это не
/// значит, что канал до интернета жив. Зонд (HTTP 204 через общий пул,
/// AGENTS.md правило 3) закрывает дыру «Защищено, а интернета нет».
library;

import 'dart:async';

import '../../../core/constants/diagnostics_constants.dart';
import '../../../core/network/probe_race.dart';

/// Один зонд: true — трафик проходит, false — нет.
typedef TunnelConnectivityProbe = Future<bool> Function(Duration timeout);

/// Отменяемый вариант зонда: получает [ProbeAttempt] для обрыва HTTP-запросов.
typedef TunnelCancellableProbe = Future<bool> Function(
  Duration timeout,
  ProbeAttempt attempt,
);

/// Проверяет, что через туннель реально ходит трафик.
///
/// Пробует несколько раз с паузой: канал может подниматься не мгновенно.
class TunnelConnectivityVerifier {
  /// Создаёт верификатор.
  ///
  /// [probe] — транспорт зонда (в тестах подменяется);
  /// [cancellableProbe] — необязательный отменяемый транспорт (приоритетнее [probe]).
  TunnelConnectivityVerifier({
    required TunnelConnectivityProbe probe,
    TunnelCancellableProbe? cancellableProbe,
    Duration timeout = DiagnosticsConstants.connectivityVerificationTimeout,
    int attempts = DiagnosticsConstants.connectivityVerificationAttempts,
    Duration retryDelay =
        DiagnosticsConstants.connectivityVerificationRetryDelay,
    Duration extraProbeBudget = Duration.zero,
  })  : _probe = probe,
        _cancellableProbe = cancellableProbe,
        _timeout = timeout,
        _attempts = attempts,
        _retryDelay = retryDelay,
        _extraProbeBudget = extraProbeBudget;

  final TunnelConnectivityProbe _probe;
  final TunnelCancellableProbe? _cancellableProbe;
  final Duration _timeout;
  final int _attempts;
  final Duration _retryDelay;
  final Duration _extraProbeBudget;

  /// Таймаут одной попытки в миллисекундах (для внешнего бюджета проверки).
  int get timeoutMs => _timeout.inMilliseconds;

  /// Число попыток проверки (для внешнего бюджета проверки).
  int get attempts => _attempts;

  /// Пауза между попытками (для внешнего бюджета проверки).
  Duration get retryDelay => _retryDelay;

  /// Дополнительный запас времени на попытку (если внутри зонда есть вторичная проба).
  Duration get extraProbeBudget => _extraProbeBudget;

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

  /// Выполняет серию попыток; [attempt] останавливает цикл и отменяет запросы.
  ///
  /// [timeout], [attempts] и [retryDelay] позволяют ускорить проверку при
  /// live-переключении без создания второго верификатора. Не затягивают
  /// ожидание дольше заданных при создании лимитов.
  ///
  /// Returns: true, если хотя бы один зонд прошёл успешно.
  Future<bool> verify({
    ProbeAttempt? attempt,
    Duration? timeout,
    int? attempts,
    Duration? retryDelay,
  }) async {
    final effectiveTimeout =
        timeout != null && timeout > Duration.zero && timeout < _timeout
            ? timeout
            : _timeout;
    final requestedAttempts =
        attempts != null && attempts > 0 && attempts < _attempts
            ? attempts
            : _attempts;
    final effectiveAttempts = requestedAttempts < 1 ? 1 : requestedAttempts;
    final effectiveRetryDelay =
        retryDelay != null && !retryDelay.isNegative && retryDelay < _retryDelay
            ? retryDelay
            : _retryDelay;
    for (var i = 0; i < effectiveAttempts; i++) {
      if (attempt?.isCancelled == true) return false;
      if (i > 0) {
        await Future<void>.delayed(effectiveRetryDelay);
        if (attempt?.isCancelled == true) return false;
      }
      try {
        final ok = await _runProbe(effectiveTimeout, attempt);
        if (ok) return true;
      } catch (_) {
        // Зонд упал — считаем попытку неуспешной и продолжаем.
      }
    }
    return false;
  }

  /// Один зонд с жёстким внешним пределом времени (на случай зависшего сокета).
  Future<bool> probeOnce(Duration timeout, {ProbeAttempt? attempt}) {
    final local = attempt ?? ProbeAttempt();
    return Future<bool>.sync(() => _runProbe(timeout, local)).timeout(
      timeout,
      onTimeout: () {
        local.cancel();
        return false;
      },
    ).then((value) => value == true, onError: (_) => false);
  }

  Future<bool> _runProbe(Duration timeout, ProbeAttempt? attempt) {
    final cancellable = _cancellableProbe;
    if (cancellable != null) {
      return cancellable(timeout, attempt ?? ProbeAttempt());
    }
    return _probe(timeout);
  }
}
