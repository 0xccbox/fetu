/// Константы фичи серверов, скоринга и автоподбора (AGENTS.md, правило 12).
abstract final class ServerConstants {
  /// Время жизни кэша пинга узлов (правило 22: 5 минут).
  static const Duration pingCacheTtl = Duration(minutes: 5);

  /// Таймаут TCP-зонда до входного порта узла.
  static const Duration tcpPingTimeout = Duration(seconds: 3);

  /// Время жизни кэша TCP-рукопожатия до конкретного `host:port`.
  ///
  /// Позволяет переиспользовать замер между пингом узла и выбором канала
  /// («Авто»/умный выбор): один и тот же порт не пробуется дважды подряд.
  static const Duration endpointRttCacheTtl = Duration(seconds: 5);

  /// Таймаут быстрой параллельной проверки TCP-протоколов при «Авто».
  static const Duration protocolProbeTimeout = Duration(milliseconds: 900);

  /// Минимальный выигрыш RTT (мс), при котором более быстрый TCP-канал
  /// обходит порядок по умолчанию при равном приоритете истории.
  static const int protocolLatencyAdvantageMs = 25;

  /// Штрафное окно для узла после провала проверки трафика при подключении.
  static const Duration nodeFailureCooldown = Duration(minutes: 3);

  /// Штраф к рейтингу на время [nodeFailureCooldown] (до деления на 4).
  static const double nodeFailurePenalty = 35.0;

  /// Таймаут Real-Delay HTTP 204 зонда.
  static const Duration realDelayTimeout = Duration(seconds: 4);

  /// Таймаут API-запроса умного выбора провайдера.
  static const Duration smartSelectApiTimeout = Duration(seconds: 4);

  /// Время жизни кэша рекомендации умного выбора, если провайдер не
  /// прислал `ttl_sec` (правило 12: не переиспользуем таймаут запроса).
  static const Duration smartSelectDefaultCacheTtl = Duration(seconds: 90);

  /// Короткий кэш «провайдер промолчал» — защита от серии тапов.
  static const Duration smartSelectEmptyCacheTtl = Duration(seconds: 20);

  /// Максимум параллельных замеров узлов (до 4 потоков по спецификации).
  static const int maxConcurrentProbes = 4;

  /// Порог потери пакетов (%), после которого связка считается заблокированной.
  static const double maxPacketLossPercent = 15.0;

  /// Бонус к рейтингу за успешную работу в текущем сетевом профиле.
  static const double networkMemoryBonus = 25.0;

  /// Загрузка, принимаемая для узла без `load_percent` от провайдера.
  ///
  /// Нейтральная середина шкалы: отсутствие данных не должно выглядеть как
  /// идеально свободный сервер, но и не должно автоматически исключать узел.
  static const double unknownServerLoadPercent = 50.0;

  /// Задержка-ориентир для узла, который нельзя проверить TCP-рукопожатием
  /// (чисто-UDP протоколы), когда рядом нет измеренных узлов для медианы.
  static const int neutralLatencyMs = 150;

  /// Максимальный бонус к рейтингу за подтверждённую успешную работу узла
  /// в текущей сети (в единицах штрафа до деления на 4).
  static const double nodeReliabilityMaxBonus = 20.0;

  /// Сколько времени успешное подключение считается свежим доказательством.
  static const Duration nodeReliabilityFreshness = Duration(days: 7);

  /// Минимальный размер тестового payload для проверки на 16KB-блокировку.
  static const int minPayloadProbeBytes = 24 * 1024;

  /// Ключ хранения памяти сетевых профилей (Wi-Fi BSSID / Cellular MCC-MNC).
  static const String networkMemoryStorageKey =
      'fetu.servers.network_memory.v1';

  /// Ключ хранения ID последнего запущенного сервера.
  static const String lastServerStorageKey = 'fetu.servers.last_node.v1';

  /// Порог хорошего пинга (зелёный индикатор).
  static const int goodLatencyThresholdMs = 100;

  /// Порог среднего пинга (жёлтый индикатор).
  static const int mediumLatencyThresholdMs = 250;
}
