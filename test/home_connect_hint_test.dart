import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/connection/widgets/home_tour_bubble.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/home_test_harness.dart';
import 'helpers/subscription_fixtures.dart';

const _stepServer =
    'Tap any server to turn the VPN on. Tap it again to turn it off.';
const _stepProtocol =
    'You can pick another protocol manually here when a server offers several.';
const _stepRefreshPrefix = 'to refresh';

Map<String, dynamic> _multiProtocolFixture() => minimalSubscription(
      nodes: [
        {...validNode(id: 'berlin'), 'name': 'Berlin', 'country': 'DE'},
        {...validNode(id: 'tokyo'), 'name': 'Tokyo', 'country': 'JP'},
      ],
    );

Map<String, dynamic> _singleProtocolFixture() => minimalSubscription(
      nodes: [
        {...udpOnlyNode(id: 'oslo'), 'name': 'Oslo', 'country': 'NO'},
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'тур проходит 3 шага (сервер → протокол → обновление) и сохраняется',
      (tester) async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    addTearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);
    await setUpHomeDependencies(showConnectHint: true);
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: _multiProtocolFixture(),
    );

    expect(find.text(_stepServer), findsOneWidget);
    expect(find.text('1 of 3'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text(_stepProtocol), findsOneWidget);
    expect(find.text('2 of 3'), findsOneWidget);

    // Тап по любому пустому месту переводит дальше.
    await tester.tapAt(const Offset(12, 12));
    await tester.pumpAndSettle();
    expect(find.textContaining(_stepRefreshPrefix), findsOneWidget);
    expect(find.text('3 of 3'), findsOneWidget);

    // Облачко не перекрывает верх списка и первую строку сервера на шаге жеста.
    final bubbleBottom = tester.getBottomLeft(find.byType(HomeTourBubble)).dy;
    final listTop = tester.getTopLeft(find.byType(CustomScrollView)).dy;
    expect(bubbleBottom, lessThan(listTop + 160));

    // Скролл / протяжка вниз на шаге 3 не должна закрывать подсказку.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 80));
    await tester.pumpAndSettle();
    expect(find.textContaining(_stepRefreshPrefix), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.textContaining(_stepRefreshPrefix), findsNothing);
    expect(GetIt.instance<SettingsController>().connectHintSeen, isTrue);
  });

  testWidgets('шаг протокола пропускается, если у серверов один протокол',
      (tester) async {
    await setUpHomeDependencies(showConnectHint: true);
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: _singleProtocolFixture(),
    );

    expect(find.text(_stepServer), findsOneWidget);
    expect(find.text('1 of 2'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text(_stepProtocol), findsNothing);
    expect(find.textContaining(_stepRefreshPrefix), findsOneWidget);
    expect(find.text('2 of 2'), findsOneWidget);
  });

  testWidgets('тап прямо по серверу на шаге 1 сразу подключает и двигает тур',
      (tester) async {
    await setUpHomeDependencies(showConnectHint: true);
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: _multiProtocolFixture(),
      service: session,
    );
    expect(find.text(_stepServer), findsOneWidget);

    await tester.tap(serverRow('Berlin').hitTestable());
    await settleConnection(tester);
    expect(find.text(_stepProtocol), findsOneWidget);

    await tester.runAsync(() => session.disconnect());
    await tester.pumpAndSettle();
  });
}
