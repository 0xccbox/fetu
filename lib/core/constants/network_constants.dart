/// Константы общего HTTP-пула (правило 12 AGENTS.md: без магических чисел).
abstract final class NetworkConstants {
  /// Таймаут установки соединения по умолчанию.
  static const Duration connectTimeout = Duration(seconds: 10);

  /// Таймаут получения ответа по умолчанию.
  static const Duration receiveTimeout = Duration(seconds: 10);

  /// Таймаут отправки запроса по умолчанию.
  static const Duration sendTimeout = Duration(seconds: 10);

  /// Сколько простаивающее keep-alive соединение живёт в пуле.
  static const Duration idleTimeout = Duration(seconds: 20);

  /// Максимум одновременных соединений к одному хосту.
  ///
  /// Ограничивает расход сокетов при параллельных замерах пинга и обновлении
  /// подписки; лишние запросы ждут в очереди вместо новых соединений.
  static const int maxConnectionsPerHost = 6;

  /// Максимум редиректов.
  static const int maxRedirects = 3;

  /// Максимальный размер сохраняемой активной сессии туннеля в байтах UTF-8.
  /// Защита защищённого хранилища от разрастания списка кандидатов.
  static const int maxSessionMemoryBytes = 256 * 1024;

  /// Заголовок `User-Agent`. Не менять: панели подписок могут выбирать по нему формат.
  static const String userAgent = 'Fetu/1.0.0 (dart:io)';
}
