/// Константы интеграции с настольными ОС (Windows / Linux / macOS).
abstract final class DesktopConstants {
  /// Канал системного трея, окна и автозапуска приложения.
  static const String shellChannelName = 'com.fetu.app/desktop_shell';

  /// Таймаут аккуратного отключения туннеля перед выходом из приложения
  /// (с запасом меньше нативного страховочного таймера 1500 мс).
  static const Duration quitDisconnectTimeout = Duration(milliseconds: 1150);
}
