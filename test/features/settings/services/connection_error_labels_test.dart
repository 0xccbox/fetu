import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/settings/services/ux_terminology_translator.dart';
import 'package:fetu/l10n/app_localizations_en.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ru = AppLocalizationsRu();
  final en = AppLocalizationsEn();

  test('у каждой ошибки подключения есть понятный текст RU и EN', () {
    for (final error in ConnectionError.values) {
      final ruLabel = UxTerminologyTranslator.connectionErrorLabel(ru, error);
      final enLabel = UxTerminologyTranslator.connectionErrorLabel(en, error);

      for (final label in [ruLabel, enLabel]) {
        expect(label.trim(), isNotEmpty);
        expect(label, isNot(error.name));
        expect(label, isNot(contains('Exception')));
        expect(label, isNot(contains('Error')));
        expect(label, isNot(contains('VPN_CORE')));
        expect(label, isNot(contains('kill_switch')));
        expect(label, isNot(contains('channels_exhausted')));
      }
      expect(ruLabel, isNot(enLabel));
    }
  });

  test('неизвестный код не превращается в сырой текст', () {
    expect(ConnectionError.fromNativeCode('SOMETHING_UNKNOWN'), isNull);
    expect(ConnectionError.fromNativeCode(null), isNull);
  });
}
