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

  /// Код ошибки при исчерпании всех каналов узла посреди сессии
  /// («тихая смерть сервера»): UI обязан показать честный сбой.
  static const String channelsExhaustedError = 'channels_exhausted';
}
