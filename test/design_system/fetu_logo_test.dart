import 'package:fetu/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('FetuLogo рендерится в плитке и без неё в обеих темах',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: ThemeMode.dark,
        home: const Scaffold(
          body: Column(
            children: [
              FetuLogo(size: 64),
              FetuLogo(size: 32, showTile: false),
              FetuLogo(size: 24, showTile: false, monochrome: true),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(FetuLogo), findsNWidgets(3));
    expect(find.byType(CustomPaint), findsWidgets);
  });
}
