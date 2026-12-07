/// Константы режима «Строгая изоляция» (AGENTS.md, правило 12).
abstract final class StrictIsolationConstants {
  /// Адреса проверки реального выходного IP и кода страны строго через туннель.
  ///
  /// Используются только HTTPS-эндпоинты Cloudflare Trace без ключей и лимитов.
  static const List<String> exitTraceUrls = [
    'https://1.1.1.1/cdn-cgi/trace',
    'https://cloudflare-dns.com/cdn-cgi/trace',
  ];

  /// Таймаут запроса определения внешнего IP/страны через туннель.
  static const Duration exitProbeTimeout = Duration(seconds: 4);

  /// Периодическая перепроверка выходного IP во время активной сессии.
  static const Duration exitRecheckInterval = Duration(seconds: 45);

  /// Пауза перед повторной проверкой после смены сети или live-switch.
  static const Duration exitPostSwitchVerifyDelay = Duration(milliseconds: 250);

  /// Стандартные UDP-порты STUN/TURN для блокировки WebRTC-утечек в строгом режиме.
  static const List<int> stunTurnPorts = [3478, 5349];

  /// Диапазон UDP-портов WebRTC ICE/TURN (Google/Meet/стандартные клиенты).
  static const List<String> stunTurnPortRanges = ['19302:19305'];
}
