import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/home_test_harness.dart';
import 'helpers/subscription_fixtures.dart';

const _hint = 'Tap a server to turn the VPN on. Tap it again to turn it off.';

Map<String, dynamic> _fixture() => minimalSubscription(
      nodes: [
        {...validNode(id: 'berlin'), 'name': 'Berlin', 'country': 'DE'},
        {...validNode(id: 'tokyo'), 'name': 'Tokyo', 'country': 'JP'},
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('подсказка «нажмите на сервер» закрывается кнопкой «Got it»', (
    tester,
  ) async {
    await setUpHomeDependencies(showConnectHint: true);
    await bootHome(tester, const Size(390, 820), subscription: _fixture());
    expect(find.text(_hint), findsOneWidget);
    final hintTop = tester.getTopLeft(find.text(_hint)).dy;
    final serverTop = tester.getTopLeft(serverRow('Berlin')).dy;
    expect(hintTop, lessThan(serverTop));

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.text(_hint), findsNothing);
    expect(GetIt.instance<SettingsController>().connectHintSeen, isTrue);
  });

  testWidgets('первое подключение гасит подсказку навсегда', (tester) async {
    await setUpHomeDependencies(showConnectHint: true);
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: _fixture(),
      service: session,
    );
    expect(find.text(_hint), findsOneWidget);

    await tester.tap(serverRow('Berlin').hitTestable());
    await settleConnection(tester);
    expect(find.text(_hint), findsNothing);
    expect(GetIt.instance<SettingsController>().connectHintSeen, isTrue);

    await tester.runAsync(() => session.disconnect());
    await tester.pumpAndSettle();
    // После отключения подсказка не возвращается.
    expect(find.text(_hint), findsNothing);
  });
}
