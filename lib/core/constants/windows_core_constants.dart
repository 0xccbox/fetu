/// Константы desktop-адаптера `sing-box.exe` для Windows
/// (AGENTS.md, правило 12: без magic numbers).
abstract final class WindowsCoreConstants {
  /// Имя исполняемого файла ядра.
  static const String coreExecutableName = 'sing-box.exe';

  /// Подкаталог рядом с `fetu.exe`, где лежит ядро.
  static const String coreSubdirectory = 'core';

  /// Переменная окружения для разработки: полный путь к `sing-box.exe`.
  static const String coreOverrideEnv = 'FETU_SINGBOX_PATH';

  /// Аргументы запуска: конфиг читается из stdin (правило 33, без файла на диске).
  static const List<String> coreArguments = ['run', '-c', 'stdin'];

  /// Аргументы предварительной проверки конфига через stdin (без запуска TUN).
  static const List<String> checkArguments = ['check', '-c', 'stdin'];

  /// Максимальное ожидание завершения проверки конфигурации ядром.
  static const Duration checkTimeout = Duration(seconds: 5);

  /// Имя Wintun-адаптера.
  static const String tunInterfaceName = 'FetuVPN';

  /// MTU Wintun-адаптера.
  static const int tunMtu = 1500;

  /// IPv4-подсеть туннеля. Не совпадает с Android-значением `172.19.0.1/30`:
  /// на ПК её нередко уже занимают другие sing-box/xray-клиенты.
  static const String tunAddressV4 = '172.31.250.1/30';

  /// IPv6-подсеть туннеля (ULA, чтобы IPv6 не утекал мимо туннеля).
  static const String tunAddressV6 = 'fdfe:dcba:9877::1/126';

  /// Маршруты туннеля двумя половинами адресного пространства.
  ///
  /// Префиксы `/1` длиннее `0.0.0.0/0`, поэтому всегда выигрывают у чужих
  /// дефолтных маршрутов (Happ, Hiddify и др. с метрикой 0). Проверено на
  /// Windows 10 с запущенным Happ: с одним `/0` трафик уходил мимо туннеля.
  static const List<String> tunRouteAddresses = [
    '0.0.0.0/1',
    '128.0.0.0/1',
    '::/1',
    '8000::/1',
  ];

  /// `strict_route` на Windows выключен.
  ///
  /// Его WFP-правила блокируют DNS на чужих интерфейсах; при втором VPN-клиенте
  /// разрешение имён перестаёт работать совсем (проверено вживую). Утечек DNS
  /// нет: запросы перехватывает `hijack-dns`, IPv6 идёт в туннель маршрутами
  /// `::/1` и `8000::/1`. Компромисс: приложение с привязкой к физическому
  /// интерфейсу может обойти туннель; полный kill switch — задача службы
  /// (вариант B плана).
  static const bool tunStrictRoute = false;

  /// Уровень журнала ядра: на Windows stdout/stderr не сохраняются.
  static const String coreLogLevel = 'warn';

  /// Адрес loopback для Clash API.
  static const String clashHost = '127.0.0.1';

  /// Длина случайного секрета Clash API в байтах.
  static const int clashSecretBytes = 24;

  /// Сколько ждать готовности ядра после запуска.
  static const Duration startTimeout = Duration(seconds: 20);

  /// Период опроса готовности ядра.
  static const Duration readyPollInterval = Duration(milliseconds: 300);

  /// Сколько ждать завершения процесса после остановки.
  static const Duration stopTimeout = Duration(seconds: 5);

  /// Пауза перед повторным подключением к потоку метрик.
  static const Duration trafficRetryDelay = Duration(seconds: 1);

  /// Таймаут одного запроса готовности к Clash API.
  static const Duration readyRequestTimeout = Duration(seconds: 2);

  /// `PROCESS_SET_QUOTA | PROCESS_TERMINATE` для привязки к Job Object.
  static const int processJobAccess = 0x0100 | 0x0001;

  /// Флаг `JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`.
  static const int jobKillOnClose = 0x2000;

  /// Класс информации `JobObjectExtendedLimitInformation`.
  static const int jobExtendedLimitClass = 9;

  /// Размер `JOBOBJECT_EXTENDED_LIMIT_INFORMATION` на x64.
  static const int jobExtendedLimitSize = 144;

  /// Индекс 32-битного слова `BasicLimitInformation.LimitFlags` (смещение 16 байт).
  static const int jobLimitFlagsIndex = 4;

  /// Период опроса счётчиков трафика (правило 23: не чаще раза в секунду).
  static const Duration metricsInterval = Duration(seconds: 1);

  /// Канал событий питания Windows (WM_POWERBROADCAST).
  static const String desktopPowerChannelName = 'com.fetu.app/desktop_power';

  /// Дебаунс событий пробуждения (Windows шлёт APMRESUMEAUTOMATIC и APMRESUMESUSPEND).
  static const Duration powerResumeDebounce = Duration(milliseconds: 1500);
}
