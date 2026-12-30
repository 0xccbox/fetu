/// Живое переключение с закреплёнными выходами: основной сервер и закреплённый
/// независимы, смена правила пересобирает конфиг через reload (без разрыва),
/// пропавший сервер закрывает трафик до восстановления.
library;

import 'dart:convert';

import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/connection/models/pinned_exit.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_routing_builder.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/settings/models/strict_isolation_settings.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/services/isolation_policy_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';
import '../../../mocks/mock_vpn_method_channel.dart';

const _mainA = ServerNode(
  id: 'main-a',
  name: 'Main A',
  countryCode: 'NL',
  address: '198.51.100.1',
  protocol: ProtocolType.shadowsocks,
  config: {
    'server_port': 8388,
    'method': '2022-blake3-aes-256-gcm',
    'password': 'pw',
  },
);

const _mainB = ServerNode(
  id: 'main-b',
  name: 'Main B',
  countryCode: 'DE',
  address: '198.51.100.2',
  protocol: ProtocolType.shadowsocks,
  config: {
    'server_port': 8388,
    'method': '2022-blake3-aes-256-gcm',
    'password': 'pw',
  },
);

const _pinnedNode = ServerNode(
  id: 'pinned-us',
  name: 'Pinned US',
  countryCode: 'US',
  address: '203.0.113.20',
  protocol: ProtocolType.shadowsocks,
  config: {
    'server_port': 8388,
    'method': '2022-blake3-aes-256-gcm',
    'password': 'pw',
  },
);

