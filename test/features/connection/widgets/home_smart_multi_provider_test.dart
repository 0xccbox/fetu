import 'dart:async';

import 'package:fetu/core/di/sl.dart';
import 'package:fetu/features/connection/widgets/smart_selection_button.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/home_test_harness.dart';
import '../../../helpers/subscription_fixtures.dart';

Map<String, dynamic> _providerFixture({
  required String name,
  required String id,
  required String host,
}) =>
    {
      ...minimalSubscription(
        nodes: [
          {
            ...validNode(id: id),
            'name': 'Berlin',
            'country': 'DE',
            'domains': [
              {
                'address': host,
                'priority': 1,
                'type': 'domain',
                'status': 'active',
              },
            ],
          },
        ],
      ),
      'name': name,
      'features': {
        'smart_selection': {'enabled': true},
      },
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('isMeasuringFor истинен только для подписки, которая сейчас меряется',
      () async {
    final gate = Completer<Duration?>();
    final ping = PingService(
      tcpProbe: (host, port, timeout) => gate.future,
    );
    final subA = Subscription.fromJson(
      _providerFixture(name: 'Alpha', id: 'a1', host: 'a.example'),
    );
    final subB = Subscription.fromJson(
      _providerFixture(name: 'Beta', id: 'b1', host: 'b.example'),
    );
    final controller = ServerListController(
      pingService: ping,
      scorer: SmartNodeScorer(pingService: ping),
      subscriptionProvider: () => subA,
      allSubscriptionsProvider: () => [subA, subB],
    );
    addTearDown(controller.dispose);

    final pending = controller.selectSmartServerWithContext(subscription: subB);
    expect(controller.isMeasuring, isTrue);
    expect(controller.isMeasuringFor(subB), isTrue);
    expect(controller.isMeasuringFor(subA), isFalse);

    gate.complete(const Duration(milliseconds: 20));
    await pending;
    expect(controller.isMeasuring, isFalse);
    expect(controller.isMeasuringFor(subB), isFalse);
    expect(controller.isMeasuringFor(subA), isFalse);
  });

  testWidgets(
      'Умный выбор сервера показывает загрузку только у нажатого провайдера',
      (tester) async {
    final gate = Completer<Duration?>();
    final secondFixture = _providerFixture(
      name: 'Garazhio',
      id: 'gar-1',
      host: 'gar.example',
    );
    await setUpHomeDependencies(
      tcpProbe: (host, port, timeout) => gate.future,
      fetcher: (_) async => asJson(secondFixture),
    );
    await bootHome(
      tester,
      const Size(390, 960),
      locale: const Locale('ru'),
      subscription: _providerFixture(
        name: 'Hisn Shield',
        id: 'hisn-1',
        host: 'hisn.example',
      ),
    );
    await tester.runAsync(() async {
      final err = await sl<ProvidersController>()
          .addFromUrl('https://garazhio.example/sub');
      expect(err, isNull);
    });
    await tester.pumpAndSettle();

    final buttons = find.byType(SmartSelectionButton);
    expect(buttons, findsNWidgets(2));

    await tester.tap(buttons.at(1));
    await tester.pump();
    await tester.pump();

    final first = tester.widget<SmartSelectionButton>(buttons.at(0));
    final second = tester.widget<SmartSelectionButton>(buttons.at(1));
    expect(first.isLoading, isFalse);
    expect(first.isConnecting, isFalse);
    expect(second.isLoading, isTrue);
    expect(find.text('Подбираем лучший сервер…'), findsOneWidget);

    gate.complete(const Duration(milliseconds: 25));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(
      tester.widget<SmartSelectionButton>(buttons.at(0)).isLoading,
      isFalse,
    );
    expect(
      tester.widget<SmartSelectionButton>(buttons.at(1)).isLoading,
      isFalse,
    );
  });
}
