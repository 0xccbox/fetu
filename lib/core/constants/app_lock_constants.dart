/// Константы блокировки приложения PIN-кодом.
library;

/// Параметры PIN-кода, хеширования и задержки после ошибок.
abstract final class AppLockConstants {
  /// Минимальная длина PIN.
  static const int minPinLength = 4;

  /// Канал системной проверки биометрии и блокировки устройства.
  static const String biometricChannelName = 'com.fetu.app/biometric';

  /// Максимальная длина PIN.
  static const int maxPinLength = 8;

  /// Ключ записи о PIN в защищённом хранилище (не в Hive).
  static const String pinStorageKey = 'fetu.secure.app_lock_pin';

  /// Ключ обычных настроек блокировки (без секретов).
  static const String settingsStorageKey = 'fetu.settings.app_lock';

  /// Ключ счётчика неудачных попыток PIN (переживает перезапуск).
  static const String failedAttemptsStorageKey =
      'fetu.settings.app_lock_failed_attempts';

  /// Ключ момента окончания задержки после ошибок PIN.
  static const String retryAtStorageKey = 'fetu.settings.app_lock_retry_at';

  /// Размер случайной соли.
  static const int saltBytes = 16;

  /// Размер хеша PIN.
  static const int hashBytes = 32;

  /// Параметры Argon2id: 19 МиБ памяти, 2 прохода, один поток.
  static const int argonMemoryKib = 19 * 1024;

  /// Число проходов Argon2id.
  static const int argonIterations = 2;

  /// Параллелизм Argon2id.
  static const int argonParallelism = 1;

  /// После скольких неудачных попыток включается задержка.
  static const int failureFreeAttempts = 2;

  /// Первая задержка после неудачных попыток.
  static const Duration failureDelayBase = Duration(seconds: 2);

  /// Максимальная задержка после неудачных попыток.
  static const Duration failureDelayMax = Duration(seconds: 30);

  /// Задержка перед следующей попыткой для [failedAttempts] подряд.
  ///
  /// Первые [failureFreeAttempts] ошибок проходят без паузы, дальше пауза
  /// удваивается до [failureDelayMax]. Нужна против перебора PIN руками.
  static Duration failureDelay(int failedAttempts) {
    if (failedAttempts <= failureFreeAttempts) return Duration.zero;
    var seconds = failureDelayBase.inSeconds;
    for (var i = failureFreeAttempts + 1; i < failedAttempts; i++) {
      seconds *= 2;
      if (seconds >= failureDelayMax.inSeconds) {
        return failureDelayMax;
      }
    }
    return Duration(seconds: seconds);
  }
}
