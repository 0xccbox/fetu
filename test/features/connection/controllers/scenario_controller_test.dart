import 'dart:convert';

import 'package:fetu/core/constants/settings_constants.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/home_selection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/controllers/scenario_controller.dart';
import 'package:fetu/features/connection/models/connection_scenario.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/models/smart_select_api.dart';
import 'package:fetu/features/servers/services/smart_select_api_client.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_setup.dart';

class _NoopVpnService extends VpnConnectionService {
  _NoopVpnService() : super(mode: VpnServiceMode.mock);

  bool failSplitRules = false;

  @override
  Future<void> connect(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) async {}

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> applyStrictIsolation({required bool enabled}) async {}

  @override
  Future<void> applySplitRules({bool forceReload = false}) async {
    if (failSplitRules) {
      throw StateError('split_rules_failed');
    }
  }
}

Map<String, dynamic> _twoNodeSubscription() => minimalSubscription(
      nodes: [
        {...validNode(id: 'nl-1'), 'name': 'Netherlands'},
        {...validNode(id: 'de-1'), 'name': 'Germany'},
      ],
    );

Map<String, dynamic> _smartSubscription() => {
      ...minimalSubscription(
        nodes: [
          {...validNode(id: 'nl-1'), 'name': 'Netherlands'},
          {...validNode(id: 'de-1'), 'name': 'Germany'},
        ],
      ),
      'branding': {
        'app_name': 'Fetu',
        'features': {
          'smart_selection': true,
          'smart_selection_url': 'https://api.example/smart',
        },
      },
    };

class _Harness {
  _Harness({
    required this.selection,
    required this.scenarios,
    required this.settings,
    required this.splitTunnel,
    required this.protocolPreferences,
    required this.subscription,
    required this.storage,
    required this.connection,
    required this.noopService,
  });

  final HomeSelectionController selection;
  final ScenarioController scenarios;
  final SettingsController settings;
  final SplitTunnelController splitTunnel;
  final NodeProtocolPreferenceController protocolPreferences;
  final SubscriptionController subscription;
  final KeyValueStorage storage;
  final ConnectionController connection;
  final _NoopVpnService? noopService;

  void failRoutingReload() => noopService?.failSplitRules = true;

  Future<void> dispose() async {
    scenarios.dispose();
    selection.dispose();
    await GetIt.instance.reset();
    connection.dispose();
  }
}

