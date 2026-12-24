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
}
