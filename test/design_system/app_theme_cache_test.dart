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
}
