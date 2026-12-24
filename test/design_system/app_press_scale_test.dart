// Тесты микрожеста «прожатия»: строка/кнопка мягко сжимается при нажатии,
// отпускает при движении пальца, уважает отключение анимаций и disabled.

import 'package:fetu/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host({
  bool enabled = true,
  bool reduceMotion = false,
  double scale = 0.9,
}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: MaterialApp(
      home: Scaffold(
        body: Center(
          child: AppPressScale(
            enabled: enabled,
            scale: scale,
            child: const ColoredBox(
              key: ValueKey<String>('target'),
              color: Color(0xFF000000),
              child: SizedBox(width: 120, height: 48),
            ),
          ),
        ),
      ),
    ),
  );
}

double _scale(WidgetTester tester) =>
    tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

void main() {
  testWidgets('сжимается при нажатии и возвращается после отпускания',
      (tester) async {
    await tester.pumpWidget(_host());
    expect(_scale(tester), 1.0);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey<String>('target'))),
    );
    await tester.pump(AppMotion.fast);
    expect(_scale(tester), 0.9);

    await gesture.up();
    await tester.pump(AppMotion.fast);
    expect(_scale(tester), 1.0);
  });

  testWidgets('движение больше порога отменяет сжатие', (tester) async {
    await tester.pumpWidget(_host());
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey<String>('target'))),
    );
    await tester.pump(AppMotion.fast);
    expect(_scale(tester), 0.9);

    await gesture.moveBy(const Offset(24, 0));
    await tester.pump(AppMotion.fast);
    expect(_scale(tester), 1.0);

    await gesture.up();
    await tester.pump();
  });

  testWidgets('disabled и режим без анимаций не меняют масштаб',
      (tester) async {
    await tester.pumpWidget(_host(enabled: false));
    final disabled = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey<String>('target'))),
    );
    await tester.pump(AppMotion.fast);
    expect(_scale(tester), 1.0);
    await disabled.up();

    await tester.pumpWidget(_host(reduceMotion: true));
    final reduced = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey<String>('target'))),
    );
    await tester.pump(AppMotion.fast);
    expect(_scale(tester), 1.0);
    await reduced.up();
  });
}
