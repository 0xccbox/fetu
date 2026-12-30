/// Константы диагностики (AGENTS.md, правило 12: без magic numbers).
abstract final class DiagnosticsConstants {
  /// URL HTTP-204 зонда Real-Delay (стандартный connectivity-check).
  ///
  /// Запрос идёт через системный сетевой стек: при активном туннеле
  /// весь трафик (включая этот) проходит через VPN — измеряется
  /// сквозная задержка до выхода.
  static const String realDelayProbeUrl =
      'https://www.gstatic.com/generate_204';

  /// Пул независимых HTTPS-URL проверки прохождения трафика внутри VPN.
  ///
  /// Используются разные CDN и резолверы (Google, Cloudflare, DNS DoH/trace),
  /// не пересекающиеся с доменами обхода Captive Portal (`captivePortalCheckUrls`),
  /// чтобы временный обход портала не искажал проверку здоровья туннеля.
  static const List<String> connectivityProbeUrls = [
    'https://www.gstatic.com/generate_204',
    'https://1.1.1.1/cdn-cgi/trace',
    'https://dns.google/',
    'https://cloudflare-dns.com/cdn-cgi/trace',
  ];

  /// Лёгкие HTTP-адреса (без TLS-редиректов) для детекции Captive Portal.
  ///
  /// В отличие от HTTPS, незашифрованный HTTP 204-зонд надёжно ловит
  /// 302-редирект или HTML-страницу входа отелей, кафе и транспорта.
  static const List<String> captivePortalCheckUrls = [
    'http://connectivitycheck.gstatic.com/generate_204',
    'http://captive.apple.com/hotspot-detect.html',
    'http://detectportal.firefox.com/success.txt',
  ];

  /// Таймаут зонда Real-Delay.
  static const Duration realDelayTimeout = Duration(seconds: 3);

  /// Минимум байт, который должна скачать тяжёлая проба.
  ///
  /// В РФ соединение проходит рукопожатие, отдаёт первые 14–24 КБ и замирает
  /// без обрыва: пустой 204-зонд через такой канал проходит, поэтому лёгкая
  /// проба не отличает живой канал от замершего. Порог взят с запасом.
  static const int heavyProbeMinBytes = 32 * 1024;

  /// Таймаут тяжёлой пробы: на живом канале 32 КБ приходят за доли секунды,
  /// запас нужен только для очень медленного соединения.
  static const Duration heavyProbeTimeout = Duration(seconds: 6);

  /// Как часто монитор здоровья делает тяжёлую пробу вместо лёгкой
  /// (раз в 60 проверок ≈ раз в 5 минут при интервале 5 с).
  ///
  /// Чаще нельзя: 32 КБ на каждую проверку — это ~550 МБ в сутки.
  static const int heavyProbeEveryNChecks = 60;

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

  /// Таймаут одного быстрого зонда при переборе резервных каналов failover.
  ///
  /// В переборе не ждём 2×4 с на каждом мёртвом протоколе: один живой канал
  /// отвечает за доли секунды, а общий перебор должен уложиться в десятки секунд.
  static const Duration failoverSwitchProbeTimeout = Duration(seconds: 3);

  /// Одна попытка на кандидата failover (канал уже показал сбой).
  static const int failoverSwitchProbeAttempts = 1;

  /// Пауза между попытками внутри одного быстрого failover-зонда.
  static const Duration failoverSwitchProbeRetryDelay =
      Duration(milliseconds: 300);

  /// Таймаут зонда при ручном live-переключении сервера/протокола.
  ///
  /// Короче холодного старта (4 с), но с двумя короткими попытками, чтобы
  /// недолгое прогревание QUIC/TLS/DNS не вызывало ложный откат.
  static const Duration liveSwitchVerifyTimeout = Duration(milliseconds: 2500);

  /// Число попыток проверки трафика при ручном live-переключении.
  static const int liveSwitchVerifyAttempts = 2;

  /// Пауза между попытками проверки при ручном live-переключении.
  static const Duration liveSwitchVerifyRetryDelay =
      Duration(milliseconds: 300);

  /// Максимальное число строк в отчёте для UI-отображения.
  static const int reportMaxLines = 64;

  /// Сколько последних записей журнала видно сразу, без «Показать все».
  static const int logPreviewCount = 4;

  /// Максимальная высота прокручиваемого текста отчёта в настройках.
  static const double reportPreviewMaxHeight = 240;

  /// Код ошибки ядра при провале стартового зонда трафика.
  static const String trafficVerificationFailedError =
      'traffic_verification_failed';

  /// Код ошибки при исчерпании всех каналов узла посреди сессии
  /// («тихая смерть сервера»): UI обязан показать честный сбой.
  static const String channelsExhaustedError = 'channels_exhausted';

  /// Код ошибки, когда сторож остановил подключение, зависшее в `connecting`
  /// дольше предела: фоновый failover должен прекратить перебор каналов.
  static const String connectTimeoutError = 'connect_timeout';

  /// Нативный слой не подтвердил удержание всего трафика при сбое.
  static const String killSwitchUnavailableError = 'kill_switch_unavailable';

  /// Упакованное ядро Windows не прошло проверку перед запуском.
  static const String windowsCoreIntegrityError = 'VPN_CORE_INTEGRITY_FAILED';
}
