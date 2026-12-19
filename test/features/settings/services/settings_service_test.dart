import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  group('SettingsService', () {
    test('без сохранённого языка loadLanguage → system', () async {
      final service = SettingsService(storage: TestStorage());

      expect(await service.loadLanguage(), AppLanguageMode.system);
    });

    test('saveLanguage → loadLanguage: round-trip RU/EN/UR/TR/FA/AR/KK',
        () async {
      final storage = TestStorage();
      final service = SettingsService(storage: storage);

      await service.saveLanguage(AppLanguageMode.en);
      expect(await service.loadLanguage(), AppLanguageMode.en);

      await service.saveLanguage(AppLanguageMode.ru);
      expect(await service.loadLanguage(), AppLanguageMode.ru);

      await service.saveLanguage(AppLanguageMode.ur);
      expect(await service.loadLanguage(), AppLanguageMode.ur);

      await service.saveLanguage(AppLanguageMode.tr);
      expect(await service.loadLanguage(), AppLanguageMode.tr);

      await service.saveLanguage(AppLanguageMode.fa);
      expect(await service.loadLanguage(), AppLanguageMode.fa);

      await service.saveLanguage(AppLanguageMode.ar);
      expect(await service.loadLanguage(), AppLanguageMode.ar);

      await service.saveLanguage(AppLanguageMode.kk);
      expect(await service.loadLanguage(), AppLanguageMode.kk);

      await service.saveLanguage(AppLanguageMode.system);
      expect(await service.loadLanguage(), AppLanguageMode.system);
    });

    test('битое значение языка трактуется как system', () async {
      final storage = TestStorage();
      await storage.write(key: 'fetu.settings.ui_language', value: 'de');
      final service = SettingsService(storage: storage);

      expect(await service.loadLanguage(), AppLanguageMode.system);
    });

    test('режим сотовой сети по умолчанию — только скрытный TCP', () async {
      final storage = TestStorage();
      final service = SettingsService(storage: storage);

      expect(await service.loadCellularStealthOnly(), isTrue);

      await service.saveCellularStealthOnly(false);
      expect(await service.loadCellularStealthOnly(), isFalse);
    });
  });
}
