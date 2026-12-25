import 'dart:async';

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/protection_route_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/screens/protection_route_screen.dart';
import 'package:fetu/features/connection/services/exit_ip_probe.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/connection/widgets/home_app_bar.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

const _node = ServerNode(
  id: 'nl-1',
  name: 'Netherlands',
  countryCode: 'NL',
  address: '198.51.100.10',
  protocol: ProtocolType.hysteria2,
  channelKey: 'hysteria2',
  config: {'port': 443, 'password': 'pw'},
);

Widget _host({
  required ConnectionController connection,
  required ProtectionRouteController route,
  SplitTunnelController? split,
  SettingsController? settings,
  Widget home = const ProtectionRouteScreen(),
}) =>
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ConnectionController>.value(value: connection),
        ChangeNotifierProvider<ProtectionRouteController>.value(value: route),
        if (split != null)
          ChangeNotifierProvider<SplitTunnelController>.value(value: split),
        if (settings != null)
          ChangeNotifierProvider<SettingsController>.value(value: settings),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: darkTheme,
        home: home,
      ),
    );

void _setView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(430, 1800);
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _connect(
  WidgetTester tester,
  ConnectionController connection,
) async {
  unawaited(connection.connect(_node));
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
  expect(connection.state, vpn.ConnectionState.connected);
}

Future<void> _finish(
  WidgetTester tester,
  VpnConnectionService service,
  ConnectionController connection,
  ProtectionRouteController route,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  if (connection.state.isActive || connection.state.isTransitioning) {
    await tester.runAsync(service.disconnect);
  }
  connection.dispose();
  route.dispose();
}

