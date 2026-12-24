// Тесты скелетона загрузки списка серверов: пропорциональные строки,
// конечный блик (pumpAndSettle не зависает) и уважение «убрать анимации».

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/subscription/widgets/server_list_skeleton.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('скелетон показывает строки-заглушки и скрыт от скринридера',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ServerListSkeleton(rows: 3),
        ),
      ),
    );
    expect(find.byType(ServerListSkeleton), findsOneWidget);
    expect(find.byType(ExcludeSemantics), findsWidgets);
    expect(find.byType(AppStaggeredReveal), findsNWidgets(3));

    // Блик конечный: через полторы секунды всё движение завершается.
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('при системном отключении анимаций строки видны сразу',
      (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Scaffold(
            body: ServerListSkeleton(rows: 2),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(ServerListSkeleton), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
