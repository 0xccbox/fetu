import 'package:fetu/app.dart';
import 'package:fetu/core/app/locale_resolution.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:fetu/l10n/app_localizations_ar.dart';
import 'package:fetu/l10n/app_localizations_en.dart';
import 'package:fetu/l10n/app_localizations_fa.dart';
import 'package:fetu/l10n/app_localizations_kk.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:fetu/l10n/app_localizations_tr.dart';
import 'package:fetu/l10n/app_localizations_ur.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/subscription_fixtures.dart';
import '../helpers/test_setup.dart';
import '../helpers/vpn_channel_stub.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setupTestDependencies(
      fetcher: (_) async => asJson(minimalSubscription()),
    );
  });

  tearDownAll(() {
    GetIt.instance.reset();
  });

  test('resolveFetuLocale учитывает весь список предпочтений и откат к ru', () {
    const supported = [
      Locale('ar'),
      Locale('en'),
      Locale('ru'),
      Locale('tr'),
    ];
    expect(
      resolveFetuLocale(
        const [Locale('fr', 'FR'), Locale('en', 'US')],
        supported,
      ),
      const Locale('en'),
    );
    expect(
      resolveFetuLocale(
        const [Locale('de', 'DE'), Locale('TR', 'TR')],
        supported,
      ),
      const Locale('tr'),
    );
    expect(
      resolveFetuLocale(const [Locale('fr', 'FR')], supported),
      const Locale('ru'),
    );
    expect(resolveFetuLocale(null, supported), const Locale('ru'));
    expect(resolveFetuLocale(const [], supported), const Locale('ru'));
  });

  testWidgets('язык системы выбирает локаль, неизвестный — откат к русскому',
      (tester) async {
    stubDisconnectedVpnChannel(tester);
    final settings = GetIt.instance<SettingsController>();
    await settings.setLanguage(AppLanguageMode.system);

    // Ожидаемые строки берём из сгенерированных классов локалей, чтобы
    // тест не зависел от правок текстов.
    final expectedByLanguage = <String, String>{
      'ru': AppLocalizationsRu().statusDisconnected,
      'en': AppLocalizationsEn().statusDisconnected,
      'ur': AppLocalizationsUr().statusDisconnected,
      'tr': AppLocalizationsTr().statusDisconnected,
      'fa': AppLocalizationsFa().statusDisconnected,
      'ar': AppLocalizationsAr().statusDisconnected,
      'kk': AppLocalizationsKk().statusDisconnected,
    };

    await tester.pumpWidget(const FetuApp());
    await tester.pumpAndSettle();
    for (final entry in expectedByLanguage.entries) {
      tester.platformDispatcher.localesTestValue = [
        Locale(entry.key, 'XX'),
      ];
      await tester.pumpAndSettle();
      expect(
        find.text(entry.value),
        findsOneWidget,
        reason: 'Системная локаль ${entry.key} должна давать ${entry.value}',
      );
    }

    // Неподдерживаемая локаль (например, французский) откатывается к ru.
    tester.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
    await tester.pumpAndSettle();
    expect(find.text(AppLocalizationsRu().statusDisconnected), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    tester.binding.platformDispatcher.clearLocalesTestValue();
  });

  testWidgets('второй язык из списка предпочтений устройства тоже учитывается',
      (tester) async {
    stubDisconnectedVpnChannel(tester);
    final settings = GetIt.instance<SettingsController>();
    await settings.setLanguage(AppLanguageMode.system);
    await tester.pumpWidget(const FetuApp());
    await tester.pumpAndSettle();

    tester.platformDispatcher.localesTestValue = const [
      Locale('fr', 'FR'),
      Locale('en', 'US'),
    ];
    await tester.pumpAndSettle();
    expect(find.text(AppLocalizationsEn().statusDisconnected), findsOneWidget);

    tester.platformDispatcher.localesTestValue = const [
      Locale('de', 'DE'),
      Locale('tr', 'TR'),
    ];
    await tester.pumpAndSettle();
    expect(find.text(AppLocalizationsTr().statusDisconnected), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    tester.binding.platformDispatcher.clearLocalesTestValue();
  });

  testWidgets('ручной выбор языка важнее языка устройства и сохраняется',
      (tester) async {
    stubDisconnectedVpnChannel(tester);
    final settings = GetIt.instance<SettingsController>();
    await settings.setLanguage(AppLanguageMode.system);

    // Устройство на русском, вручную выбран турецкий.
    tester.platformDispatcher.localesTestValue = const [Locale('ru', 'RU')];
    await tester.pumpWidget(const FetuApp());
    await tester.pumpAndSettle();
    await settings.setLanguage(AppLanguageMode.tr);
    await tester.pumpAndSettle();
    expect(find.text(AppLocalizationsTr().statusDisconnected), findsOneWidget);
    expect(find.text(AppLocalizationsRu().statusDisconnected), findsNothing);
    expect(settings.language, AppLanguageMode.tr);

    // Возврат к «Система» снова следует устройству (ru).
    await settings.setLanguage(AppLanguageMode.system);
    await tester.pumpAndSettle();
    expect(find.text(AppLocalizationsRu().statusDisconnected), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    tester.binding.platformDispatcher.clearLocalesTestValue();
  });
}