const _pinnedOther = ServerNode(
  id: 'pinned-de',
  name: 'Pinned DE',
  countryCode: 'DE',
  address: '203.0.113.30',
  protocol: ProtocolType.shadowsocks,
  config: {
    'server_port': 8388,
    'method': '2022-blake3-aes-256-gcm',
    'password': 'pw',
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockVpnMethodChannel channel;
  late VpnConnectionService service;
  late SplitTunnelController split;
  late TestStorage storage;
  late List<PinnedExit> pinnedExits;
  late bool pinnedPresent;
  const strict = StrictIsolationSettings();

  Map<String, dynamic> config() =>
      jsonDecode(channel.currentConfig!) as Map<String, dynamic>;

  List<Map<String, dynamic>> outbounds() =>
      (config()['outbounds'] as List).cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> routeRules() =>
      ((config()['route'] as Map<String, dynamic>)['rules'] as List)
          .cast<Map<String, dynamic>>();

  bool hasPackage(Map<String, dynamic> rule, String name) {
    final raw = rule['package_name'];
    return raw is List && raw.contains(name);
  }

  Map<String, dynamic>? ruleFor(String name) {
    for (final rule in routeRules()) {
      if (hasPackage(rule, name)) return rule;
    }
    return null;
  }

  RoutingSnapshot snapshot() {
    final base = split.buildRoutingSnapshot();
    // Как реальный DI-резолвер: в снимок попадают только выходы, на которые
    // ссылаются включённые правила.
    final wanted = {
      for (final rule in split.rules)
        if (rule.enabled && rule.action == RuleAction.server)
          rule.exitServerId?.trim(),
    };
    return IsolationPolicyResolver.apply(
      base.copyWith(
        pinnedExits: pinnedPresent
            ? [
                for (final exit in pinnedExits)
                  if (wanted.contains(exit.serverId)) exit,
              ]
            : const [],
      ),
      strict,
    );
  }

  setUp(() async {
    SingBoxRoutingBuilder.isAndroidOverrideForTesting = true;
    channel = MockVpnMethodChannel();
    storage = TestStorage();
    pinnedExits = const [
      PinnedExit(serverId: 'pinned-us', node: _pinnedNode),
      PinnedExit(serverId: 'pinned-de', node: _pinnedOther),
    ];
    pinnedPresent = true;
    service = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
      routingSnapshotProvider: snapshot,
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

  test('смена основного сервера сохраняет закреплённый выход и его правило',
      () async {
    await split.setAppRule(
      'com.example.bank',
      RuleAction.server,
      exitServerId: 'pinned-us',
    );
    await service.connect(_mainA);
    await pumpEventQueue();

    expect(outbounds().map((o) => o['tag']), contains('proxy'));
    expect(
        ruleFor('com.example.bank')?['outbound'],
        'srv_pinned-us_'
        '${ExitOutboundTags.forServerId('pinned-us').split('_').last}');

    final reloadsBefore = channel.reloadCalls;
    await service.switchNode(_mainB, fallbackNodes: const [_mainB]);
    await pumpEventQueue();

    // Основной сменился, закреплённый остался тем же по id.
    expect(service.currentNode?.id, 'main-b');
    expect(channel.reloadCalls, reloadsBefore + 1);
    expect(
        ruleFor('com.example.bank')?['outbound'],
        'srv_pinned-us_'
        '${ExitOutboundTags.forServerId('pinned-us').split('_').last}');
    expect(
      outbounds()
          .any((o) => o['tag'] == ExitOutboundTags.forServerId('pinned-us')),
      isTrue,
    );
    expect(channel.disconnectCalls, 0);
  });

  test('смена закреплённого сервера перезагружает конфиг без разрыва',
      () async {
    await split.setAppRule(
      'com.example.bank',
      RuleAction.server,
      exitServerId: 'pinned-us',
    );
    await service.connect(_mainA);
    await pumpEventQueue();

    final reloadsBefore = channel.reloadCalls;
    final ok = await split.setAppRule(
      'com.example.bank',
      RuleAction.server,
      exitServerId: 'pinned-de',
    );
    expect(ok, isTrue);
    await pumpEventQueue();

    expect(channel.reloadCalls, reloadsBefore + 1);
    expect(channel.disconnectCalls, 0);
    expect(
      ruleFor('com.example.bank')?['outbound'],
      ExitOutboundTags.forServerId('pinned-de'),
    );
    expect(
      outbounds().any(
        (o) => o['tag'] == ExitOutboundTags.forServerId('pinned-de'),
      ),
      isTrue,
    );
    // Старый закреплённый выход больше не нужен в конфиге.
    expect(
      outbounds().any(
        (o) => o['tag'] == ExitOutboundTags.forServerId('pinned-us'),
      ),
      isFalse,
    );
  });

  test('возврат правила на «Через VPN» убирает закреплённый выход', () async {
    await split.setAppRule(
      'com.example.bank',
      RuleAction.server,
      exitServerId: 'pinned-us',
    );
    await service.connect(_mainA);
    await pumpEventQueue();
    expect(
      outbounds().any(
        (o) => o['tag'] == ExitOutboundTags.forServerId('pinned-us'),
      ),
      isTrue,
    );

    await split.setAppRule('com.example.bank', RuleAction.proxy);
    await pumpEventQueue();

    expect(ruleFor('com.example.bank')?['outbound'], 'proxy');
    expect(
      outbounds().any(
        (o) => o['tag'] == ExitOutboundTags.forServerId('pinned-us'),
      ),
      isFalse,
    );
  });

  test('пропавший сервер → reject на живом туннеле, возврат восстанавливает',
      () async {
    await split.setAppRule(
      'com.example.bank',
      RuleAction.server,
      exitServerId: 'pinned-us',
    );
    await service.connect(_mainA);
    await pumpEventQueue();
    expect(
      ruleFor('com.example.bank')?['outbound'],
      ExitOutboundTags.forServerId('pinned-us'),
    );

    // Подписка обновилась и узел пропал: снимок пересобирается без выхода.
    pinnedPresent = false;
    await service.applySplitRules();
    await pumpEventQueue();

    expect(ruleFor('com.example.bank')?['action'], 'reject');
    expect(ruleFor('com.example.bank')?.containsKey('outbound'), isFalse);
    expect(
      outbounds().any(
        (o) => o['tag'] == ExitOutboundTags.forServerId('pinned-us'),
      ),
      isFalse,
    );
    expect(service.currentState.isActive, isTrue, reason: 'туннель не рвём');
    expect(
      split.independentAppRuleFor('com.example.bank')?.exitServerId,
      'pinned-us',
      reason: 'привязка не стирается при пропаже сервера',
    );

    // Узел вернулся — при следующей пересборке правило снова действует.
    pinnedPresent = true;
    await service.applySplitRules();
    await pumpEventQueue();
    expect(
      ruleFor('com.example.bank')?['outbound'],
      ExitOutboundTags.forServerId('pinned-us'),
    );
  });

  test('подключение, когда закреплённого узла нет, сразу закрывает правило',
      () async {
    pinnedPresent = false;
    await split.setAppRule(
      'com.example.bank',
      RuleAction.server,
      exitServerId: 'pinned-us',
    );
    await service.connect(_mainA);
    await pumpEventQueue();

    expect(ruleFor('com.example.bank')?['action'], 'reject');
    expect(channel.disconnectCalls, 0);
    expect(service.currentState.isActive, isTrue);
  });

  test('смена правил на подключённом туннеле идёт только через reload',
      () async {
    await service.connect(_mainA);
    await pumpEventQueue();
    final disconnectsBefore = channel.disconnectCalls;

    await split.setAppRule(
      'com.example.bank',
      RuleAction.server,
      exitServerId: 'pinned-us',
    );
    await pumpEventQueue();

    expect(channel.disconnectCalls, disconnectsBefore);
    expect(service.currentState.isActive, isTrue);
    expect(ruleFor('com.example.bank')?['outbound'], isNotNull);
    // Персистенция правила: сервер хранится только id.
    final raw = await storage.read(key: SplitTunnelConstants.storageKey);
    expect(raw, contains('exit_server_id'));
    expect(raw, contains('pinned-us'));
  });
}
