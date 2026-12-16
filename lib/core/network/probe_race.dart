/// Гонка независимых сетевых зондов по схеме Happy Eyeballs.
///
/// Раньше все проверочные URL запускались одновременно и не отменялись после
/// победы первого: каждый фоновый замер (задержка раз в 15 с, монитор здоровья
/// раз в 5 с) оставлял 3 лишних TLS-рукопожатия. Здесь кандидаты стартуют по
/// очереди с короткой паузой [stagger], а проигравшие отменяются, как только
/// один зонд ответил — трафик и батарея расходуются только на нужный канал.
library;

import 'dart:async';

/// Пауза перед запуском следующего кандидата гонки (RFC 8305, Happy Eyeballs).
const Duration probeRaceStagger = Duration(milliseconds: 250);

/// Один запуск зонда в гонке [raceProbes].
///
/// Транспорт регистрирует через [onCancel] обрыв запроса (например,
/// `CancelToken.cancel`); гонка вызывает его для проигравших кандидатов.
final class ProbeAttempt {
  bool _cancelled = false;
  void Function()? _onCancel;

  /// Отменён ли запуск (ответ уже не нужен).
  bool get isCancelled => _cancelled;

  /// Регистрирует действие отмены; при уже отменённом запуске выполняет сразу.
  void onCancel(void Function() action) {
    if (_cancelled) {
      action();
      return;
    }
    _onCancel = action;
  }

  /// Отменяет запуск ровно один раз.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    final action = _onCancel;
    _onCancel = null;
    action?.call();
  }
}

/// Гонка кандидатов [candidates]: первый успешный результат побеждает.
///
///  * кандидат 0 стартует сразу, следующий — через [stagger] или раньше, если
///    предыдущий уже завершился неудачей;
///  * при первом успехе остальные запущенные зонды отменяются, а ещё не
///    запущенные — не запускаются;
///  * если не преуспел никто, возвращается `null`.
///
/// [launch] получает индекс кандидата и [ProbeAttempt] для регистрации
/// отмены; [isSuccess] отличает успешный результат от неуспешного.
Future<T?> raceProbes<T>({
  required int candidates,
  required Future<T?> Function(int index, ProbeAttempt attempt) launch,
  required bool Function(T? value) isSuccess,
  Duration stagger = probeRaceStagger,
}) {
  if (candidates <= 0) return Future<T?>.value();
  final completer = Completer<T?>();
  final attempts = List<ProbeAttempt?>.filled(candidates, null);
  var next = 0;
  var remaining = candidates;
  var settled = false;
  Timer? staggerTimer;

  void finish(T? value, {int? winner}) {
    if (settled) return;
    settled = true;
    staggerTimer?.cancel();
    staggerTimer = null;
    for (var i = 0; i < attempts.length; i++) {
      if (i == winner) continue;
      attempts[i]?.cancel();
    }
    if (!completer.isCompleted) completer.complete(value);
  }

  late void Function() launchNext;

  void onFailure() {
    remaining--;
    if (remaining <= 0) {
      finish(null);
      return;
    }
    // Кандидат отвалился быстро — не ждём паузу, пробуем следующий сразу.
    if (staggerTimer != null) launchNext();
  }

  launchNext = () {
    if (settled || next >= candidates) return;
    staggerTimer?.cancel();
    staggerTimer = null;
    final index = next++;
    final attempt = ProbeAttempt();
    attempts[index] = attempt;
    Future<T?>(() => launch(index, attempt)).then((value) {
      if (settled) return;
      if (isSuccess(value)) {
        finish(value, winner: index);
        return;
      }
      if (attempt.isCancelled) return;
      onFailure();
    }).catchError((Object _) {
      if (settled || attempt.isCancelled) return;
      onFailure();
    });
    if (next < candidates) {
      staggerTimer = Timer(stagger, launchNext);
    }
  };

  launchNext();
  return completer.future;
}
