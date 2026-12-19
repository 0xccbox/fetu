import 'package:fetu/app.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:fetu/l10n/app_localizations_ar.dart';
import 'package:fetu/l10n/app_localizations_en.dart';
import 'package:fetu/l10n/app_localizations_fa.dart';
import 'package:fetu/l10n/app_localizations_kk.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:fetu/l10n/app_localizations_tr.dart';
import 'package:fetu/l10n/app_localizations_ur.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import '../helpers/subscription_fixtures.dart';
import '../helpers/test_setup.dart';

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

  testWidgets('язык системы выбирает локаль, неизвестный — откат к русскому',
      (tester) async {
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

  testWidgets('ручной выбор языка важнее языка устройства и сохраняется',
      (tester) async {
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
