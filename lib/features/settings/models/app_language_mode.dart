/// Режим языка интерфейса: следовать системе или принудительно RU/EN.
library;

/// Выбор языка приложения, сохраняемый в настройках.
enum AppLanguageMode {
  /// Язык системы; неподдерживаемая локаль откатывается к русскому.
  system,

  /// Принудительно русский.
  ru,

  /// Принудительно английский.
  en;

  /// Код языка для `MaterialApp.locale`; null — следовать системе.
  String? get languageCode => switch (this) {
        AppLanguageMode.system => null,
        AppLanguageMode.ru => 'ru',
        AppLanguageMode.en => 'en',
      };

  /// Значение для хранилища.
  String get storageName => switch (this) {
        AppLanguageMode.system => 'system',
        AppLanguageMode.ru => 'ru',
        AppLanguageMode.en => 'en',
      };

  /// Восстанавливает режим из хранилища; битое значение — [system].
  static AppLanguageMode fromStorage(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'ru':
        return AppLanguageMode.ru;
      case 'en':
        return AppLanguageMode.en;
      default:
        return AppLanguageMode.system;
    }
  }
}
