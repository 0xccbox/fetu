/// Интеграция правил программ компьютера с единым ядром sing-box:
/// `process_name` и `process_path_regex` попадают в route и DNS, а правила
/// другой платформы (`package_name` на desktop и наоборот) отфильтровываются.
library;

import 'dart:convert';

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

const _steamPath = r'(?i)^C:\\Program Files (x86)\\Steam\\';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockVpnMethodChannel channel;
  late VpnConnectionService service;
  late SplitTunnelController split;
  late TestStorage storage;
  var strictIsolation = const StrictIsolationSettings();

  setUp(() async {
    SingBoxRoutingBuilder.isAndroidOverrideForTesting = false;
    SingBoxRoutingBuilder.isDesktopOverrideForTesting = true;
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
    await split.setRoutingMode(RoutingMode.smart);
  });

  tearDown(() {
    SingBoxRoutingBuilder.isAndroidOverrideForTesting = null;
    SingBoxRoutingBuilder.isDesktopOverrideForTesting = null;
    service.dispose();
    channel.dispose();
    split.dispose();
  });

  List<Map<String, dynamic>> routeRules() {
    final decoded = jsonDecode(channel.currentConfig!) as Map<String, dynamic>;
    final route = decoded['route'] as Map<String, dynamic>;
    return (route['rules'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  List<Map<String, dynamic>> dnsRules() {
    final decoded = jsonDecode(channel.currentConfig!) as Map<String, dynamic>;
    final dns = decoded['dns'] as Map<String, dynamic>;
    return (dns['rules'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
  }

  test('direct-правило Steam уходит в route и DNS с process_name и маской',
      () async {
    expect(
      await split.setDesktopAppRule(
        processNames: const ['steam.exe', 'steamwebhelper.exe'],
        action: RuleAction.direct,
        pathRegex: _steamPath,
      ),
      isTrue,
    );
    await service.connect(_node);
    await pumpEventQueue();

    final routes = routeRules();
    expect(
      routes.any(
        (r) =>
            r['outbound'] == 'direct' &&
            r['process_name'] is List &&
            (r['process_name'] as List).contains('steam.exe') &&
            (r['process_name'] as List).contains('steamwebhelper.exe'),
      ),
      isTrue,
    );
    expect(
      routes.any(
        (r) =>
            r['outbound'] == 'direct' &&
            r['process_path_regex'] is List &&
            (r['process_path_regex'] as List).contains(_steamPath),
      ),
      isTrue,
    );

    final dns = dnsRules();
    expect(
      dns.any(
        (r) =>
            r['server'] == 'bootstrap-dns' &&
            r['process_name'] is List &&
            (r['process_name'] as List).contains('steam.exe'),
      ),
      isTrue,
    );
    expect(
      dns.any(
        (r) =>
            r['server'] == 'bootstrap-dns' &&
            r['process_path_regex'] is List &&
            (r['process_path_regex'] as List).contains(_steamPath),
      ),
      isTrue,
    );
  });

  test('block-правило программы отклоняет и route, и DNS', () async {
    await split.setDesktopAppRule(
      processNames: const ['game.exe'],
      action: RuleAction.block,
    );
    await service.connect(_node);
    await pumpEventQueue();

    expect(
      routeRules().any(
        (r) =>
            r['action'] == 'reject' &&
            (r['process_name'] as List?)?.contains('game.exe') == true,
      ),
      isTrue,
    );
    expect(
      dnsRules().any(
        (r) =>
            r['rcode'] == 'NXDOMAIN' &&
            (r['process_name'] as List?)?.contains('game.exe') == true,
      ),
      isTrue,
    );
  });

  test('на desktop package_name отфильтрован, на Android — process_name',
      () async {
    await split.setAppRule('com.android.chrome', RuleAction.direct);
    await split.setDesktopAppRule(
      processNames: const ['steam.exe'],
      action: RuleAction.direct,
    );
    await service.connect(_node);
    await pumpEventQueue();

    expect(
      routeRules().any((r) => r.containsKey('package_name')),
      isFalse,
    );
    expect(
      routeRules().any((r) => r.containsKey('process_name')),
      isTrue,
    );

    SingBoxRoutingBuilder.isAndroidOverrideForTesting = true;
    SingBoxRoutingBuilder.isDesktopOverrideForTesting = false;
    await service.applySplitRules();
    await pumpEventQueue();

    expect(
      routeRules().any((r) => r.containsKey('process_name')),
      isFalse,
    );
    expect(
      routeRules().any((r) => r.containsKey('package_name')),
      isTrue,
    );
  });

  test('строгая изоляция убирает прямые правила программ', () async {
    await split.setDesktopAppRule(
      processNames: const ['steam.exe'],
      action: RuleAction.direct,
    );
    strictIsolation = const StrictIsolationSettings(enabled: true);
    await service.connect(_node);
    await pumpEventQueue();

    expect(
      routeRules().any((r) => r.containsKey('process_name')),
      isFalse,
    );
  });
}
