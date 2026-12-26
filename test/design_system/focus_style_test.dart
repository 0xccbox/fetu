import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/design_system/theme/app_component_themes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Фокус — рамка без цветной заливки', () {
    test('focusColor тем прозрачный', () {
      expect(darkTheme.focusColor, AppColors.transparent);
      expect(lightTheme.focusColor, AppColors.transparent);
    });

    test(
        'focusableButtonStyle: фокус — брендовая рамка 2 px, overlay прозрачен',
        () {
      for (final brightness in Brightness.values) {
        final style = AppComponentThemes.focusableButtonStyle(brightness);
        final focused = {WidgetState.focused};

        final side = style.side?.resolve(focused);
        expect(side?.color, AppColors.brandFor(brightness));
        expect(side?.width, 2);
        expect(style.overlayColor?.resolve(focused), AppColors.transparent);
      }
    });

    test('focusableButtonStyle сохраняет overlay базовой кнопки вне фокуса',
        () {
      const pressedColor = Color(0x22FF0000);
      final style = AppComponentThemes.focusableButtonStyle(
        Brightness.dark,
        base: ButtonStyle(
          overlayColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.pressed) ? pressedColor : null,
          ),
        ),
      );
      expect(
        style.overlayColor?.resolve({WidgetState.pressed}),
        pressedColor,
      );
      expect(
        style.overlayColor?.resolve({WidgetState.focused}),
        AppColors.transparent,
      );
    });

    testWidgets(
        'AncestorFocusHighlightBox рисует рамку по фокусу родительского InkWell',
        (tester) async {
      final childKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: darkTheme,
          home: Scaffold(
            body: InkWell(
              onTap: () {},
              child: AncestorFocusHighlightBox(
                child: SizedBox(key: childKey, width: 100, height: 40),
              ),
            ),
          ),
        ),
      );
      Focus.of(tester.element(find.byKey(childKey))).requestFocus();
      await tester.pump();

      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(AncestorFocusHighlightBox),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final border = (box.decoration as BoxDecoration).border as Border?;
      expect(border, isNotNull);
      expect(border!.top.width, 2);
    });

    testWidgets('FocusHighlightBox рисует только рамку 2 px', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(() {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: FocusHighlightBox(
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                focusNode: node,
                onTap: () {},
                child: const SizedBox(width: 100, height: 48),
              ),
            ),
          ),
        ),
      );

      node.requestFocus();
      await tester.pump();

      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(FocusHighlightBox),
          matching: find.byType(DecoratedBox),
        ),
      );
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.color, isNull);
      final border = decoration.border as Border;
      expect(border.top.color, AppColors.brandOnLight);
      expect(border.top.width, 2);
      expect(border.top.style, BorderStyle.solid);
      final shadows = decoration.boxShadow;
      expect(
        shadows == null || shadows.every((s) => s.blurStyle == BlurStyle.outer),
        isTrue,
      );
    });

    test('filled и elevated кнопки используют контрастную рамку фокуса', () {
      for (final brightness in Brightness.values) {
        final expectedColor = brightness == Brightness.dark
            ? AppColors.darkTextPrimary
            : AppColors.lightTextPrimary;
        final focused = {WidgetState.focused};
        final filledSide = AppComponentThemes.filledButtonTheme(brightness)
            .style
            ?.side
            ?.resolve(focused);
        final elevatedSide = AppComponentThemes.elevatedButtonTheme(brightness)
            .style
            ?.side
            ?.resolve(focused);
        expect(filledSide?.color, expectedColor);
        expect(filledSide?.width, 2.5);
        expect(filledSide?.color, isNot(AppColors.brandFor(brightness)));
        expect(elevatedSide?.color, expectedColor);
        expect(elevatedSide?.width, 2.5);
      }
    });
  });
}