Future<_Harness> _buildHarness({
  Map<String, dynamic>? fixture,
  String? storedScenarios,
  SmartSelectApiHandler? smartSelectHandler,
  bool activeMock = false,
}) async {
  await setupTestDependencies(smartSelectHandler: smartSelectHandler);
  final services = GetIt.instance;
  final storage = services<KeyValueStorage>();
  if (storedScenarios != null) {
    await storage.write(
      key: SettingsConstants.connectionScenariosStorageKey,
      value: storedScenarios,
    );
  }
  final noopService = activeMock ? null : _NoopVpnService();
  final service =
      noopService ?? VpnConnectionService(mode: VpnServiceMode.mock);
  await services.unregister<VpnConnectionService>();
  services.registerSingleton<VpnConnectionService>(service);
  await services.unregister<ConnectionController>();
  final connection = ConnectionController(service);
  services.registerSingleton<ConnectionController>(connection);

  final subscription = services<SubscriptionController>();
  await subscription.addFromRaw(asJson(fixture ?? _twoNodeSubscription()));
  final protocolPreferences = services<NodeProtocolPreferenceController>();
  final selection = HomeSelectionController(
    providers: services<ProvidersController>(),
    servers: services<ServerListController>(),
    protocolPreferences: protocolPreferences,
    connection: connection,
  );
  final scenarios = ScenarioController(
    selection: selection,
    providers: services<ProvidersController>(),
    servers: services<ServerListController>(),
    settings: services<SettingsController>(),
    splitTunnel: services<SplitTunnelController>(),
    protocolPreferences: protocolPreferences,
    storage: storage,
  );
  await scenarios.initialize();
  return _Harness(
    selection: selection,
    scenarios: scenarios,
    settings: services<SettingsController>(),
    splitTunnel: services<SplitTunnelController>(),
    protocolPreferences: protocolPreferences,
    subscription: subscription,
    storage: storage,
    connection: connection,
    noopService: noopService,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('читает сохранённые свои сценарии и отбрасывает битые записи', () async {
    const valid = ConnectionScenario(
      id: 'custom:7',
      preset: ScenarioPreset.custom,
      customName: 'Работа',
      routingMode: RoutingMode.smart,
      strictIsolation: false,
      smartSelection: false,
    );
    final stored = jsonEncode([
      valid.toJson(),
      {'id': 'broken'},
      valid.toJson(),
      {...valid.toJson(), 'id': 'preset:home', 'preset': 'home'},
    ]);
    final h = await _buildHarness(storedScenarios: stored);
    addTearDown(h.dispose);

    expect(h.scenarios.customScenarios, [valid]);
    expect(h.scenarios.scenarios.length, 4);
    expect(h.scenarios.canSaveCustom, isTrue);
  });

  test(
      'сохраняет текущие настройки и сервер, переживает перезапуск и удаляется',
      () async {
    final h = await _buildHarness();
    addTearDown(h.dispose);
    final node = h.selection.nodes.last;
    final channel = node.channels.first.key;
    await h.splitTunnel.setRoutingMode(RoutingMode.selective);
    await h.settings.setStrictIsolationEnabled(true);
    await h.protocolPreferences.setChannelPreference(node.id, channel);
    h.selection.select(node);
    expect(h.selection.selection?.node.id, node.id);

    final saved = await h.scenarios.saveCurrent('  Работа  ');
    expect(saved, isNotNull);
    expect(saved!.customName, 'Работа');
    expect(saved.routingMode, RoutingMode.selective);
    expect(saved.strictIsolation, isTrue);
    expect(saved.smartSelection, isFalse);
    expect(saved.providerKey, h.subscription.storageKey);
    expect(saved.nodeId, node.id);
    expect(saved.nodeLabel, node.name);
    expect(saved.channelKey, channel);
    expect(h.scenarios.isActive(saved), isTrue);

    final raw = await h.storage.read(
      key: SettingsConstants.connectionScenariosStorageKey,
    );
    expect(raw, isNotNull);
    expect(
      ConnectionScenario.tryFromJson((jsonDecode(raw!) as List).single),
      saved,
    );

    final restored = ScenarioController(
      selection: h.selection,
      providers: GetIt.instance<ProvidersController>(),
      servers: GetIt.instance<ServerListController>(),
      settings: h.settings,
      splitTunnel: h.splitTunnel,
      protocolPreferences: h.protocolPreferences,
      storage: h.storage,
    );
    await restored.initialize();
    expect(restored.customScenarios, [saved]);
    restored.dispose();

    await h.scenarios.deleteCustom(saved.id);
    expect(h.scenarios.customScenarios, isEmpty);
    expect(
      await h.storage.read(
        key: SettingsConstants.connectionScenariosStorageKey,
      ),
      isNull,
    );
  });

  test('не сохраняет пустые, длинные названия и сверх лимита', () async {
    final h = await _buildHarness();
    addTearDown(h.dispose);

    expect(await h.scenarios.saveCurrent('   '), isNull);
    expect(
      await h.scenarios
          .saveCurrent('x' * (ConnectionScenario.maxNameLength + 1)),
      isNull,
    );
    for (var i = 0; i < ConnectionScenario.maxCustomCount; i++) {
      expect(await h.scenarios.saveCurrent('Сценарий $i'), isNotNull);
    }
    expect(h.scenarios.canSaveCustom, isFalse);
    expect(await h.scenarios.saveCurrent('Ещё один'), isNull);
    expect(
      h.scenarios.customScenarios,
      hasLength(ConnectionScenario.maxCustomCount),
    );
  });

  test(
      '«Максимальная защита» включает глобальный режим, полную защиту и коннект',
      () async {
    final h = await _buildHarness();
    addTearDown(h.dispose);
    expect(h.splitTunnel.mode, RoutingMode.smart);
    expect(h.settings.strictIsolationEnabled, isFalse);

    final result = await h.scenarios.apply(ConnectionScenario.maximum);

    expect(result.status, ScenarioApplyStatus.started);
    expect(result.settingsPartial, isFalse);
    expect(h.settings.strictIsolationEnabled, isTrue);
    expect(h.splitTunnel.mode, RoutingMode.global);
    expect(h.selection.selection?.node.id, 'nl-1');
    expect(h.scenarios.applyingId, isNull);
    expect(h.scenarios.isActive(ConnectionScenario.maximum), isTrue);
  });

  test('«Дом» возвращает умный режим и снимает полную защиту', () async {
    final h = await _buildHarness();
    addTearDown(h.dispose);
    await h.settings.setStrictIsolationEnabled(true);
    await h.splitTunnel.setRoutingMode(RoutingMode.global);

    final result = await h.scenarios.apply(ConnectionScenario.home);

    expect(result.status, ScenarioApplyStatus.started);
    expect(h.settings.strictIsolationEnabled, isFalse);
    expect(h.splitTunnel.mode, RoutingMode.smart);
    expect(h.selection.selection?.node.id, 'nl-1');
  });

  test('свой сценарий восстанавливает закреплённый сервер и канал', () async {
    final h = await _buildHarness();
    addTearDown(h.dispose);
    final first = h.selection.nodes.firstWhere((n) => n.id == 'nl-1');
    final second = h.selection.nodes.firstWhere((n) => n.id == 'de-1');
    final preferredChannel = second.channels.first.key;
    final otherChannel = second.channels.last.key;
    expect(otherChannel, isNot(preferredChannel));

    await h.protocolPreferences.setChannelPreference(
      second.id,
      preferredChannel,
    );
    h.selection.select(second);
    final saved = await h.scenarios.saveCurrent('Игры');
    expect(saved, isNotNull);

    await h.protocolPreferences.setChannelPreference(second.id, otherChannel);
    h.selection.select(first);
    expect(h.selection.selection?.node.id, 'nl-1');

    final result = await h.scenarios.apply(saved!);
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(result.status, ScenarioApplyStatus.started);
    expect(h.selection.selection?.node.id, 'de-1');
    expect(
      h.protocolPreferences.channelPreferenceFor(second.id),
      preferredChannel,
    );
  });

  test(
      'пропавший сервер своего сценария заменяется резервным с предупреждением',
      () async {
    final h = await _buildHarness();
    addTearDown(h.dispose);
    const lost = ConnectionScenario(
      id: 'custom:lost',
      preset: ScenarioPreset.custom,
      customName: 'Потерянный',
      routingMode: RoutingMode.smart,
      strictIsolation: false,
      smartSelection: false,
      providerKey: 'removed-provider',
      nodeId: 'gone',
    );

    final result = await h.scenarios.apply(lost);

    expect(result.status, ScenarioApplyStatus.startedWithFallback);
    expect(h.selection.selection?.node.id, 'nl-1');
  });

  test('без серверов сообщает, что подключаться не к чему', () async {
    await setupTestDependencies();
    final services = GetIt.instance;
    final service = _NoopVpnService();
    await services.unregister<VpnConnectionService>();
    services.registerSingleton<VpnConnectionService>(service);
    await services.unregister<ConnectionController>();
    final connection = ConnectionController(service);
    services.registerSingleton<ConnectionController>(connection);
    final storage = services<KeyValueStorage>();
    final protocolPreferences = services<NodeProtocolPreferenceController>();
    final selection = HomeSelectionController(
      providers: services<ProvidersController>(),
      servers: services<ServerListController>(),
      protocolPreferences: protocolPreferences,
      connection: connection,
    );
    final scenarios = ScenarioController(
      selection: selection,
      providers: services<ProvidersController>(),
      servers: services<ServerListController>(),
      settings: services<SettingsController>(),
      splitTunnel: services<SplitTunnelController>(),
      protocolPreferences: protocolPreferences,
      storage: storage,
    );
    addTearDown(() async {
      scenarios.dispose();
      selection.dispose();
      await services.reset();
      connection.dispose();
    });

    final result = await scenarios.apply(ConnectionScenario.maximum);

    expect(result.status, ScenarioApplyStatus.noServers);
    expect(services<SettingsController>().strictIsolationEnabled, isTrue);
    expect(services<SplitTunnelController>().mode, RoutingMode.global);
  });

  test('умный выбор из сценария запускает лучший сервер', () async {
    final h = await _buildHarness(
      fixture: _smartSubscription(),
      smartSelectHandler: (_) async => const SmartSelectApiResponse(
        serverId: 'de-1',
      ),
    );
    addTearDown(h.dispose);

    final result = await h.scenarios.apply(ConnectionScenario.home);
    expect(result.status, ScenarioApplyStatus.started);

    for (var i = 0; i < 60; i++) {
      if (h.selection.selection?.node.id == 'de-1') break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(h.selection.selection?.node.id, 'de-1');
    expect(h.selection.selection?.smart, isTrue);

    final saved = await h.scenarios.saveCurrent('Умный');
    expect(saved, isNotNull);
    expect(saved!.smartSelection, isTrue);
    expect(saved.nodeId, isNull);
    expect(saved.providerKey, h.subscription.storageKey);
  });

  test('ошибка сохранения или reload правил помечает применение частичным',
      () async {
    final h = await _buildHarness();
    addTearDown(h.dispose);
    h.failRoutingReload();

    final result = await h.scenarios.apply(ConnectionScenario.maximum);

    expect(result.status, ScenarioApplyStatus.started);
    expect(result.settingsPartial, isTrue);
    expect(h.splitTunnel.errorCode, isNotNull);
  });

  test('сценарий переключает канал уже подключённого сервера, включая Авто',
      () async {
    final h = await _buildHarness(activeMock: true);
    addTearDown(h.dispose);
    final node = h.selection.nodes.firstWhere((n) => n.id == 'nl-1');
    final channelA = node.channels.first;
    final channelB = node.channels.last;
    expect(channelA.key, isNot(channelB.key));

    h.selection.onServerTap(node);
    await Future<void>.delayed(const Duration(milliseconds: 2300));
    expect(h.connection.state, ConnectionState.connected);
    expect(h.connection.currentNode?.id, node.id);

    await h.selection.chooseProtocol(node, channelA);
    expect(h.protocolPreferences.channelPreferenceFor(node.id), channelA.key);
    final saved = await h.scenarios.saveCurrent('Игры');
    expect(saved!.channelKey, channelA.key);

    await h.selection.chooseProtocol(node, channelB);
    expect(h.protocolPreferences.channelPreferenceFor(node.id), channelB.key);

    final result = await h.scenarios.apply(saved);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(result.status, ScenarioApplyStatus.started);
    expect(h.protocolPreferences.channelPreferenceFor(node.id), channelA.key);
    expect(h.connection.currentNode?.effectiveChannelKey, channelA.key);

    await h.selection.chooseProtocol(node, null);
    expect(h.protocolPreferences.channelPreferenceFor(node.id), isNull);
    final savedAuto = await h.scenarios.saveCurrent('Авто');
    expect(savedAuto!.channelKey, isNull);
    await h.selection.chooseProtocol(node, channelB);
    final autoResult = await h.scenarios.apply(savedAuto);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(autoResult.status, ScenarioApplyStatus.started);
    expect(h.protocolPreferences.channelPreferenceFor(node.id), isNull);
  });
}
