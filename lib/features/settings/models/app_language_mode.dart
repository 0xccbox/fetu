/// Режим языка интерфейса: следовать системе или принудительно RU/EN/UR/TR/FA/AR/KK.
library;

/// Выбор языка приложения, сохраняемый в настройках.
enum AppLanguageMode {
  /// Язык системы; неподдерживаемая локаль откатывается к русскому.
  system,

  /// Принудительно русский.
  ru,

  /// Принудительно английский.
  en,

  /// Принудительно урду (Пакистан).
  ur,

  /// Принудительно турецкий.
  tr,

  /// Принудительно персидский (Иран).
  fa,

  /// Принудительно арабский.
  ar,

  /// Принудительно казахский.
  kk;

  /// Код языка для `MaterialApp.locale`; null — следовать системе.
  String? get languageCode => switch (this) {
        AppLanguageMode.system => null,
        AppLanguageMode.ru => 'ru',
        AppLanguageMode.en => 'en',
        AppLanguageMode.ur => 'ur',
        AppLanguageMode.tr => 'tr',
        AppLanguageMode.fa => 'fa',
        AppLanguageMode.ar => 'ar',
        AppLanguageMode.kk => 'kk',
      };

  /// Значение для хранилища.
  String get storageName => switch (this) {
        AppLanguageMode.system => 'system',
        AppLanguageMode.ru => 'ru',
        AppLanguageMode.en => 'en',
        AppLanguageMode.ur => 'ur',
        AppLanguageMode.tr => 'tr',
        AppLanguageMode.fa => 'fa',
        AppLanguageMode.ar => 'ar',
        AppLanguageMode.kk => 'kk',
      };

  /// Восстанавливает режим из хранилища; битое значение — [system].
  static AppLanguageMode fromStorage(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'ru':
        return AppLanguageMode.ru;
      case 'en':
        return AppLanguageMode.en;
      case 'ur':
        return AppLanguageMode.ur;
      case 'tr':
        return AppLanguageMode.tr;
      case 'fa':
        return AppLanguageMode.fa;
      case 'ar':
        return AppLanguageMode.ar;
      case 'kk':
        return AppLanguageMode.kk;
      default:
        return AppLanguageMode.system;
    }
  }
}
