import 'package:fetu/design_system/theme/app_colors.dart';
import 'package:fetu/design_system/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('темы собираются один раз за процесс', () {
    expect(identical(darkTheme, darkTheme), isTrue);
    expect(identical(lightTheme, lightTheme), isTrue);
    expect(identical(darkTheme, lightTheme), isFalse);
    expect(darkTheme.brightness, Brightness.dark);
    expect(lightTheme.brightness, Brightness.light);
  });

  test('рамка фокуса поля ввода контрастна в обеих темах', () {
    final lightBorder =
        lightTheme.inputDecorationTheme.focusedBorder! as OutlineInputBorder;
    final darkBorder =
        darkTheme.inputDecorationTheme.focusedBorder! as OutlineInputBorder;
    expect(lightBorder.borderSide.color, AppColors.brandOnLight);
    expect(darkBorder.borderSide.color, AppColors.brand);
  });
}
