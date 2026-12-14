import 'package:fetu/core/di/modules/diagnostics_module.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';
import '../../../mocks/mock_vpn_method_channel.dart';

void main() {
  late MockVpnMethodChannel channel;
  late SettingsController settings;
  late SplitTunnelController splitTunnel;
  late ConnectionController connection;
  late VpnConnectionService vpnService;
  late SubscriptionController subscription;

  setUp(() async {
    await sl.reset();
    final storage = TestStorage();
    channel = MockVpnMethodChannel();
    vpnService = VpnConnectionService(
      mode: VpnServiceMode.mock,
      channel: channel,
    );
    connection = ConnectionController(vpnService);
    settings = SettingsController(service: SettingsService(storage: storage));
    await settings.initialize();
    splitTunnel = SplitTunnelController(storage: storage);
    await splitTunnel.initialize();
    subscription = SubscriptionController(storage: storage);

    sl
      ..registerSingleton<VpnConnectionService>(vpnService)
      ..registerSingleton<ConnectionController>(connection)
      ..registerSingleton<SettingsController>(settings)
      ..registerSingleton<SplitTunnelController>(splitTunnel)
      ..registerSingleton<SubscriptionController>(subscription);
  });

  tearDown(() async {
    connection.dispose();
    vpnService.dispose();
    splitTunnel.dispose();
    settings.dispose();
    subscription.dispose();
    channel.dispose();
    await sl.reset();
  });

  test(
      'buildDiagnosticSnapshot при строгой изоляции отражает Global и '
      'только активные block-правила', () async {
    await splitTunnel.setRoutingMode(RoutingMode.selective);
    await splitTunnel.addRule(
      type: RuleType.domainSuffix,
      pattern: 'example.com',
      action: RuleAction.direct,
    );
    await splitTunnel.addRule(
      type: RuleType.domainSuffix,
      pattern: 'ads.example.com',
      action: RuleAction.block,
    );
    await settings.setStrictIsolationEnabled(true);

    final snapshot = buildDiagnosticSnapshot();

    expect(snapshot.routingMode, RoutingMode.global);
    expect(snapshot.activeSplitRules, 1);
    expect(snapshot.totalSplitRules, 2);
  });

  test(
      'buildDiagnosticSnapshot без строгой изоляции сохраняет выбранный '
      'режим и все активные правила', () async {
    await splitTunnel.setRoutingMode(RoutingMode.selective);
    await splitTunnel.addRule(
      type: RuleType.domainSuffix,
      pattern: 'example.com',
      action: RuleAction.direct,
    );
    await splitTunnel.addRule(
      type: RuleType.domainSuffix,
      pattern: 'ads.example.com',
      action: RuleAction.block,
    );
    await settings.setStrictIsolationEnabled(false);

    final snapshot = buildDiagnosticSnapshot();

    expect(snapshot.routingMode, RoutingMode.selective);
    expect(snapshot.activeSplitRules, 2);
    expect(snapshot.totalSplitRules, 2);
  });
}
