// Тесты маршрутизации «по провайдеру»: выбор провайдера по подключённому
// серверу и уникальные id списков у дополнительных провайдеров (основной
// остаётся без префикса, чтобы сохранённые переключатели не терялись).

import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_routing.dart';
import 'package:fetu/features/subscription/services/routing_provider_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';

const _urlA = 'https://a.example/sub';
const _urlB = 'https://b.example/sub';

/// Подписка со своим списком `ru` (одинаковый id у обоих провайдеров).
Map<String, dynamic> _provider(String name, String nodeId) => {
      ...minimalSubscription(nodes: [validNode(id: nodeId)]),
      'name': name,
      'features': {
        'split_tunnel': {
          'enabled': true,
          'rule_sets': [
            {
              'id': 'ru',
              'url': 'https://lists.example/ru.srs',
              'action': 'direct',
              'name': 'Россия напрямую',
            },
          ],
        },
      },
    };

void main() {
  late TestStorage storage;
  var tick = 0;

  SubscriptionController build([String? key]) => SubscriptionController(
        storage: storage,
        fetcher: (url) async => asJson(
          url == _urlA ? _provider('A', 'a-1') : _provider('B', 'b-1'),
        ),
        storageKey: key ?? 'subscription.active.v1',
      );

  Future<ProvidersController> twoProviders() async {
    final providers = ProvidersController(
      primary: build(),
      storage: storage,
      createExtra: build,
      clock: () => DateTime.fromMicrosecondsSinceEpoch(++tick),
    );
    await providers.addFromUrl(_urlA);
    await providers.addFromUrl(_urlB);
    return providers;
  }

  setUp(() {
    storage = TestStorage();
    tick = 0;
  });

  group('RoutingProviderResolver', () {
    test('правила берутся у провайдера подключённого сервера', () async {
      final providers = await twoProviders();
      addTearDown(providers.dispose);
      final resolver = RoutingProviderResolver(providers: () => providers.all);
      final nodeA = providers.primary.subscription!.nodes.single.toServerNode();
      final nodeB =
          providers.extras.single.subscription!.nodes.single.toServerNode();

      expect(resolver.active(nodeA), same(providers.primary));
      expect(resolver.active(nodeB), same(providers.extras.single));
    });

    test('без узла остаётся прошлый провайдер, иначе основной', () async {
      final providers = await twoProviders();
      addTearDown(providers.dispose);
      final resolver = RoutingProviderResolver(providers: () => providers.all);

      expect(resolver.active(null), same(providers.primary));
      expect(
        resolver.active(null, fallback: providers.extras.single),
        same(providers.extras.single),
      );
    });
  });

  group('Пакеты нескольких провайдеров', () {
    test('одинаковые id списков не пересекаются между провайдерами', () async {
      final providers = await twoProviders();
      addTearDown(providers.dispose);

      expect(providers.primary.routingIdPrefix, isEmpty);
      expect(providers.extras.single.routingIdPrefix, isNotEmpty);

      final primaryIds = [for (final p in providers.primary.routingPacks) p.id];
      final extraIds = [
        for (final p in providers.extras.single.routingPacks) p.id,
      ];
      // У основного id прежний — сохранённые переключатели не теряются.
      expect(primaryIds, ['provider:ru']);
      expect(extraIds.single, startsWith('provider:x'));
      expect(extraIds.single, endsWith('-ru'));
      expect(extraIds.single, isNot(primaryIds.single));
    });
  });
}
