// Тесты адаптивной инфраструктуры: брейкпоинты, ограничение ширины контента,
// корневая рамка для очень широких окон, палитра и токены движения.

import 'package:fetu/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('AppBreakpoints', () {
    test('классифицирует ширину окна по Material 3', () {
      expect(AppBreakpoints.classify(360), WindowSizeClass.compact);
      expect(AppBreakpoints.classify(599.9), WindowSizeClass.compact);
      expect(AppBreakpoints.classify(600), WindowSizeClass.medium);
      expect(AppBreakpoints.classify(840), WindowSizeClass.expanded);
      expect(AppBreakpoints.classify(1200), WindowSizeClass.large);
      expect(AppBreakpoints.classify(3840), WindowSizeClass.large);
    });

    test('широкая раскладка включается от medium', () {
      expect(WindowSizeClass.compact.isWide, isFalse);
      expect(WindowSizeClass.medium.isWide, isTrue);
      expect(WindowSizeClass.large.isRoomy, isTrue);
      expect(WindowSizeClass.medium.isRoomy, isFalse);
    });

    test('ширина списка серверов ограничена минимумом и максимумом', () {
      expect(
        AppBreakpoints.wideListWidth(600),
        AppBreakpoints.wideListMinWidth,
      );
      expect(AppBreakpoints.wideListWidth(1000), closeTo(450, 0.001));
      expect(
        AppBreakpoints.wideListWidth(4000),
        AppBreakpoints.wideListMaxWidth,
      );
    });

    test('отступ центрирования не бывает отрицательным', () {
      expect(AppBreakpoints.gutterFor(400, 640), 0);
      expect(AppBreakpoints.gutterFor(1000, 640), 180);
    });
  });

  group('AdaptiveBody / AppFrame', () {
    testWidgets('AdaptiveBody не даёт форме растянуться на весь монитор', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: AdaptiveBody(child: SizedBox.expand(key: Key('body'))),
        ),
      );
      expect(
        tester.getSize(find.byKey(const Key('body'))).width,
        AppBreakpoints.formMaxWidth,
      );
    });

    testWidgets('AdaptiveBody на телефоне занимает всю ширину', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: AdaptiveBody(child: SizedBox.expand(key: Key('body'))),
        ),
      );
      expect(tester.getSize(find.byKey(const Key('body'))).width, 400);
    });

    testWidgets('AppFrame ограничивает ширину приложения и сообщает её детям', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(2400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      double? seenWidth;
      await tester.pumpWidget(
        MaterialApp(
          home: AppFrame(
            child: Builder(
              builder: (context) {
                seenWidth = MediaQuery.sizeOf(context).width;
                return const SizedBox.expand(key: Key('app'));
              },
            ),
          ),
        ),
      );
      expect(
        tester.getSize(find.byKey(const Key('app'))).width,
        AppBreakpoints.appMaxWidth,
      );
      expect(seenWidth, AppBreakpoints.appMaxWidth);
    });
  });

  group('AppPalette', () {
    test('палитра выбирается по яркости', () {
      expect(AppPalette.of(Brightness.dark), AppPalette.dark);
      expect(AppPalette.of(Brightness.light), AppPalette.light);
      expect(AppPalette.dark.textPrimary, AppColors.darkTextPrimary);
      expect(AppPalette.light.border, AppColors.lightBorder);
    });
  });

  group('AppMotion', () {
    testWidgets('resolve обнуляет анимации при системной настройке', (
      tester,
    ) async {
      Duration? normal;
      Duration? reduced;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              normal = AppMotion.resolve(context, AppMotion.standard);
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: Builder(
                  builder: (inner) {
                    reduced = AppMotion.resolve(inner, AppMotion.standard);
                    return const SizedBox();
                  },
                ),
              );
            },
          ),
        ),
      );
      expect(normal, AppMotion.standard);
      expect(reduced, Duration.zero);
    });

    test('токены упорядочены от быстрых к медленным', () {
      expect(AppMotion.fast < AppMotion.standard, isTrue);
      expect(AppMotion.standard < AppMotion.medium, isTrue);
      expect(AppMotion.medium < AppMotion.slow, isTrue);
    });

    test('переходы страниц одинаковы на всех платформах', () {
      final builders = appPageTransitions.builders;
      for (final platform in TargetPlatform.values) {
        expect(builders[platform], isA<AppPageTransitionsBuilder>());
      }
    });
  });
}
