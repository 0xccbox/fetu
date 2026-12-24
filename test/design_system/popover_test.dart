// Тесты общего мини-окна (showAnchoredPopover, PopoverTile) и темы
// переключателей: окно открывается у якоря, строка-переключатель не закрывает
// окно, вариант закрывает; выключенный переключатель серый, включённый зелёный.

import 'package:fetu/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
    expect(find.byType(AppSwitch), findsOneWidget);
    expect(tester.widget<AppSwitch>(find.byType(AppSwitch)).value, isFalse);

    // Тап по строке включает переключатель, окно остаётся открытым.
    await tester.tap(find.text('Переключатель'));
    await tester.pumpAndSettle();
    expect(tester.widget<AppSwitch>(find.byType(AppSwitch)).value, isTrue);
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

  testWidgets(
      'включённый toggle не заливает всю строку зелёным, использует AppSwitch',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: Scaffold(
          body: Column(
            children: [
              PopoverTile.toggle(
                icon: Icons.wifi,
                title: 'Умная смена сети',
                value: true,
                onChanged: (_) {},
              ),
              PopoverTile.option(
                icon: Icons.check,
                title: 'Выбранный режим',
                checked: true,
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(AppSwitch), findsOneWidget);
    final toggleBox = tester.widget<AnimatedContainer>(
      find
          .descendant(
            of: find.widgetWithText(PopoverTile, 'Умная смена сети'),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    expect(
      (toggleBox.decoration! as BoxDecoration).color,
      AppColors.transparent,
    );

    final optionBox = tester.widget<AnimatedContainer>(
      find
          .descendant(
            of: find.widgetWithText(PopoverTile, 'Выбранный режим'),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    expect(
      (optionBox.decoration! as BoxDecoration).color,
      isNot(AppColors.transparent),
    );
  });

  testWidgets(
      'на широком экране TV мини-окно выровнено по якорю внутри AppFrame',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1920, 1080);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final anchorKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        builder: (context, child) => AppFrame(child: child!),
        home: Scaffold(
          body: Stack(
            children: [
              Positioned(
                left: 500,
                top: 100,
                child: Builder(
                  builder: (anchor) => TextButton(
                    key: anchorKey,
                    onPressed: () => showAnchoredPopover<void>(
                      anchor,
                      title: 'Меню',
                      estimatedHeight: PopoverMetrics.estimateHeight(1),
                      builder: (_) => const SizedBox(height: 48),
                    ),
                    child: const Text('Якорь'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.text('Якорь'));
    await tester.pumpAndSettle();

    final anchorRect = tester.getRect(find.byKey(anchorKey));
    final popoverRect = tester.getRect(find.byType(BackdropFilter));
    expect(popoverRect.width, closeTo(PopoverMetrics.width, 0.5));
    expect(popoverRect.right, closeTo(anchorRect.right, 1.0));
  });

  testWidgets('при отключении анимаций мини-окно открывается мгновенно',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: _Harness(),
        ),
      ),
    );

    await tester.tap(find.text('Якорь'));
    await tester.pump();

    expect(find.text('Заголовок'), findsOneWidget);
    final route = ModalRoute.of(tester.element(find.text('Заголовок')))!;
    expect(route.transitionDuration, Duration.zero);
    expect(route.reverseTransitionDuration, Duration.zero);
    await tester.pumpAndSettle();
  });

  testWidgets('высокий поповер не залезает под статус-бар даже внутри SafeArea',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 620);
    tester.view.viewPadding = const FakeViewPadding(top: 48, bottom: 24);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewPadding();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: Scaffold(
          body: SafeArea(
            child: Align(
              alignment: Alignment.centerRight,
              child: Builder(
                builder: (anchor) => TextButton(
                  onPressed: () => showAnchoredPopover<void>(
                    anchor,
                    title: 'Длинный список',
                    estimatedHeight: PopoverMetrics.estimateHeight(9),
                    builder: (_) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < 9; i++)
                          PopoverTile.option(
                            icon: Icons.schedule_rounded,
                            title: 'Пункт $i',
                            checked: i == 0,
                            onTap: () {},
                          ),
                      ],
                    ),
                  ),
                  child: const Text('Открыть'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Открыть'));
    await tester.pumpAndSettle();

    final titleTop = tester.getTopLeft(find.text('Длинный список')).dy;
    expect(titleTop, greaterThanOrEqualTo(48 + PopoverMetrics.margin));
  });
}
