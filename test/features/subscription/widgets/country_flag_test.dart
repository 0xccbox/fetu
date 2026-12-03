import 'package:fetu/features/subscription/widgets/server_location.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'флаг EU есть в локальном архиве (нода «Автопилот»)',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: CountryFlag(country: 'EU')),
          ),
        ),
      );
      final flag = find.byType(CountryFlag);
      expect(flag, findsOneWidget);
      final loader = find.descendant(
        of: flag,
        matching: find.byWidgetPredicate((widget) => widget is FutureBuilder),
      );
      await tester.runAsync(
        () => tester.widget<FutureBuilder>(loader).future!,
      );
      await tester.pumpAndSettle();

      final image = find.descendant(of: flag, matching: find.byType(Image));
      expect(image, findsOneWidget);
      await tester.runAsync(
        () => precacheImage(
          tester.widget<Image>(image).image,
          tester.element(image),
        ),
      );
      await tester.pumpAndSettle();
      final pixels = find.descendant(of: flag, matching: find.byType(RawImage));
      expect(tester.widget<RawImage>(pixels).image, isNotNull);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );
}
