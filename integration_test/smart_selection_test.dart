import 'dart:convert';

import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:integration_test/integration_test.dart';

import '../test/helpers/subscription_fixtures.dart';
import '../test/helpers/test_setup.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Android: умный выбор трёх UDP-узлов идёт по load_percent, а не по порядку',
    (_) async {
      await setupTestDependencies(
        fetcher: (_) async => '',
        smartSelectHandler: (_) async => null,
        tcpProbe: (_, __, ___) async => throw StateError(
          'Чисто-UDP узел не должен проверяться TCP-рукопожатием',
        ),
      );
      final services = GetIt.instance;
      addTearDown(() async {
        await services.reset(dispose: true);
      });

      final subscriptions = services<SubscriptionController>();
      await subscriptions.addFromRaw(
        jsonEncode({
          ...minimalSubscription(
            nodes: [
              {
                ...udpOnlyNode(id: 'lv-1'),
                'name': 'Latvia-01',
                'country': 'LV',
                'load_percent': 90,
              },
              {
                ...udpOnlyNode(id: 'nl-1'),
                'name': 'Netherlands-01',
                'country': 'NL',
                'load_percent': 10,
              },
              {
                ...udpOnlyNode(id: 'us-1'),
                'name': 'United States-01',
                'country': 'US',
                'load_percent': 30,
              },
            ],
          ),
          'name': 'Smart Selection Integration',
          'features': const {
            'smart_selection': {'enabled': true},
          },
        }),
      );

      final subscription = subscriptions.subscription!;
      expect(
        subscription.nodes.map((node) => node.id).toList(),
        ['lv-1', 'nl-1', 'us-1'],
      );

      final servers = services<ServerListController>();
      final chosen = await servers.selectSmartServerWithContext(
        subscription: subscription,
      );
      final result = servers.lastSmartResult;

      expect(chosen?.id, 'nl-1');
      expect(result?.fromProviderApi, isFalse);
      expect(result?.server.node.loadPercent, 10);

      final repeated = await servers.selectSmartServer(subscription);
      expect(repeated?.id, 'nl-1');
    },
  );
}
