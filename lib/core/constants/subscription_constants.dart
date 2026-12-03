/// Константы фичи подписок (ФАЗА 9).
///
/// Ключи хранилища, лимиты и таймауты без magic numbers
/// (AGENTS.md, правило 12).
library;

/// Лимиты и ключи для подсистемы подписок и `.srs`-кэша.
class SubscriptionConstants {
  const SubscriptionConstants._();

  /// Ключ KeyValueStorage для активной подписки (url + raw JSON).
  static const String storageKey = 'subscription.active.v1';

  /// Минимальная поддерживаемая версия формата подписки.
  static const int minFormatVersion = 2;

  /// Максимум узлов в одной подписке (защита памяти, правило 32).
  static const int maxNodesPerSubscription = 200;

  /// Максимум протоколов на узел.
  static const int maxProtocolsPerNode = 8;

  // --------------------------------------------------------------------------
  // `.srs` RULE-SETS (AGENTS.md, правило 32)
  // --------------------------------------------------------------------------

  /// Префикс ключа метаданных кэша бинарного набора правил (JSON: etag,
  /// sha256, cached_at, size_bytes; сами байты `.srs` хранятся на диске).
  static const String srsCacheKeyPrefix = 'ruleset.';

  /// Максимальный размер `.srs`-набора по умолчанию в килобайтах
  /// (защита от OOM на слабых устройствах и в iOS NetworkExtension).
  static const int srsMaxSizeKb = 4096;

  /// Абсолютный верхний предел размера `.srs`-набора в килобайтах,
  /// даже если провайдер указал больший `max_size_kb` в подписке.
  static const int srsHardMaxSizeKb = 15360;

  /// Максимальное число зеркал скачивания на один `.srs`-набор.
  static const int srsMaxMirrors = 6;

  /// Таймаут скачивания `.srs`-набора.
  static const Duration srsDownloadTimeout = Duration(seconds: 15);

  /// Таймаут подключения при загрузке подписки.
  static const Duration httpConnectTimeout = Duration(seconds: 10);

  /// Таймаут загрузки подписки по HTTP.
  static const Duration httpTimeout = Duration(seconds: 20);

  /// Число попыток HTTP-запроса на один URL подписки (первая + ретраи).
  static const int httpMaxAttempts = 3;

  /// Базовая задержка перед повтором запроса подписки.
  static const Duration httpRetryBaseDelay = Duration(milliseconds: 400);

  /// Максимальное ожидание по заголовку `Retry-After` при 503/429.
  static const Duration httpMaxRetryAfter = Duration(seconds: 5);

  /// Минимальный интервал фонового автообновления подписки (защита от спама).
  static const int minAutoUpdateIntervalSeconds = 300;

  /// Сколько держать сообщение о завершённом ручном обновлении.
  static const Duration refreshStatusLinger = Duration(seconds: 4);
}
