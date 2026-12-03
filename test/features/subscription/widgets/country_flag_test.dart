import 'package:fetu/features/subscription/models/node_domain_entry.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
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

  group('serverDisplayNameIn — различение одноимённых узлов', () {
    SubscriptionNode node(
      String name, {
      String? country,
      String? city,
      List<String> hosts = const ['de1.example.com'],
    }) =>
        SubscriptionNode(
          id: 'test-${name.hashCode.toUnsigned(20)}',
          name: name,
          country: country,
          city: city,
          domains: [
            for (final host in hosts)
              NodeDomainEntry(
                address: host,
                priority: 1,
                type: NodeDomainType.domain,
              ),
          ],
          protocols: const [],
        );

    test('без коллизии — обычное имя', () {
      final berlin = node('Berlin');
      final tokyo = node('Tokyo');
      expect(serverDisplayNameIn(berlin, [berlin, tokyo]), 'Berlin');
    });

    test('при коллизии добавляет город, затем хост', () {
      final withCity = node('France', country: 'FR', city: 'Paris');
      final withHost =
          node('France', country: 'FR', hosts: ['fr2.example.com']);
      final siblings = [withCity, withHost];

      expect(serverDisplayNameIn(withCity, siblings), 'France · Paris');
      expect(
        serverDisplayNameIn(withHost, siblings),
        'France · fr2.example.com',
      );
    });

    test('флаг-эмодзи в имени не мешает коллизии', () {
      final a = node('🇫🇷 France');
      final b = node('🇫🇷 France', hosts: ['fr2.example.com']);
      // serverDisplayName срезает флаги — коллизия видна, различитель — хост.
      expect(serverDisplayNameIn(a, [a, b]), 'France · de1.example.com');
      expect(serverDisplayNameIn(b, [a, b]), 'France · fr2.example.com');
    });
  });
}
