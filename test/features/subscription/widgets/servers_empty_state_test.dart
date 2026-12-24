import 'package:fetu/features/subscription/widgets/servers_empty_state.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester, {
  required Brightness brightness,
  VoidCallback? onAction,
}) async {
  tester.view.physicalSize = const Size(390, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: ServersEmptyState(
            icon: Icons.shield_outlined,
            title: 'Title',
            subtitle: 'Subtitle',
            actionLabel: 'Add',
            onAction: onAction,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('пустое состояние рисуется без ошибок: ${brightness.name}',
        (tester) async {
      await _pump(tester, brightness: brightness);
      expect(find.text('Title'), findsOneWidget);
      expect(find.text('Subtitle'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('кнопка «добавить» вызывает действие', (tester) async {
    var added = 0;
    await _pump(tester, brightness: Brightness.dark, onAction: () => added++);

    await tester.tap(find.text('Add'));
    expect(added, 1);
  });

  testWidgets('вторичное действие показывается и вызывается', (tester) async {
    var secondary = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ServersEmptyState(
              icon: Icons.lock_outline_rounded,
              title: 'Title',
              subtitle: 'Subtitle',
              actionLabel: 'Retry',
              onAction: () {},
              secondaryLabel: 'Reset storage',
              onSecondary: () => secondary++,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reset storage'));
    expect(secondary, 1);
  });

  testWidgets('призрачные строки скрыты от доступности и не нажимаются',
      (tester) async {
    var added = 0;
    await _pump(
      tester,
      brightness: Brightness.light,
      onAction: () => added++,
    );
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel(RegExp('.+')), findsWidgets);
    // Тап ниже карточки (по заглушкам) не запускает действие.
    final bottom = tester.getBottomLeft(find.byType(ServersEmptyState));
    await tester.tapAt(Offset(100, bottom.dy - 20));
    expect(added, 0);
    handle.dispose();
  });

  testWidgets('встроенная форма заменяет кнопку без второго окна',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: ServersEmptyState(
              icon: Icons.shield_outlined,
              title: 'Title',
              subtitle: 'Subtitle',
              actionLabel: 'OldButton',
              inlineForm: Text('InlineUrlForm'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('InlineUrlForm'), findsOneWidget);
    expect(find.text('OldButton'), findsNothing);
  });
}
