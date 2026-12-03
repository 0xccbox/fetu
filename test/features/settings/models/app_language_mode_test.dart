import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppLanguageMode', () {
    test('system не задаёт код языка, ru/en задают', () {
      expect(AppLanguageMode.system.languageCode, isNull);
      expect(AppLanguageMode.ru.languageCode, 'ru');
      expect(AppLanguageMode.en.languageCode, 'en');
    });

    test('storageName и fromStorage: round-trip', () {
      for (final mode in AppLanguageMode.values) {
        expect(AppLanguageMode.fromStorage(mode.storageName), mode);
      }
    });

    test('битое или пустое значение откатывается к system', () {
      expect(AppLanguageMode.fromStorage(null), AppLanguageMode.system);
      expect(AppLanguageMode.fromStorage(''), AppLanguageMode.system);
      expect(AppLanguageMode.fromStorage('de'), AppLanguageMode.system);
      expect(AppLanguageMode.fromStorage(' RU '), AppLanguageMode.ru);
    });
  });
}
