import '../../../core/constants/app_lock_constants.dart';
import '../services/app_lock_service.dart';

/// Счётчик неудачных попыток ввода PIN и нарастающая задержка.
///
/// Хранит состояние в памяти и синхронизирует с обычными настройками, чтобы
/// задержка переживала перезапуск приложения.
final class AppLockAttempts {
  /// Создаёт счётчик поверх [service] и часов [now].
  AppLockAttempts(this._service, this._now);

  final AppLockService _service;
  final DateTime Function() _now;

  int _failedAttempts = 0;
  DateTime? _retryAt;

  /// Сколько неудачных попыток подряд.
  int get failedAttempts => _failedAttempts;

  /// Сколько ещё ждать перед следующей попыткой (ноль — можно пробовать).
  Duration get retryRemaining {
    final retryAt = _retryAt;
    if (retryAt == null) return Duration.zero;
    final left = retryAt.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  /// Действует ли сейчас задержка после ошибок.
  bool get isBlocked => retryRemaining > Duration.zero;

  /// Загружает сохранённые счётчик и время разблокировки.
  Future<void> initialize() async {
    _failedAttempts = await _service.loadFailedAttempts();
    _retryAt = await _service.loadRetryAt();
  }

  /// Учитывает неудачную попытку и сохраняет новую задержку.
  Future<void> recordFailure() async {
    _failedAttempts++;
    final delay = AppLockConstants.failureDelay(_failedAttempts);
    _retryAt = delay > Duration.zero ? _now().add(delay) : null;
    try {
      await _service.saveFailedAttempts(_failedAttempts);
      await _service.saveRetryAt(_retryAt);
    } on Object {
      // Счётчик в памяти всё равно ограничивает перебор до перезапуска.
    }
  }

  /// Сбрасывает счётчик и задержку в памяти и в хранилище.
  Future<void> reset() async {
    _failedAttempts = 0;
    _retryAt = null;
    try {
      await _service.saveFailedAttempts(0);
      await _service.saveRetryAt(null);
    } on Object {
      // Сброс счётчика не должен мешать входу.
    }
  }

  /// Очищает состояние только в памяти (после полного сброса хранилищ).
  void clearInMemory() {
    _failedAttempts = 0;
    _retryAt = null;
  }
}
