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

  /// Ключ списка дополнительных провайдеров (JSON-массив ключей записей).
  static const String extraIndexKey = 'subscription.extra.index.v1';

  /// Префикс ключа записи дополнительного провайдера.
  static const String extraKeyPrefix = 'subscription.extra.v1.';

  /// Максимум дополнительных провайдеров (защита памяти и сети).
  static const int maxExtraProviders = 8;

  /// Минимальная поддерживаемая версия формата подписки.
  static const int minFormatVersion = 2;

  /// Максимум узлов в одной подписке (защита памяти, правило 32).
  static const int maxNodesPerSubscription = 200;

  /// Максимум протоколов на узел.
  static const int maxProtocolsPerNode = 8;

  /// Максимальная глубина вложенности JSON-подписки (защита от переполнения стека).
  static const int maxJsonNestingDepth = 64;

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

  /// Жёсткий потолок размера одного `.srs`-набора на iOS (КБ) из-за лимита
  /// памяти NetworkExtension (15–50 МБ на весь процесс PacketTunnel).
  static const int srsIosMaxSizeKb = 2048;

  /// Максимальное число зеркал скачивания на один `.srs`-набор.
  static const int srsMaxMirrors = 6;

  /// Таймаут скачивания `.srs`-набора.
  static const Duration srsDownloadTimeout = Duration(seconds: 15);

  /// Сколько ждать перед показом следующего диалога по внешней ссылке.
  static const Duration importLinkCooldown = Duration(seconds: 2);

  /// Максимальный размер ответа сервера подписки в байтах (защита от OOM).
  static const int subscriptionMaxBodyBytes = 8 * 1024 * 1024;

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

  /// Общий дедлайн всей загрузки подписки: все повторы и зеркала вместе (B38).
  static const Duration httpFetchDeadline = Duration(seconds: 60);

  /// Минимальный интервал фонового автообновления подписки (защита от спама).
  static const int minAutoUpdateIntervalSeconds = 300;

  /// Интервал автообновления по умолчанию, если сервис не указал свой (1 час).
  static const int defaultAutoUpdateIntervalSeconds = 3600;

  /// Максимально допустимый интервал из заголовка `Profile-Update-Interval` (в часах).
  static const int maxHeaderUpdateIntervalHours = 8760;

  /// Ступени задержки повторного фонового обновления после сбоя (секунды):
  /// 2 мин → 5 мин → 15 мин → 30 мин.
  static const List<int> autoUpdateRetryBackoffSeconds = [120, 300, 900, 1800];

  /// Сколько держать сообщение о завершённом ручном обновлении.
  static const Duration refreshStatusLinger = Duration(seconds: 4);

  // --------------------------------------------------------------------------
  // ИДЕНТИФИКАТОР УСТРОЙСТВА (HWID, Remnawave/Happ-совместимые панели)
  // --------------------------------------------------------------------------

  /// Ключ KeyValueStorage для случайного ID установки приложения.
  static const String deviceIdStorageKey = 'fetu.device.install_id.v1';

  /// Длина случайного ID установки в байтах (кодируется в hex).
  static const int deviceIdBytes = 16;

  /// Заголовок с идентификатором устройства.
  static const String hwidHeader = 'x-hwid';

  /// Заголовок с названием операционной системы.
  static const String deviceOsHeader = 'x-device-os';

  /// Заголовок с версией операционной системы.
  static const String osVersionHeader = 'x-ver-os';

  /// Заголовок с моделью устройства.
  static const String deviceModelHeader = 'x-device-model';

  /// Максимальная длина значения заголовка с версией ОС.
  static const int osVersionMaxLength = 64;

  /// Модель устройства, которую видит провайдер в списке своих устройств.
  static const String deviceModelLabel = 'Fetu';

  // --------------------------------------------------------------------------
  // ПЕРЕДАЧА ПОДПИСКИ НА ТВ ПО QR-КОДУ (локальная сеть)
  // --------------------------------------------------------------------------

  /// Задержка перед однократным автоповтором чтения подписки (медленный Keystore на ТВ).
  static const Duration storageReadRetryDelay = Duration(milliseconds: 600);

  /// Максимум кодов стран в превью провайдера при обмене между устройствами.
  static const int tvShareMaxCountriesPreview = 12;

  /// Максимум байт одного кадра при передаче подписки на ТВ (хватает на пакет).
  static const int tvShareMaxFrameBytes = 32768;

  /// Максимум провайдеров в одном пакете передачи (основной + дополнительные).
  static const int tvShareMaxBatchSize = maxExtraProviders + 1;

  /// Максимум IPv4-адресов в одном QR-коде передачи.
  static const int tvShareMaxHosts = 6;

  /// Максимум одновременных подключений к локальному приёмнику.
  static const int tvShareMaxClients = 4;

  /// Таймаут подключения телефона к локальному приёмнику телевизора.
  static const Duration tvShareConnectTimeout = Duration(seconds: 6);

  /// Быстрый таймаут параллельного подбора рабочего LAN-адреса.
  static const Duration tvShareRaceConnectTimeout =
      Duration(milliseconds: 2200);

  /// Таймаут чтения кадра приёмником телевизора.
  static const Duration tvShareReadTimeout = Duration(seconds: 6);

  /// Таймаут чтения сообщения в уже открытой живой сессии.
  static const Duration tvShareSessionIdleTimeout = Duration(minutes: 5);

  /// Таймаут ожидания подтверждения от телевизора.
  static const Duration tvShareAckTimeout = Duration(seconds: 4);

  /// Максимум одновременных незавершённых подключений с одного локального IP.
  static const int tvShareMaxPendingPerIp = 2;

  /// Пауза для IP после серии неудачных SAS-рукопожатий (без блокировки остальных).
  static const Duration tvShareSasCooldown = Duration(seconds: 15);

  /// Таймаут ожидания подтверждения 4-значного кода при автопоиске рядом.
  static const Duration tvShareSasTimeout = Duration(seconds: 60);

  /// Максимум неудачных попыток подтверждения кода на один IP до короткой паузы.
  static const int tvShareMaxSasAttempts = 3;

  /// UDP-порт локального автопоиска устройств Fetu рядом в домашней сети.
  static const int lanDiscoveryPort = 45454;

  /// Как часто устройство сообщает о себе в локальной сети, пока окно открыто.
  static const Duration lanDiscoveryInterval = Duration(milliseconds: 1200);

  /// Через сколько секунд молчания убрать устройство из списка «Рядом».
  static const Duration lanDiscoveryStaleAfter = Duration(seconds: 5);

  /// Предел размера UDP-маяка автопоиска (защита от мусора в сети).
  static const int lanDiscoveryMaxBeaconBytes = 512;

  /// Предел размера зашифрованного файла-пакета `.fetu`.
  static const int bundleMaxBytes = 256 * 1024;

  /// Верхний предел предпросмотра файла `.fetu`, чтобы файлы 256–512 КБ
  /// распознавались как слишком большой пакет, а не сканировались как текст.
  static const int bundleInspectMaxBytes = 512 * 1024;

  /// Число итераций PBKDF2-SHA256 для защиты файла `.fetu` от перебора.
  /// Баланс: ~0.4–0.9 с в отдельном isolate на слабых Android TV (без зависания UI).
  static const int bundlePbkdf2Iterations = 150000;

  /// Минимальная длина кода/пароля защиты файла `.fetu`.
  static const int bundleMinPassphraseLength = 8;

  /// Длина автоматически сгенерированного кода защиты `.fetu` (60 бит энтропии).
  static const int bundleGeneratedCodeLength = 12;
}