void main() {
  testWidgets(
      'без подключения показывает спокойный маршрут и не зондирует сеть',
      (tester) async {
    _setView(tester);
    var probes = 0;
    final service = VpnConnectionService(mode: VpnServiceMode.mock);
    final connection = ConnectionController(service);
    final route = ProtectionRouteController(
      exitProbe: ExitIpProbe(
        traceFetcher: (_, __) async {
          probes++;
          return 'ip=203.0.113.42\nloc=NL\n';
        },
      ),
    );

    await tester.pumpWidget(_host(connection: connection, route: route));
    await tester.pumpAndSettle();

    expect(find.text('Protection route'), findsOneWidget);
    expect(find.text('Not protected'), findsOneWidget);
    expect(find.text('Tunnel is off'), findsOneWidget);
    expect(find.text('No server selected'), findsNWidgets(2));
    expect(find.text('Choose a server'), findsOneWidget);
    expect(find.text('Who sees what'), findsOneWidget);
    expect(probes, 0);

    await _finish(tester, service, connection, route);
  });

  testWidgets(
      'при подключении показывает путь, проверяет выход и даёт повторить',
      (tester) async {
    _setView(tester);
    var probes = 0;
    final service = VpnConnectionService(mode: VpnServiceMode.mock);
    final connection = ConnectionController(service);
    final route = ProtectionRouteController(
      exitProbe: ExitIpProbe(
        traceFetcher: (_, __) async {
          probes++;
          return probes == 1
              ? 'ip=203.0.113.42\nloc=NL\n'
              : 'ip=198.51.100.77\nloc=DE\n';
        },
      ),
    );

    await tester.pumpWidget(_host(connection: connection, route: route));
    await tester.pumpAndSettle();
    await _connect(tester, connection);

    expect(find.text('Protected'), findsOneWidget);
    expect(find.text('Traffic is encrypted'), findsOneWidget);
    expect(find.text('Netherlands'), findsWidgets);
    expect(find.text('203.0.113.42'), findsOneWidget);
    expect(find.text('Exit IP'), findsOneWidget);
    expect(find.text('Check again'), findsOneWidget);
    expect(find.textContaining('Checked at'), findsOneWidget);
    expect(probes, 1);

    // Секундные тики метрик не запускают повторный зонд.
    await tester.pump(const Duration(seconds: 1));
    expect(probes, 1);

    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();
    expect(probes, 2);
    expect(find.text('198.51.100.77'), findsOneWidget);
    expect(find.text('203.0.113.42'), findsNothing);

    await _finish(tester, service, connection, route);
  });

  testWidgets('ошибка проверки выхода показывает статус и позволяет повторить',
      (tester) async {
    _setView(tester);
    var probes = 0;
    final service = VpnConnectionService(mode: VpnServiceMode.mock);
    final connection = ConnectionController(service);
    final route = ProtectionRouteController(
      exitProbe: ExitIpProbe(
        traceFetcher: (_, __) async {
          probes++;
          if (probes <= 2) return null;
          return 'ip=203.0.113.88\nloc=DE\n';
        },
      ),
    );

    await tester.pumpWidget(_host(connection: connection, route: route));
    await tester.pumpAndSettle();
    await _connect(tester, connection);

    expect(find.text('Could not check'), findsOneWidget);
    expect(find.text('Check exit'), findsOneWidget);
    expect(find.textContaining('Checked at'), findsNothing);

    await tester.tap(find.text('Check exit'));
    await tester.pumpAndSettle();
    expect(probes, greaterThan(2));
    expect(find.text('203.0.113.88'), findsOneWidget);
    expect(find.text('Could not check'), findsNothing);
    expect(find.text('Check again'), findsOneWidget);

    await _finish(tester, service, connection, route);
  });

  testWidgets('меню щита открывает экран маршрута защиты без иконки в шапке',
      (tester) async {
    _setView(tester);
    final service = VpnConnectionService(mode: VpnServiceMode.mock);
    final connection = ConnectionController(service);
    final route = ProtectionRouteController(
      exitProbe: ExitIpProbe(traceFetcher: (_, __) async => null),
    );
    final settings = (await tester.runAsync(() async {
      final controller = SettingsController(
        service: SettingsService(storage: TestStorage()),
      );
      await controller.initialize();
      return controller;
    }))!;

    await tester.pumpWidget(
      _host(
        connection: connection,
        route: route,
        settings: settings,
        home: const Scaffold(appBar: HomeAppBar()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.route_rounded), findsNothing);
    await tester.tap(find.byTooltip('Protection & privacy'));
    await tester.pumpAndSettle();

    final tile = find.widgetWithText(PopoverTile, 'Protection route');
    expect(tile, findsOneWidget);
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(find.byType(ProtectionRouteScreen), findsOneWidget);
    expect(find.text('Protection route'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
    await _finish(tester, service, connection, route);
  });

  testWidgets('раздельный режим не зондирует выход и уточняет обещания',
      (tester) async {
    _setView(tester);
    var probes = 0;
    final service = VpnConnectionService(mode: VpnServiceMode.mock);
    final connection = ConnectionController(service);
    final route = ProtectionRouteController(
      exitProbe: ExitIpProbe(
        traceFetcher: (_, __) async {
          probes++;
          return 'ip=203.0.113.42\nloc=NL\n';
        },
      ),
    );
    final split = (await tester.runAsync(() async {
      final controller = SplitTunnelController(storage: TestStorage());
      await controller.initialize();
      await controller.setRoutingMode(RoutingMode.selective);
      return controller;
    }))!;

    await tester.pumpWidget(
      _host(connection: connection, route: route, split: split),
    );
    await tester.pumpAndSettle();
    await _connect(tester, connection);

    expect(probes, 0);
    expect(find.text('Exit IP'), findsNothing);
    expect(find.text('203.0.113.42'), findsNothing);
    expect(find.text('Check exit'), findsNothing);
    expect(find.text('VPN traffic is protected'), findsOneWidget);
    expect(
      find.text('Sites routed through the VPN see this address and country.'),
      findsOneWidget,
    );
    expect(find.textContaining('Exit IP check is available'), findsOneWidget);
    expect(find.text('Route: Selected'), findsOneWidget);

    await _finish(tester, service, connection, route);
    split.dispose();
  });

  testWidgets('полная защита показывает фактический режим «Всё через VPN»',
      (tester) async {
    _setView(tester);
    var probes = 0;
    final service = VpnConnectionService(mode: VpnServiceMode.mock);
    final connection = ConnectionController(service);
    final route = ProtectionRouteController(
      exitProbe: ExitIpProbe(
        traceFetcher: (_, __) async {
          probes++;
          return 'ip=203.0.113.42\nloc=NL\n';
        },
      ),
    );
    final env = (await tester.runAsync(() async {
      final storage = TestStorage();
      final split = SplitTunnelController(storage: storage);
      await split.initialize();
      await split.setRoutingMode(RoutingMode.selective);
      final settings = SettingsController(
        service: SettingsService(storage: storage),
      );
      await settings.initialize();
      await settings.setStrictIsolationEnabled(true);
      return (split: split, settings: settings);
    }))!;

    await tester.pumpWidget(
      _host(
        connection: connection,
        route: route,
        split: env.split,
        settings: env.settings,
      ),
    );
    await tester.pumpAndSettle();
    await _connect(tester, connection);

    expect(probes, 1);
    expect(find.text('Route: All'), findsOneWidget);
    expect(find.text('Your IP is hidden'), findsOneWidget);
    expect(find.text('203.0.113.42'), findsOneWidget);
    expect(find.text('Check again'), findsOneWidget);

    await _finish(tester, service, connection, route);
    env.split.dispose();
    env.settings.dispose();
  });

  testWidgets(
      'прямое правило для адреса зонда в глобальном режиме отключает проверку',
      (tester) async {
    _setView(tester);
    var probes = 0;
    final service = VpnConnectionService(mode: VpnServiceMode.mock);
    final connection = ConnectionController(service);
    final route = ProtectionRouteController(
      exitProbe: ExitIpProbe(
        traceFetcher: (_, __) async {
          probes++;
          return 'ip=203.0.113.42\nloc=NL\n';
        },
      ),
    );
    final split = (await tester.runAsync(() async {
      final controller = SplitTunnelController(storage: TestStorage());
      await controller.initialize();
      await controller.setRoutingMode(RoutingMode.global);
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'cloudflare-dns.com',
        action: RuleAction.direct,
      );
      return controller;
    }))!;

    await tester.pumpWidget(
      _host(connection: connection, route: route, split: split),
    );
    await tester.pumpAndSettle();
    await _connect(tester, connection);

    expect(probes, 0);
    expect(find.text('Exit IP'), findsNothing);
    expect(find.text('203.0.113.42'), findsNothing);
    expect(find.textContaining('Exit IP check is available'), findsOneWidget);
    expect(find.text('VPN traffic is protected'), findsOneWidget);

    await _finish(tester, service, connection, route);
    split.dispose();
  });
}
