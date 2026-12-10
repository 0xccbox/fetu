/// Глобальные константы приложения Fetu.
abstract final class AppConstants {
  /// Отображаемое имя приложения по умолчанию.
  static const String appName = 'Fetu';

  /// Версия приложения по умолчанию (до синхронизации с метаданными сборки ОС).
  static const String appVersion = '1.1.1';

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

  /// Таймаут проверки обновлений приложения.
  static const Duration updateCheckTimeout = Duration(seconds: 8);

  /// Текущая поддерживаемая версия схемы JSON-подписки.
  static const int subscriptionSchemaVersion = 2;

  /// Максимальное число инлайн-правил маршрутизации до выноса в `.srs`.
  static const int maxInlineRoutingRules = 500;
}
