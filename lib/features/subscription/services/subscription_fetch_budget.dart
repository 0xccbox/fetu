part of 'subscription_fetcher.dart';

/// Бюджет времени на всю загрузку подписки (повторы и зеркала вместе).
final class _FetchBudget {
  _FetchBudget(this._limit) : _watch = Stopwatch()..start();

  final Duration _limit;
  final Stopwatch _watch;
  Duration _slept = Duration.zero;

  Duration get used => _watch.elapsed + _slept;

  bool get exhausted => used >= _limit;

  /// Сколько времени ещё остаётся на запрос (не меньше миллисекунды).
  Duration get remaining {
    final left = _limit - used;
    return left > Duration.zero ? left : const Duration(milliseconds: 1);
  }

  /// Можно ли ещё подождать [delay] и повторить попытку.
  bool canSleep(Duration delay) {
    if (used + delay >= _limit) return false;
    _slept += delay;
    return true;
  }
}
