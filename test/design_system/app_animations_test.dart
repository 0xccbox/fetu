// Тесты общих анимаций: плавное раскрытие блоков и каскадное появление строк.
// Проверяем сокрытие содержимого в свёрнутом виде, завершение движения и
// уважение системной настройки «убрать анимации».

import 'package:fetu/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('AppCollapse', () {
    testWidgets('свёрнутый блок не держит содержимое в дереве', (tester) async {
      var expanded = false;
      late StateSetter setOuter;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                setOuter = setState;
                return AppCollapse(
                  expanded: expanded,
                  child: const Text('Содержимое'),
                );
              },
            ),
          ),
        ),
      );
      expect(find.text('Содержимое'), findsNothing);

      setOuter(() => expanded = true);
      await tester.pumpAndSettle();
      expect(find.text('Содержимое'), findsOneWidget);

      setOuter(() => expanded = false);
      await tester.pump();
      // Во время сворачивания старый ребёнок ещё плавно исчезает.
      expect(find.text('Содержимое'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Содержимое'), findsNothing);
    });

    testWidgets('при системном отключении анимаций раскрывается сразу',
        (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: AppCollapse(
                expanded: true,
                child: Text('Сразу'),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Сразу'), findsOneWidget);
    });
  });

  group('AppStaggeredReveal', () {
    testWidgets('строка появляется плавно и полностью через свою задержку',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppStaggeredReveal(
              index: 2,
              child: Text('Строка'),
            ),
          ),
        ),
      );
      await tester.pump();
      final fade = tester.widget<FadeTransition>(
        find
            .descendant(
              of: find.byType(AppStaggeredReveal),
              matching: find.byType(FadeTransition),
            )
            .first,
      );
      expect(fade.opacity.value, lessThan(1));

      await tester.pump(AppMotion.standard + AppMotion.staggerDelay(2));
      expect(fade.opacity.value, 1);
    });

    testWidgets('при системном отключении анимаций строка видна сразу',
        (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: AppStaggeredReveal(index: 3, child: Text('Сразу')),
            ),
          ),
        ),
      );
      await tester.pump();
      final fade = tester.widget<FadeTransition>(
        find
            .descendant(
              of: find.byType(AppStaggeredReveal),
              matching: find.byType(FadeTransition),
            )
            .first,
      );
      expect(fade.opacity.value, 1);
    });

    testWidgets('строки дальше лимита не тратят анимацию', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppStaggeredReveal(
              index: 50,
              child: Text('Далёкая строка'),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Далёкая строка'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppStaggeredReveal),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
    });

    testWidgets('граница лимита: индекс 7 анимируется, 8 — сразу',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                AppStaggeredReveal(index: 7, child: Text('Седьмая')),
                AppStaggeredReveal(index: 8, child: Text('Восьмая')),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.descendant(
          of: find.byWidgetPredicate(
            (widget) => widget is AppStaggeredReveal && widget.index == 7,
          ),
          matching: find.byType(FadeTransition),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byWidgetPredicate(
            (widget) => widget is AppStaggeredReveal && widget.index == 8,
          ),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
    });
  });
}
