import 'package:fetu/design_system/components/app_notice.dart';
import 'package:fetu/design_system/motion/app_motion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpHost(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AppNoticeHost(
          child: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => AppNoticeHost.show(
                    context,
                    const AppNoticeData(
                      message: 'Режим включён',
                      detail: 'Открытые страницы обновите вручную.',
                    ),
                  ),
                  child: const Text('Показать'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('показывает короткое уведомление поверх и сам скрывает его',
      (tester) async {
    await pumpHost(tester);
    await tester.tap(find.text('Показать'));
    await tester.pump();
    await tester.pump(AppMotion.standard);

    expect(find.text('Режим включён'), findsOneWidget);
    expect(find.text('Открытые страницы обновите вручную.'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Режим включён'),
        matching: find.byType(Material),
      ),
      findsWidgets,
      reason: 'без предка Material текст получает жёлтое подчёркивание',
    );
    expect(
      find.ancestor(
        of: find.text('Режим включён'),
        matching: find.byType(IgnorePointer),
      ),
      findsWidgets,
      reason: 'уведомление не должно перехватывать нажатия',
    );

    await tester.pump(AppMotion.noticeLifetime);
    await tester.pumpAndSettle();
    expect(find.text('Режим включён'), findsNothing);
  });

  testWidgets('повтор того же текста продлевает показ без дубля',
      (tester) async {
    await pumpHost(tester);
    final context = tester.element(find.text('Показать'));
    const notice = AppNoticeData(message: 'Готово');
    AppNoticeHost.show(context, notice);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    AppNoticeHost.show(context, notice);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Готово'), findsOneWidget);
    expect(find.text('Готово').evaluate().length, 1);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Готово'), findsNothing);
  });

  testWidgets('новый текст заменяет предыдущее уведомление', (tester) async {
    await pumpHost(tester);
    final context = tester.element(find.text('Показать'));
    AppNoticeHost.show(
      context,
      const AppNoticeData(message: 'Первое', icon: Icons.check_rounded),
    );
    await tester.pump();
    await tester.pump(AppMotion.standard);
    AppNoticeHost.show(
      context,
      const AppNoticeData(
        message: 'Второе',
        tone: AppNoticeTone.warning,
        icon: Icons.warning_amber_rounded,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Первое'), findsNothing);
    expect(find.text('Второе'), findsOneWidget);
    await tester.pump(AppMotion.noticeLifetime);
    await tester.pumpAndSettle();
  });

  testWidgets('капсула не перехватывает нажатие под собой', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AppNoticeHost(
          child: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  width: 240,
                  height: 60,
                  child: TextButton(
                    onPressed: () => taps++,
                    child: const Text('Под капсулой'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final context = tester.element(find.text('Под капсулой'));
    AppNoticeHost.show(context, const AppNoticeData(message: 'Готово'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Под капсулой'), warnIfMissed: false);
    await tester.pump();
    expect(taps, 1);
    await tester.pump(AppMotion.noticeLifetime);
    await tester.pumpAndSettle();
  });

  testWidgets('уведомление поднимается над открытой клавиатурой',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);

    await pumpHost(tester);
    final context = tester.element(find.text('Показать'));
    AppNoticeHost.show(context, const AppNoticeData(message: 'Готово'));
    await tester.pumpAndSettle();

    final rect = tester.getRect(find.text('Готово'));
    expect(rect.bottom, lessThanOrEqualTo(500));
    expect(rect.top, greaterThan(0));
  });

  testWidgets('без хоста вызов безопасен, а удаление хоста отменяет таймер',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SizedBox.shrink())),
    );
    final bareContext = tester.element(find.byType(Scaffold));
    expect(
      () => AppNoticeHost.show(
        bareContext,
        const AppNoticeData(message: 'Никто не слышит'),
      ),
      returnsNormally,
    );

    await pumpHost(tester);
    final context = tester.element(find.text('Показать'));
    AppNoticeHost.show(context, const AppNoticeData(message: 'Готово'));
    await tester.pump();
    await tester.pump(AppMotion.standard);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(AppMotion.noticeLifetime);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'короткое уведомление живёт в левом слоте AppBar без дубля под шапкой',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            AppNoticeHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            centerTitle: false,
            titleSpacing: 16,
            title: const AppNoticeHeaderSlot(),
            actions: [
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.add_rounded),
              ),
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.shield_outlined),
              ),
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          ),
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => AppNoticeHost.show(
                context,
                const AppNoticeData(message: 'Обновлено'),
              ),
              child: const Text('Обновить'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // В покое в AppBar нет ни одного Text.
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.byType(Text)),
      findsNothing,
    );

    await tester.tap(find.text('Обновить'));
    await tester.pumpAndSettle();

    expect(find.text('Обновлено'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Обновлено'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.pump(AppMotion.noticeLifetime);
    await tester.pumpAndSettle();
    expect(find.text('Обновлено'), findsNothing);
  });

  testWidgets(
      'уведомление с пояснением или не влезающее в узкую шапку уходит под неё',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          builder: (context, child) =>
              AppNoticeHost(child: child ?? const SizedBox.shrink()),
          home: Scaffold(
            appBar: AppBar(
              automaticallyImplyLeading: false,
              centerTitle: false,
              titleSpacing: 16,
              title: const AppNoticeHeaderSlot(),
              actions: [
                IconButton(
                  onPressed: () {},
                  icon: const Icon(Icons.add_rounded),
                ),
                IconButton(
                  onPressed: () {},
                  icon: const Icon(Icons.shield_outlined),
                ),
                IconButton(
                  onPressed: () {},
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
            ),
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => AppNoticeHost.show(
                      context,
                      const AppNoticeData(
                        message: 'Очень длинное сообщение о проверке',
                      ),
                    ),
                    child: const Text('Длинное'),
                  ),
                  TextButton(
                    onPressed: () => AppNoticeHost.show(
                      context,
                      const AppNoticeData(
                        message: 'Готово',
                        detail: 'Пояснение снизу',
                      ),
                    ),
                    child: const Text('С пояснением'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Длинное'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Очень длинное сообщение о проверке'),
      ),
      findsNothing,
    );
    expect(find.text('Очень длинное сообщение о проверке'), findsOneWidget);
    final appBarBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
    expect(
      tester.getTopLeft(find.text('Очень длинное сообщение о проверке')).dy,
      greaterThanOrEqualTo(appBarBottom),
    );

    await tester.tap(find.text('С пояснением'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Готово'),
      ),
      findsNothing,
    );
    expect(find.text('Пояснение снизу'), findsOneWidget);
    await tester.pump(AppMotion.noticeLifetime);
    await tester.pumpAndSettle();
  });

  testWidgets(
      'при открытии вложенного экрана уведомление уходит из старой шапки',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            AppNoticeHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            centerTitle: false,
            title: const AppNoticeHeaderSlot(),
          ),
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () {
                AppNoticeHost.show(
                  context,
                  const AppNoticeData(message: 'Скопировано'),
                );
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('Настройки')),
                      body: const SizedBox.shrink(),
                    ),
                  ),
                );
              },
              child: const Text('Открыть'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Открыть'));
    await tester.pumpAndSettle();

    expect(find.text('Настройки'), findsOneWidget);
    expect(find.text('Скопировано'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Скопировано'),
      ),
      findsNothing,
    );
    await tester.pump(AppMotion.noticeLifetime);
    await tester.pumpAndSettle();
  });

  testWidgets('со статус-баром уведомление под шапкой не перекрывает AppBar',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 48);
    tester.view.viewPadding = const FakeViewPadding(top: 48);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            AppNoticeHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          appBar: AppBar(title: const Text('Настройки')),
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => AppNoticeHost.show(
                context,
                const AppNoticeData(message: 'Сохранено'),
              ),
              child: const Text('Сохранить'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();

    final appBarBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
    final noticeTop = tester.getTopLeft(find.text('Сохранено')).dy;
    expect(appBarBottom, 48 + kToolbarHeight);
    expect(noticeTop, greaterThan(appBarBottom));
    // Вложенная капсула держится в нижней части экрана и не закрывает верх.
    expect(noticeTop, greaterThan(422));
    await tester.pump(AppMotion.noticeLifetime);
    await tester.pumpAndSettle();
  });

  testWidgets('при очень крупном шрифте пилюля в шапке не выходит за AppBar',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            AppNoticeHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: const AppNoticeHeaderSlot(),
          ),
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () => AppNoticeHost.show(
                    context,
                    const AppNoticeData(message: 'OK'),
                  ),
                  child: const Text('Короткое'),
                ),
                TextButton(
                  onPressed: () => AppNoticeHost.show(
                    context,
                    const AppNoticeData(
                      message: 'Очень длинное системное сообщение для шапки',
                    ),
                  ),
                  child: const Text('Длинное'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Короткое'));
    await tester.pumpAndSettle();

    final barRect = tester.getRect(find.byType(AppBar));
    final okRect = tester.getRect(find.text('OK'));
    expect(okRect.top, greaterThanOrEqualTo(barRect.top));
    expect(okRect.bottom, lessThanOrEqualTo(barRect.bottom));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Длинное'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Очень длинное системное сообщение для шапки'),
      ),
      findsNothing,
    );
    expect(
      tester
          .getTopLeft(
            find.text('Очень длинное системное сообщение для шапки'),
          )
          .dy,
      greaterThanOrEqualTo(barRect.bottom),
    );
    expect(tester.takeException(), isNull);
    await tester.pump(AppMotion.noticeLifetime);
    await tester.pumpAndSettle();
  });
}
