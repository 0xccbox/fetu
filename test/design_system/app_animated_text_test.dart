// Тесты плавной смены текста: при смене значения старое и новое накладываются
// через AnimatedSwitcher, а при отключённых анимациях текст меняется сразу.

import 'package:fetu/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('AnimatedText плавно меняет значение и оставляет только новое',
      (tester) async {
    Widget host(String value) => MaterialApp(
          home: Scaffold(
            body: AppAnimatedText(
              value,
              style: const TextStyle(fontSize: 16),
            ),
          ),
        );

    await tester.pumpWidget(host('00:01'));
    expect(find.text('00:01'), findsOneWidget);

    await tester.pumpWidget(host('00:02'));
    await tester.pump();
    expect(find.byType(AnimatedSwitcher), findsOneWidget);
    expect(find.text('00:01'), findsOneWidget);
    expect(find.text('00:02'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('00:01'), findsNothing);
    expect(find.text('00:02'), findsOneWidget);
  });

  testWidgets('при системном отключении анимаций текст меняется сразу',
      (tester) async {
    Widget host(String value) => MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: AppAnimatedText(
                value,
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
        );

    await tester.pumpWidget(host('Было'));
    expect(find.text('Было'), findsOneWidget);

    await tester.pumpWidget(host('Стало'));
    expect(find.byType(AnimatedSwitcher), findsNothing);
    expect(find.text('Было'), findsNothing);
    expect(find.text('Стало'), findsOneWidget);
  });
}
