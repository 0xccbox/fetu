/// Интеграция app-правил Split Tunneling с ядром shoes: правило «по
/// приложениям» должно дойти до туннеля как фильтр `VpnService.Builder`
/// (exclude/include) и пережить перезапуск приложения через хранилище.
library;

import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/models/tunnel_core.dart';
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

  /// Провайдер снимка как в продакшене (`ProviderRouting`): правила
  /// контроллера + политика строгой изоляции поверх них.
  setUp(() async {
    channel = MockVpnMethodChannel();
    storage = TestStorage();
    strictIsolation = const StrictIsolationSettings();
    service = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
      selectCore: () => TunnelCore.shoes,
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
    service.dispose();
    channel.dispose();
    split.dispose();
  });

  test(
      'Direct-правило приложения при живом shoes уходит exclude-фильтром в reload и сохраняется',
      () async {
    await service.connect(_node);
    await pumpEventQueue();

    expect(channel.currentCore, 'shoes');
    expect(channel.lastExcludePackages, isEmpty);
    expect(channel.reloadCalls, 0);

    final ok = await split.setAppRule('com.android.chrome', RuleAction.direct);
    expect(ok, isTrue);
    await pumpEventQueue();

    // YAML от app-правил не меняется, но reload обязан произойти и донести
    // фильтр до ОС (`VpnService.Builder.addDisallowedApplication`).
    expect(channel.reloadCalls, 1);
    expect(channel.lastExcludePackages, ['com.android.chrome']);
    expect(channel.lastIncludePackages, isEmpty);

    // Правило переживает перезапуск приложения.
    final persisted = await storage.read(key: SplitTunnelConstants.storageKey);
    expect(persisted, contains('com.android.chrome'));
  });

  test('Proxy-правило в selective становится единственным include-фильтром',
      () async {
    await split.setRoutingMode(RoutingMode.selective);
    expect(
      await split.setAppRule('com.example.chat', RuleAction.proxy),
      isTrue,
    );

    await service.connect(_node);
    await pumpEventQueue();

    expect(channel.lastIncludePackages, ['com.example.chat']);
    expect(channel.lastExcludePackages, isEmpty);
  });

  test(
      'Direct-правило в selective не создаёт фильтр (прямой — действие по умолчанию)',
      () async {
    await split.setRoutingMode(RoutingMode.selective);
    expect(
      await split.setAppRule('com.android.chrome', RuleAction.direct),
      isTrue,
    );

    await service.connect(_node);
    await pumpEventQueue();

    expect(channel.lastIncludePackages, isEmpty);
    expect(channel.lastExcludePackages, isEmpty);
  });

  test('строгая изоляция убирает прямые app-правила из фильтров', () async {
    expect(
      await split.setAppRule('com.android.chrome', RuleAction.direct),
      isTrue,
    );
    strictIsolation = const StrictIsolationSettings(enabled: true);

    await service.connect(_node);
    await pumpEventQueue();

    expect(channel.lastIncludePackages, isEmpty);
    expect(channel.lastExcludePackages, isEmpty);
  });
}
