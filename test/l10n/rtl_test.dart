import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<TextDirection> pumpDirection(
    WidgetTester tester,
    Locale locale,
  ) async {
    late TextDirection direction;
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            direction = Directionality.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return direction;
  }

  testWidgets('урду, персидский и арабский — RTL, RU/EN/TR — LTR',
      (tester) async {
    expect(await pumpDirection(tester, const Locale('ur')), TextDirection.rtl);
    expect(await pumpDirection(tester, const Locale('fa')), TextDirection.rtl);
    expect(await pumpDirection(tester, const Locale('ar')), TextDirection.rtl);
    expect(await pumpDirection(tester, const Locale('ru')), TextDirection.ltr);
    expect(await pumpDirection(tester, const Locale('en')), TextDirection.ltr);
    expect(await pumpDirection(tester, const Locale('tr')), TextDirection.ltr);
  });

  testWidgets('экран в урду переводит строки и зеркалит Row', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ur'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => Row(
              textDirection: Directionality.of(context),
              children: [
                const SizedBox(width: 10, key: Key('first')),
                Text(context.l10n.statusConnected, key: const Key('label')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(
      tester.element(find.byKey(const Key('label'))),
    )!;
    expect(l10n.localeName, 'ur');
    expect(find.text('منسلک'), findsOneWidget);
    final dir =
        Directionality.of(tester.element(find.byKey(const Key('label'))));
    expect(dir, TextDirection.rtl);
  });
}
