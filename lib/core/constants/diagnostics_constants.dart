/// Константы диагностики (AGENTS.md, правило 12: без magic numbers).
abstract final class DiagnosticsConstants {
  /// URL HTTP-204 зонда Real-Delay (стандартный connectivity-check).
  ///
  /// Запрос идёт через системный сетевой стек: при активном туннеле
  /// весь трафик (включая этот) проходит через VPN — измеряется
  /// сквозная задержка до выхода.
  static const String realDelayProbeUrl =
      'https://www.gstatic.com/generate_204';

  /// URL HTTP-204 зондов верификации трафика после connect.
  ///
  /// Несколько независимых endpoints: один хост может быть недоступен с
  /// конкретного выходного узла (или отфильтрован), и ложный «канала нет»
  /// не должен гасить рабочий туннель. Успешен любой из ответов.
  static const List<String> connectivityProbeUrls = [
    'https://www.gstatic.com/generate_204',
    'http://cp.cloudflare.com/generate_204',
  ];

  /// Таймаут зонда Real-Delay.
  static const Duration realDelayTimeout = Duration(seconds: 3);

  /// Пауза перед первым замером задержки после установления туннеля.
  static const Duration latencyFirstProbeDelay = Duration(seconds: 2);

  /// Период фонового замера задержки при активном туннеле.
  static const Duration latencySampleInterval = Duration(seconds: 15);

  /// Таймаут одного зонда верификации трафика после connect.
  static const Duration connectivityVerificationTimeout = Duration(seconds: 4);

  /// Число попыток верификации трафика (канал поднимается не мгновенно).
  static const int connectivityVerificationAttempts = 2;

  /// Пауза между попытками верификации трафика.
  static const Duration connectivityVerificationRetryDelay =
      Duration(milliseconds: 750);

  /// Максимальное число строк в отчёте для UI-отображения.
  static const int reportMaxLines = 64;

  /// Код ошибки ядра при провале стартового зонда трафика.
  static const String trafficVerificationFailedError =
      'traffic_verification_failed';
}
