import 'package:fetu/core/app/startup_recovery_app.dart';
import 'package:fetu/l10n/app_localizations_ar.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget recovery() => StartupRecoveryApp(
        error: StateError('storage'),
        onRetry: () async {},
        onResetAndRetry: () async {},
        onResetSecureStorageAndRetry: () async {},
      );

  testWidgets(
      'неподдерживаемая системная локаль на экране восстановления даёт русский, '
      'а не арабский RTL', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(recovery());
    await tester.pumpAndSettle();

    final ctx = tester.element(find.byType(Scaffold));
    expect(Localizations.localeOf(ctx), const Locale('ru'));
    expect(Directionality.of(ctx), TextDirection.ltr);
    expect(
      find.text(AppLocalizationsRu().startupRecoveryTitle),
      findsOneWidget,
    );
    expect(
      find.text(AppLocalizationsAr().startupRecoveryTitle),
      findsNothing,
    );
  });

  testWidgets(
      'второй поддерживаемый язык из списка выбирается на восстановлении',
      (tester) async {
    tester.platformDispatcher.localesTestValue = const [
      Locale('fr', 'FR'),
      Locale('ar', 'EG'),
    ];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(recovery());
    await tester.pumpAndSettle();

    final ctx = tester.element(find.byType(Scaffold));
    expect(Localizations.localeOf(ctx), const Locale('ar'));
    expect(Directionality.of(ctx), TextDirection.rtl);
    expect(
      find.text(AppLocalizationsAr().startupRecoveryTitle),
      findsOneWidget,
    );
  });
}
