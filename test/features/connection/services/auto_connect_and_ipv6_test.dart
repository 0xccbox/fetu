import 'dart:async';
import 'dart:convert';

import 'package:fetu/core/di/modules/auto_connect_coordinator.dart';
import 'package:fetu/core/di/modules/network_handover.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/services/network_probe_service.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/split_tunnel_error.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/subscription_auto_selection.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';
import '../../../mocks/mock_vpn_method_channel.dart';

class _DelayedReadStorage extends TestStorage {
  Completer<void>? gate;

  @override
  Future<String?> read({required String key}) async {
    final pending = gate;
    if (pending != null) await pending.future;
    return super.read(key: key);
  }
}

class _DelayedNativeChannel extends MockVpnMethodChannel {
  _DelayedNativeChannel(this._statusCompleter);

  final Completer<NativeVpnStatus> _statusCompleter;
  int connectCalls = 0;

  @override
  Future<NativeVpnStatus> getStatus() => _statusCompleter.future;

  @override
  Future<void> connect(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    connectCalls++;
    await super.connect(
      configJson,
      killSwitchEnabled: killSwitchEnabled,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sampleNode = ServerNode(
    id: 'n1',
    name: 'Node 1',
    countryCode: 'DE',
    address: '203.0.113.1',
    protocol: ProtocolType.hysteria2,
    config: {'port': 443, 'password': 'pw'},
  );

  group('IPv6 DNS strategy & TUN dual-stack', () {
    test('ipv6Enabled switches dns.strategy between ipv4_only and prefer_ipv4',
        () {
      final disabledCfg = jsonDecode(
        SingBoxConfigGenerator.generate(
          sampleNode,
          routing: const RoutingSnapshot(
            mode: RoutingMode.smart,
            bypassLocalNetwork: true,
            splitDnsEnabled: true,
            ipv6Enabled: false,
          ),
        ),
      ) as Map<String, dynamic>;
      final enabledCfg = jsonDecode(
        SingBoxConfigGenerator.generate(
          sampleNode,
          routing: const RoutingSnapshot(
            mode: RoutingMode.smart,
            bypassLocalNetwork: true,
            splitDnsEnabled: true,
            ipv6Enabled: true,
          ),
        ),
      ) as Map<String, dynamic>;

      expect((disabledCfg['dns'] as Map)['strategy'], 'ipv4_only');
      expect((enabledCfg['dns'] as Map)['strategy'], 'prefer_ipv4');

      // TUN ULA address always stays present so OS cannot bypass tunnel on IPv6.
      final tun = (disabledCfg['inbounds'] as List).first as Map;
      expect(tun['address'], contains('fdfe:dcba:9876::1/126'));
    });
  });

  group('SplitTunnelController per-app rules', () {
    test('setAppRule adds, updates, removes on null, and rejects invalid IDs',
        () async {
      final split = SplitTunnelController(storage: TestStorage());
      await split.initialize();

      expect(await split.setAppRule('invalid', RuleAction.direct), isFalse);
      expect(split.errorCode, SplitTunnelError.invalidPackage);

      expect(
        await split.setAppRule('com.sberbank.android', RuleAction.direct),
        isTrue,
      );
      expect(split.actionForApp('com.sberbank.android'), RuleAction.direct);
      expect(split.appRules, hasLength(1));

      expect(
        await split.setAppRule('com.sberbank.android', RuleAction.proxy),
        isTrue,
      );
      expect(split.actionForApp('com.sberbank.android'), RuleAction.proxy);
      expect(split.appRules, hasLength(1));

      expect(await split.setAppRule('com.sberbank.android', null), isTrue);
      expect(split.actionForApp('com.sberbank.android'), isNull);
      expect(split.appRules, isEmpty);
    });
  });

  group('NetworkRoamingController custom MTU & AutoConnectCoordinator', () {
    Future<
        ({
          ConnectionController connection,
          NetworkRoamingController roaming,
          SettingsController settings,
          AutoConnectCoordinator coordinator,
          SubscriptionController subscriptionController,
          ServerListController servers,
        })> buildHarness({
      bool autoLaunch = false,
      bool autoUntrustedWifi = false,
      List<Map<String, dynamic>>? nodes,
    }) async {
      final fixture = minimalSubscription(nodes: nodes);
      final storage = TestStorage();
      final settings = SettingsController(
        service: SettingsService(storage: storage),
      );
      await settings.initialize();
      await settings.setAutoConnectOnLaunch(autoLaunch);
      await settings.setAutoConnectUntrustedWifi(autoUntrustedWifi);

      final vpnService = VpnConnectionService(mode: VpnServiceMode.mock);
      final connection = ConnectionController(vpnService);

      final probe = NetworkProbeService();
      final memory =
          NetworkProfileMemory(storage: storage, probeService: probe);
      final roaming = NetworkRoamingController(memory: memory);
      await roaming.initialize();

      final subCtrl = SubscriptionController(
        storage: storage,
        fetcher: (_) async => asJson(fixture),
      );
      await subCtrl.addFromRaw(asJson(fixture));
      final sub = subCtrl.subscription!;
      final providers = ProvidersController(
        primary: subCtrl,
        storage: storage,
        createExtra: (_) => subCtrl,
      );
      final ping = PingService(
        tcpProbe: (_, __, ___) async => const Duration(milliseconds: 25),
      );
      final servers = ServerListController(
        pingService: ping,
        scorer: SmartNodeScorer(pingService: ping, networkMemory: memory),
        networkMemory: memory,
        roamingController: roaming,
        subscriptionProvider: () => sub,
      )..syncWithSubscription(sub);
      final prefs = NodeProtocolPreferenceController(storage: storage);

      final coordinator = AutoConnectCoordinator(
        connection: connection,
        providers: providers,
        servers: servers,
        protocolPreferences: prefs,
        roaming: roaming,
        settings: settings,
      );

      addTearDown(() {
        connection.dispose();
        vpnService.dispose();
        servers.dispose();
        roaming.dispose();
        settings.dispose();
      });

      return (
        connection: connection,
        roaming: roaming,
        settings: settings,
        coordinator: coordinator,
        subscriptionController: subCtrl,
        servers: servers,
      );
    }

    test('MTU подбирается автоматически по типу сети', () async {
      final h = await buildHarness();
      final wifi = NetworkSnapshot(
        kind: NetworkKind.wifi,
        fingerprint: 'wifi:cafe',
        ssid: 'Cafe',
        suggestedMtu: 1400,
        timestamp: DateTime.now(),
      );
      await h.roaming.updateSnapshot(wifi);
      expect(h.roaming.effectiveCurrentMtu, 1400);
      expect(h.roaming.isSmartRoamingEnabled, isTrue);
      expect(h.roaming.forceCellularStealth, isTrue);
    });

    test('auto-connect at launch connects once when enabled', () async {
      final h = await buildHarness(autoLaunch: true);
      await h.coordinator.runOnLaunchIfNeeded();
      expect(h.connection.state, vpn.ConnectionState.connected);

      await h.connection.disconnect();
      // Повторный вызов runOnLaunchIfNeeded не переподключает повторно.
      await h.coordinator.runOnLaunchIfNeeded();
      expect(h.connection.state, vpn.ConnectionState.disconnected);
    });

    test('auto-connect пропускает module-only узел и подключает обычный',
        () async {
      final h = await buildHarness(
        autoLaunch: true,
        nodes: [
          {
            'id': 'module-only',
            'name': 'OlcRTC only',
            'country': 'NL',
            'domains': [
              {
                'address': 'module.example',
                'priority': 1,
                'type': 'domain',
                'status': 'active',
              },
            ],
            'protocols': [
              {
                'type': 'olcrtc',
                'port': 0,
                'priority': 1,
                'credentials': {
                  'provider': 'jitsi',
                  'room_id': 'room',
                  'key':
                      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
                },
              },
            ],
          },
          {
            ...udpOnlyNode(id: 'ordinary'),
            'country': 'NL',
            'domains': [
              {
                'address': 'ordinary.example',
                'priority': 1,
                'type': 'domain',
                'status': 'active',
              },
            ],
          },
        ],
      );

      final sub = h.subscriptionController.subscription!;
      expect(sub.nodes, hasLength(2));
      expect(h.servers.defaultNode(sub)?.id, 'module-only');
      expect(h.servers.defaultNode(sub)?.autoSelectableProtocolTypes, isEmpty);
      await h.coordinator.runOnLaunchIfNeeded();

      expect(h.connection.state, vpn.ConnectionState.connected);
      expect(h.connection.currentNode?.id, 'ordinary');
    });

    test('auto-connect skips trusted Wi-Fi and triggers on untrusted Wi-Fi',
        () async {
      final h = await buildHarness(autoUntrustedWifi: true);
      final homeWifi = NetworkSnapshot(
        kind: NetworkKind.wifi,
        fingerprint: 'wifi:home',
        ssid: 'Home',
        timestamp: DateTime.now(),
      );
      await h.roaming.setTrusted('wifi:home', true);

      await h.coordinator.onUntrustedWifiDetected(homeWifi);
      expect(h.connection.state, vpn.ConnectionState.disconnected);

      final cafeWifi = NetworkSnapshot(
        kind: NetworkKind.wifi,
        fingerprint: 'wifi:cafe',
        ssid: 'Cafe',
        timestamp: DateTime.now(),
      );
      await h.coordinator.onUntrustedWifiDetected(cafeWifi);
      expect(h.connection.state, vpn.ConnectionState.connected);
    });

    test('MTU validation и авто-смена MTU при переходе на другую сеть',
        () async {
      await sl.reset(dispose: true);
      addTearDown(() => sl.reset(dispose: true));

      final h = await buildHarness();
      expect(NetworkProfile.normalizeMtu(0), isNull);
      expect(NetworkProfile.normalizeMtu(576), isNull);
      expect(NetworkProfile.normalizeMtu(9500), isNull);
      expect(NetworkProfile.normalizeMtu(1280), 1280);

      final service = VpnConnectionService(mode: VpnServiceMode.mock);
      sl.registerSingleton<NetworkRoamingController>(h.roaming);
      sl.registerSingleton<VpnConnectionService>(service);

      await handleNetworkHandover(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:cafe',
          ssid: 'Cafe',
          suggestedMtu: 1280,
          timestamp: DateTime.now(),
        ),
      );
      expect(service.currentTunMtu, 1280);

      // На другой сети старый MTU не прилипает — берётся её авто-значение.
      await handleNetworkHandover(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:other',
          ssid: 'Other',
          suggestedMtu: 1500,
          timestamp: DateTime.now(),
        ),
      );
      expect(service.currentTunMtu, 1500);
      service.dispose();
    });

    test(
        'AutoConnectCoordinator awaits native initial sync and skips live tunnel',
        () async {
      final storage = TestStorage();
      final settings = SettingsController(
        service: SettingsService(storage: storage),
      );
      await settings.initialize();
      await settings.setAutoConnectOnLaunch(true);

      final statusCompleter = Completer<NativeVpnStatus>();
      final channel = _DelayedNativeChannel(statusCompleter);
      final vpnService = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
      );
      final connection = ConnectionController(vpnService);

      final subCtrl = SubscriptionController(
        storage: storage,
        fetcher: (_) async => asJson(minimalSubscription()),
      );
      await subCtrl.addFromRaw(asJson(minimalSubscription()));
      final sub = subCtrl.subscription!;
      final providers = ProvidersController(
        primary: subCtrl,
        storage: storage,
        createExtra: (_) => subCtrl,
      );
      final ping = PingService(
        tcpProbe: (_, __, ___) async => const Duration(milliseconds: 25),
      );
      final memory = NetworkProfileMemory(storage: storage);
      final roaming = NetworkRoamingController(memory: memory);
      final servers = ServerListController(
        pingService: ping,
        scorer: SmartNodeScorer(pingService: ping, networkMemory: memory),
        networkMemory: memory,
        roamingController: roaming,
        subscriptionProvider: () => sub,
      )..syncWithSubscription(sub);
      final prefs = NodeProtocolPreferenceController(storage: storage);
      final coordinator = AutoConnectCoordinator(
        connection: connection,
        providers: providers,
        servers: servers,
        protocolPreferences: prefs,
        roaming: roaming,
        settings: settings,
      );

      addTearDown(() {
        connection.dispose();
        vpnService.dispose();
        servers.dispose();
        roaming.dispose();
        settings.dispose();
        subCtrl.dispose();
        providers.dispose();
      });

      final future = coordinator.runOnLaunchIfNeeded();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(channel.connectCalls, 0);

      statusCompleter.complete(NativeVpnStatus.connected);
      await future;

      expect(channel.connectCalls, 0);
      expect(connection.state, vpn.ConnectionState.connected);
    });

    test('auto-connect ждёт фоновую загрузку сохранённой подписки', () async {
      final storage = _DelayedReadStorage();
      final settings = SettingsController(
        service: SettingsService(storage: storage),
      );
      await settings.initialize();
      await settings.setAutoConnectOnLaunch(true);

      final seed = SubscriptionController(
        storage: storage,
        fetcher: (_) async => asJson(minimalSubscription()),
      );
      await seed.addFromRaw(asJson(minimalSubscription()));
      seed.dispose();

      final vpnService = VpnConnectionService(mode: VpnServiceMode.mock);
      final connection = ConnectionController(vpnService);
      final subCtrl = SubscriptionController(
        storage: storage,
        fetcher: (_) async => asJson(minimalSubscription()),
      );
      final providers = ProvidersController(
        primary: subCtrl,
        storage: storage,
        createExtra: (_) => SubscriptionController(storage: storage),
      );
      final ping = PingService(
        tcpProbe: (_, __, ___) async => const Duration(milliseconds: 25),
      );
      final memory = NetworkProfileMemory(storage: storage);
      final roaming = NetworkRoamingController(memory: memory);
      final servers = ServerListController(
        pingService: ping,
        scorer: SmartNodeScorer(pingService: ping, networkMemory: memory),
        networkMemory: memory,
        roamingController: roaming,
        subscriptionProvider: () => subCtrl.subscription,
      );
      final prefs = NodeProtocolPreferenceController(storage: storage);
      final coordinator = AutoConnectCoordinator(
        connection: connection,
        providers: providers,
        servers: servers,
        protocolPreferences: prefs,
        roaming: roaming,
        settings: settings,
      );

      addTearDown(() {
        connection.dispose();
        vpnService.dispose();
        servers.dispose();
        roaming.dispose();
        settings.dispose();
        subCtrl.dispose();
        providers.dispose();
      });

      storage.gate = Completer<void>();
      final loading = Future.wait<void>([
        subCtrl.initialize(),
        providers.initialize(),
      ]);
      final future = coordinator.runOnLaunchIfNeeded();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(connection.state, vpn.ConnectionState.disconnected);

      storage.gate!.complete();
      await loading;
      await future;
      expect(connection.state, vpn.ConnectionState.connected);
    });

    test('живой хэндовер не меняет MTU ради дефолтного suggestedMtu сети',
        () async {
      await sl.reset(dispose: true);
      addTearDown(() => sl.reset(dispose: true));

      final h = await buildHarness();
      final service = VpnConnectionService(
        mode: VpnServiceMode.mock,
        latencyFirstDelay: const Duration(hours: 1),
      );
      service.setTunMtu(1500);
      await service.connect(
        const ServerNode(
          id: 'n1',
          name: 'Node',
          countryCode: 'DE',
          address: '198.51.100.1',
          protocol: ProtocolType.vlessReality,
          config: {
            'port': 443,
            'uuid': '00000000-0000-0000-0000-000000000001',
          },
        ),
      );
      sl.registerSingleton<NetworkRoamingController>(h.roaming);
      sl.registerSingleton<VpnConnectionService>(service);
      addTearDown(service.dispose);

      await handleNetworkHandover(
        NetworkSnapshot(
          kind: NetworkKind.cellular,
          fingerprint: 'phys:lte_1',
          suggestedMtu: 1360,
          timestamp: DateTime.now(),
        ),
      );

      expect(service.currentTunMtu, 1500);
    });
  });
}
