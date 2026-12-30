/// Константы кабинета провайдера: лимиты размеров и разрешённые значения.
///
/// Любые данные кабинета приходят от стороннего провайдера, поэтому всё
/// ограничено по количеству и длине — приложение не должно зависеть от того,
/// что провайдер отдал «разумный» ответ.
library;

/// Лимиты и допуски формата `cabinet` (schema 1).
abstract final class CabinetConstants {
  /// Версия схемы блока `cabinet`, которую понимает клиент.
  static const int supportedSchema = 1;

  /// Максимум плиток-метрик.
  static const int maxMetrics = 8;

  /// Максимум сообщений провайдера.
  static const int maxMessages = 5;

  /// Максимум ярлыков-ссылок.
  static const int maxLinks = 16;

  /// Максимум кнопок-действий.
  static const int maxActions = 6;

  /// Максимум узлов в одной группе с отдельным лимитом трафика (`node_ids`).
  static const int maxQuotaNodes = 50;

  /// Максимум устройств в ответе Cabinet API.
  static const int maxDevices = 50;

  /// Максимальная длина короткого текста (заголовок, подпись).
  static const int maxLabelLength = 60;

  /// Максимальная длина значения метрики и подзаголовка.
  static const int maxValueLength = 120;

  /// Максимальная длина текста сообщения.
  static const int maxMessageLength = 600;

  /// Максимальная длина идентификатора (`id`, `capability`).
  static const int maxIdLength = 64;

  /// Максимальная длина URL.
  static const int maxUrlLength = 2048;

  /// Максимальная длина имени устройства.
  static const int maxDeviceNameLength = 40;

  /// Таймаут вызова Cabinet API.
  static const Duration apiTimeout = Duration(seconds: 10);

  /// Максимальный размер ответа Cabinet API, байт.
  static const int maxApiResponseBytes = 256 * 1024;

  /// Тоны оформления (цвет подбирает приложение, не провайдер).
  static const Set<String> tones = {
    'neutral',
    'info',
    'success',
    'warning',
    'danger',
  };

  /// Места показа сообщений.
  static const Set<String> placements = {'home', 'profile'};

  /// Группы ярлыков в профиле.
  static const Set<String> linkGroups = {
    'cabinet',
    'support',
    'social',
    'docs',
    'other',
  };

  /// Допустимые возможности Cabinet API.
  static const Set<String> capabilities = {
    'devices.list',
    'devices.rename',
    'devices.remove',
    'devices.issue',
    'devices.settings',
    'protection.catalog',
  };

  /// Максимум доменов-исключений в одном списке настроек защиты.
  static const int maxExceptionDomains = 500;

  /// Максимум шаблонов и списков в каталоге защиты.
  static const int maxProtectionEntries = 128;

  /// Максимальная длина названия/описания шаблона или списка защиты.
  static const int maxProtectionTextLength = 600;

  /// Максимум доменов в одном запросе-исключении.
  static const int maxExceptionDomainLength = 253;
}
