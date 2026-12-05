/// Константы шторки, быстрых действий и качества канала (правило 12: без magic numbers).
abstract final class NotificationConstants {
  /// Имя Android-канала «оболочки»: быстрые действия, уведомления, плитка.
  static const String shellChannelName = 'com.fetu.app/shell';

  /// Как часто проверять качество канала, пока туннель поднят.
  static const Duration qualityPollInterval = Duration(seconds: 5);

  /// Задержка выше этого порога — канал нестабилен (янтарный), мс.
  static const int degradedLatencyMs = 600;

  /// Задержка выше этого порога — связь практически потеряна (красный), мс.
  static const int badLatencyMs = 1500;

  /// Минимальное изменение задержки, при котором шторку стоит обновить, мс.
  static const int pingChangeThresholdMs = 15;

  /// Сколько ждать загрузки серверов при подключении из плитки/виджета.
  static const Duration quickActionReadyTimeout = Duration(seconds: 12);

  /// Сколько ждать установления туннеля из быстрого действия перед решением о сворачивании.
  static const Duration quickActionConnectTimeout = Duration(seconds: 25);

  /// Ключ флага «предложение исключить из энергосбережения уже показано».
  static const String batteryPromptShownKey =
      'fetu.background.battery_prompt_shown.v1';

  /// Значения качества для нативного уведомления.
  static const String qualityGood = 'good';
  static const String qualityDegraded = 'degraded';
  static const String qualityBad = 'bad';

  /// Имена быстрых действий от нативного слоя.
  static const String quickActionConnect = 'connect';
  static const String quickActionAuto = 'auto';
  static const String quickActionProtocolPrefix = 'protocol:';
}
