/// Константы клиента системной службы Fetu (Windows / Linux / macOS).
abstract final class ServiceConstants {
  /// Имя файла с портом и токеном службы.
  static const String connectionFileName = 'service.json';

  /// Переменная окружения: каталог данных службы (тесты, отладка).
  static const String dirOverrideEnv = 'FETU_SERVICE_DIR';

  /// Каталог данных службы на Windows (в `%ProgramData%`).
  static const String windowsDirName = 'FetuVpnService';

  /// Каталог данных службы на Linux.
  static const String linuxDir = '/var/lib/fetu';

  /// Каталог данных службы на macOS.
  static const String macosDir = '/Library/Application Support/Fetu';

  /// Версия протокола, с которой работает клиент.
  static const String protocolVersion = '1';

  /// Таймаут одного обычного запроса к службе.
  static const Duration requestTimeout = Duration(seconds: 5);

  /// Таймаут запуска и замены ядра: служба ждёт готовности до 20 с.
  static const Duration coreOperationTimeout = Duration(seconds: 35);

  /// Период опроса состояния и метрик службы (правило 23: не чаще раза в секунду).
  static const Duration pollInterval = Duration(seconds: 1);

  /// Путь проверки доступности службы.
  static const String pingPath = '/v1/ping';

  /// Путь запроса состояния.
  static const String statePath = '/v1/state';

  /// Путь запроса обезличенных логов ядра.
  static const String logsPath = '/v1/logs';

  /// Путь запуска ядра.
  static const String connectPath = '/v1/connect';

  /// Путь замены ядра.
  static const String reloadPath = '/v1/reload';

  /// Путь остановки ядра.
  static const String disconnectPath = '/v1/disconnect';

  /// Путь управления Kill Switch в системной службе.
  static const String killSwitchPath = '/v1/killswitch';

  /// Путь зонда TCP в обход TUN на физическом адаптере.
  static const String probePath = '/v1/probe';

  /// Путь уведомления о пробуждении ОС (сброс зависших соединений / проверка ядра).
  static const String wakePath = '/v1/wake';

  /// Путь принудительного сброса активных соединений в ядре без разрыва туннеля.
  static const String resetConnectionsPath = '/v1/connections/reset';

  /// Путь SSE-потока мгновенных событий состояния и метрик службы.
  static const String eventsPath = '/v1/events';

  /// Таймаут подключения к SSE-потоку событий службы.
  static const Duration eventConnectTimeout = Duration(seconds: 5);

  /// Пауза перед переподключением к SSE-потоку при обрыве связи.
  static const Duration eventReconnectDelay = Duration(seconds: 2);
}
