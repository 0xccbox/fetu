/// Этапы, статусы и итог кнопки «Починить».
///
/// Модели лежат в `models/`, чтобы интерфейс другой фичи мог показать
/// прогресс без прямой зависимости от сервиса починки.
library;

import '../../connection/models/connection_error.dart';

/// Этап починки в порядке выполнения.
enum ConnectionFixStep {
  /// Проверка, не ограничил ли оператор доступ (режим белых списков).
  checkRestriction,

  /// Следующая «дверь» узла (появится в волне C).
  nextDoor,

  /// Следующий канал/протокол узла по стратегии failover.
  nextProtocol,

  /// Альтернативный DNS из каталога (только DoH/DoT/DoQ внутри туннеля).
  alternativeDns,
}

/// Состояние этапа для прогресса в шторке.
enum ConnectionFixStepStatus {
  /// Ещё не начинали.
  pending,

  /// Выполняется прямо сейчас.
  running,

  /// Этап отработал (для проверки — измерение удалось).
  succeeded,

  /// Этап не помог или не смог выполниться.
  failed,

  /// Этап пропущен.
  skipped,
}

/// Чем закончилась починка.
enum ConnectionFixOutcome {
  /// Подключение починено сменой входной «двери».
  fixedDoor,

  /// Подключение починено сменой протокола/канала.
  fixedProtocol,

  /// Подключение починено сменой DNS.
  fixedDns,

  /// Оператор пропускает только часть сайтов — починить из приложения нечего.
  notFixableRestricted,

  /// Физического интернета сейчас нет.
  notFixableNoInternet,

  /// Ни один шаг не помог.
  failed,

  /// Человек отменил починку.
  cancelled,

  /// Не успели уложиться в общий предел времени.
  timedOut,
}

/// Снимок этапа и его состояния для интерфейса.
class ConnectionFixStepState {
  /// Создаёт снимок этапа.
  const ConnectionFixStepState({required this.step, required this.status});

  /// Этап.
  final ConnectionFixStep step;

  /// Его состояние.
  final ConnectionFixStepStatus status;
}

/// Итог починки с причиной.
class ConnectionFixResult {
  /// Создаёт итог.
  const ConnectionFixResult(this.outcome);

  /// Почему починка закончилась именно так.
  final ConnectionFixOutcome outcome;
}

/// Может ли «Починить» помочь при этой ошибке подключения.
///
/// Для ошибок ядра, прав, DNS-настроек или активного Kill Switch починка не
/// помогает: там нужны другие действия, и кнопку показывать не нужно.
bool isFixableConnectionError(ConnectionError? error) => switch (error) {
      ConnectionError.connectFailed ||
      ConnectionError.channelsExhausted ||
      ConnectionError.operatorRestricted =>
        true,
      _ => false,
    };
