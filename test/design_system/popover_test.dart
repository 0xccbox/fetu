// Тесты общего мини-окна (showAnchoredPopover, PopoverTile) и темы
// переключателей: окно открывается у якоря, строка-переключатель не закрывает
// окно, вариант закрывает; выключенный переключатель серый, включённый зелёный.

import 'package:fetu/design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Кнопка-якорь, открывающая мини-окно с переключателем и вариантом.
class _Harness extends StatefulWidget {
  const _Harness();

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  bool toggled = false;
  String? picked;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Align(
        alignment: Alignment.topRight,
        child: Builder(
          builder: (anchor) => TextButton(
            onPressed: () => showAnchoredPopover<String>(
              anchor,
              title: 'Заголовок',
              subtitle: 'Подзаголовок',
              estimatedHeight: PopoverMetrics.estimateHeight(2),
              builder: (_) => StatefulBuilder(
                builder: (context, setInner) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PopoverTile.toggle(
                      icon: Icons.wifi,
                      title: 'Переключатель',
                      value: toggled,
                      onChanged: (v) {
                        setState(() => toggled = v);
                        setInner(() {});
                      },
                    ),
                    PopoverTile.option(
                      icon: Icons.bolt,
                      title: 'Вариант',
                      checked: picked == 'a',
                      onTap: () {
                        setState(() => picked = 'a');
                        Navigator.pop(context, 'a');
                      },
                    ),
                  ],
                ),
              ),
            ),
            child: const Text('Якорь'),
          ),
        ),
      ),
    );
  }
}

void main() {
  testWidgets('мини-окно открывается, переключатель не закрывает окно',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: darkTheme, home: const _Harness()),
    );

    await tester.tap(find.text('Якорь'));
    await tester.pumpAndSettle();

    expect(find.text('Заголовок'), findsOneWidget);
    expect(find.text('Подзаголовок'), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

    // Тап по строке включает переключатель, окно остаётся открытым.
    await tester.tap(find.text('Переключатель'));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(find.text('Заголовок'), findsOneWidget);

    // Тап по варианту закрывает окно.
    await tester.tap(find.text('Вариант'));
    await tester.pumpAndSettle();
    expect(find.text('Заголовок'), findsNothing);
  });

  testWidgets('мини-окно закрывается при изменении размера окна (Windows)',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(theme: darkTheme, home: const _Harness()),
    );
    await tester.tap(find.text('Якорь'));
    await tester.pumpAndSettle();
    expect(find.text('Заголовок'), findsOneWidget);

    // Пользователь потянул границу окна: якорь устарел — окно закрывается.
    tester.view.physicalSize = const Size(1000, 700);
    await tester.pumpAndSettle();
    expect(find.text('Заголовок'), findsNothing);
  });

  testWidgets('переключатель темы: серый выкл., зелёный вкл.', (tester) async {
    final theme = darkTheme.switchTheme;
    expect(
      theme.trackColor!.resolve(<WidgetState>{WidgetState.selected}),
      AppColors.brand,
    );
    expect(
      theme.trackColor!.resolve(<WidgetState>{}),
      isNot(AppColors.brand),
    );
  });
}
