/// Глобальные константы приложения Fetu.
abstract final class AppConstants {
  /// Отображаемое имя приложения по умолчанию.
  static const String appName = 'Fetu';

  /// Версия приложения по умолчанию (до синхронизации с метаданными сборки ОС).
  static const String appVersion = '1.8.11';

  /// URL API последнего официального релиза на GitHub.
  static const String latestReleaseApiUrl =
      'https://api.github.com/repos/0xccbox/fetu/releases/latest';

  /// Страница загрузок официальных релизов для браузера.
  static const String latestReleaseWebUrl =
      'https://github.com/0xccbox/fetu/releases/latest';

  /// Условия использования (документ в репозитории проекта).
  static const String termsUrl =
      'https://github.com/0xccbox/fetu/blob/main/TERMS.md';

  /// Политика конфиденциальности (документ в репозитории проекта).
  static const String privacyPolicyUrl =
      'https://github.com/0xccbox/fetu/blob/main/PRIVACY.md';

  /// Канал обновлений выбирает сборочный конвейер.
  static const bool playBuild = bool.fromEnvironment('FETU_PLAY_BUILD');

  /// Страница приложения для обновлений через Google Play.
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.fetu.app';

  /// Максимальный размер ответа с метаданными релиза.
  static const int updateResponseMaxBytes = 256 * 1024;

  /// Таймаут проверки обновлений приложения.
  static const Duration updateCheckTimeout = Duration(seconds: 8);

  /// Как часто выполнять тихую фоновую проверку обновлений.
  static const Duration updateAutoCheckInterval = Duration(hours: 24);

  /// Повтор фоновой проверки в памяти после сетевой ошибки.
  static const Duration updateAutoCheckRetryDelay = Duration(hours: 1);

  /// Пауза после первого кадра перед фоновой проверкой обновлений, чтобы
  /// не конкурировать с запуском интерфейса и автоподключением VPN.
  static const Duration updateAutoCheckDelay = Duration(seconds: 3);

  /// Текущая поддерживаемая версия схемы JSON-подписки.
  static const int subscriptionSchemaVersion = 2;

  /// Максимальное число инлайн-правил маршрутизации до выноса в `.srs`.
  static const int maxInlineRoutingRules = 500;
}
