/// Интеграция app-правил Split Tunneling с единым ядром sing-box: правила «по
/// приложениям» должны попадать в JSON route.rules через reload и переживать
/// перезапуск приложения в хранилище.
library;

import 'dart:convert';

import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_routing_builder.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/settings/models/strict_isolation_settings.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/services/isolation_policy_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';
import '../../../mocks/mock_vpn_method_channel.dart';

const _node = ServerNode(
  id: 'a',
  name: 'A',
  countryCode: 'NL',
  address: 'edge.example.com',
  protocol: ProtocolType.anytls,
  config: {'port': 443, 'password': 'pw'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockVpnMethodChannel channel;
  late VpnConnectionService service;
  late SplitTunnelController split;
  late TestStorage storage;
  var strictIsolation = const StrictIsolationSettings();

  setUp(() async {
    SingBoxRoutingBuilder.isAndroidOverrideForTesting = true;
    channel = MockVpnMethodChannel();
    storage = TestStorage();
    strictIsolation = const StrictIsolationSettings();
    service = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
      routingSnapshotProvider: () => IsolationPolicyResolver.apply(
        split.buildRoutingSnapshot(),
        strictIsolation,
      ),
    );
    split = SplitTunnelController(
      storage: storage,
      onRulesChanged: () => service.applySplitRules(),
    );
    await split.initialize();
    await split.setRoutingMode(RoutingMode.global);
  });

  tearDown(() {
    SingBoxRoutingBuilder.isAndroidOverrideForTesting = null;
    service.dispose();
    channel.dispose();
    split.dispose();
  });

  List<Map<String, dynamic>> routeRules() {
    final decoded = jsonDecode(channel.currentConfig!) as Map<String, dynamic>;
    final route = decoded['route'] as Map<String, dynamic>;
    return (route['rules'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  test('Direct-правило приложения уходит в route.rules sing-box и сохраняется',
      () async {
    await service.connect(_node);
    await pumpEventQueue();
    expect(channel.reloadCalls, 0);

    final ok = await split.setAppRule('com.android.chrome', RuleAction.direct);
    expect(ok, isTrue);
    await pumpEventQueue();

    expect(channel.reloadCalls, 1);
    expect(
      routeRules().any(
        (rule) =>
            rule['outbound'] == 'direct' &&
            rule['package_name'] is List &&
            (rule['package_name'] as List).contains('com.android.chrome'),
      ),
      isTrue,
    );

    final persisted = await storage.read(key: SplitTunnelConstants.storageKey);
    expect(persisted, contains('com.android.chrome'));
  });

  test('Proxy-правило в selective попадает в route.rules sing-box с proxy',
      () async {
    await split.setRoutingMode(RoutingMode.selective);
    expect(
      await split.setAppRule('com.example.chat', RuleAction.proxy),
      isTrue,
    );

    await service.connect(_node);
    await pumpEventQueue();

    expect(
      routeRules().any(
        (rule) =>
            rule['outbound'] == 'proxy' &&
            rule['package_name'] is List &&
            (rule['package_name'] as List).contains('com.example.chat'),
      ),
      isTrue,
    );
  });

  test('строгая изоляция убирает прямые app-правила из route.rules', () async {
    expect(
      await split.setAppRule('com.android.chrome', RuleAction.direct),
      isTrue,
    );
    strictIsolation = const StrictIsolationSettings(enabled: true);

    await service.connect(_node);
    await pumpEventQueue();

    expect(
      routeRules().any(
        (rule) =>
            rule['package_name'] is List &&
            (rule['package_name'] as List).contains('com.android.chrome'),
      ),
      isFalse,
    );
  });

  test(
      'два разных браузера в режиме «Всё, кроме местного» разделяют route и DNS',
      () async {
    await split.setRoutingMode(RoutingMode.smart);
    await split.setAppRule('com.browser.direct', RuleAction.direct);
    await split.setAppRule('com.browser.vpn', RuleAction.proxy);

    await service.connect(_node);
    await pumpEventQueue();

    final decoded = jsonDecode(channel.currentConfig!) as Map<String, dynamic>;
    final routes = routeRules();
    final dns = decoded['dns'] as Map<String, dynamic>;
    final dnsRules =
        (dns['rules'] as List<dynamic>).cast<Map<String, dynamic>>();

    expect(
      routes.any(
        (r) =>
            r['outbound'] == 'direct' &&
            (r['package_name'] as List?)?.contains('com.browser.direct') ==
                true,
      ),
      isTrue,
    );
    expect(
      routes.any(
        (r) =>
            r['outbound'] == 'proxy' &&
            (r['package_name'] as List?)?.contains('com.browser.vpn') == true,
      ),
      isTrue,
    );
    expect(
      dnsRules.any(
        (r) =>
            r['server'] == 'bootstrap-dns' &&
            (r['package_name'] as List?)?.contains('com.browser.direct') ==
                true,
      ),
      isTrue,
    );
    expect(
      dnsRules.any(
        (r) =>
            (r['server'] == 'remote-dns' ||
                r['server'] == 'remote-dns-fallback') &&
            (r['package_name'] as List?)?.contains('com.browser.vpn') == true,
      ),
      isTrue,
    );
  });
}
