import 'dart:convert';

import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/home_selection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/models/smart_select_api.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/servers/services/smart_select_api_client.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';

void main() {
  group('Универсальный умный выбор и синхронизация с бэкендом', () {
    test('читает корневой features.smart_selection с url, timeout и cache_ttl',
        () {
      final sub = Subscription.fromJson({
        ...minimalSubscription(nodes: [validNode(id: 'n1')]),
        'features': const {
          'smart_selection': {
            'enabled': true,
            'url': 'https://balancer.example/v1/pick',
            'timeout_ms': 2500,
            'cache_ttl_sec': 30,
            'hide_node_ids': ['auto'],
          },
        },
      });

      expect(sub.isSmartSelectionEnabled, isTrue);
      expect(sub.smartSelectionUrl, 'https://balancer.example/v1/pick');
      expect(sub.smartSelectionTimeout, const Duration(milliseconds: 2500));
      expect(sub.smartSelectionCacheTtl, const Duration(seconds: 30));
      expect(sub.smartSelection?.hideNodeIds, ['auto']);
    });

    test('не залипает на ближайшем сервере при высокой load_percent', () async {
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async => host.contains('lv')
              ? const Duration(milliseconds: 25)
              : const Duration(milliseconds: 45),
        ),
        apiClient: SmartSelectApiClient(handler: (_) async => null),
      );
      final overloadedClosest = SubscriptionNode.fromJson({
        ...validNode(id: 'lv-1'),
        'load_percent': 95,
        'domains': const [
          {'address': 'lv.example', 'priority': 1, 'status': 'active'},
        ],
      });
      final balancedNeighbor = SubscriptionNode.fromJson({
        ...validNode(id: 'de-1'),
        'load_percent': 10,
        'domains': const [
          {'address': 'de.example', 'priority': 1, 'status': 'active'},
        ],
      });

      final result = await scorer.selectBestNode(
        [overloadedClosest, balancedNeighbor],
      );
      expect(result?.server.id, 'de-1');
    });

    test('отправляет protocol_rtts_ms, cascade relay, blocked и current в API',
        () async {
      final storage = TestStorage();
      await storage.init();
      final memory = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () async => 'wifi:office',
      );
      await memory.recordFailure(protocol: ProtocolType.hysteria2);

      SmartSelectApiRequest? captured;
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, port, _) async {
            if (host == 'relay.example') {
              return const Duration(milliseconds: 15);
            }
            if (host == 'de.example') {
              return port == 443
                  ? const Duration(milliseconds: 40)
                  : const Duration(milliseconds: 70);
            }
            return null;
          },
        ),
        networkMemory: memory,
        apiClient: SmartSelectApiClient(
          handler: (req) async {
            captured = req;
            return const SmartSelectApiResponse(
              serverId: 'de-1',
              protocol: 'naive',
              relayId: 'relay-msk',
              reasonText: 'Нагрузка 14%',
            );
          },
        ),
      );

      final sub = Subscription.fromJson({
        ...minimalSubscription(
          nodes: [
            {
              ...validNode(id: 'de-1'),
              'load_percent': 14,
              'domains': const [
                {'address': 'de.example', 'priority': 1, 'status': 'active'},
              ],
              'protocols': const [
                {'type': 'hysteria2', 'port': 443, 'priority': 1},
                {
                  'type': 'vless',
                  'port': 443,
                  'priority': 2,
                  'reality': {'public_key': 'pk', 'server_name': 'sni.example'},
                },
                {'type': 'naive', 'port': 8443, 'priority': 3},
              ],
            },
          ],
        ),
        'features': {
          'cascade': {
            'enabled': true,
            'relays': [
              {
                ...validNode(id: 'relay-msk'),
                'domains': const [
                  {
                    'address': 'relay.example',
                    'priority': 1,
                    'status': 'active',
                  },
                ],
                'attached_exit_nodes': const ['de-1'],
              },
            ],
          },
          'smart_selection': const {
            'enabled': true,
            'url': 'https://api.example/smart',
          },
        },
      });

      final result = await scorer.selectBestNode(
        sub.selectableNodes,
        smartSelectionUrl: sub.smartSelectionUrl,
        cascade: sub.cascade,
        networkFingerprint: 'wifi:office',
        networkKind: 'wifi',
        currentServerId: 'lv-1',
        currentProtocol: ProtocolType.vlessReality,
      );

      expect(result?.server.id, 'de-1');
      expect(result?.protocolHint, ProtocolType.naive);
      expect(result?.relayHint, 'relay-msk');
      expect(captured, isNotNull);
      final body = captured!.toJson();
      expect(body['current'], {
        'server_id': 'lv-1',
        'protocol': 'vlessReality',
      });
      final network = body['network'] as Map<String, dynamic>;
      expect(network['blocked_protocols'], contains('hysteria2'));
      final candidate =
          (body['candidates'] as List).single as Map<String, dynamic>;
      expect(candidate['relay_id'], 'relay-msk');
      expect(candidate['relay_rtt_ms'], 15);
      expect(candidate['load_percent'], 14);
      final rtts = candidate['protocol_rtts_ms'] as Map<String, dynamic>;
      expect(rtts['vlessReality'], 40);
      expect(rtts['naive'], 70);
    });

    test('node_loads в ответе перебалансирует локальный рейтинг без server_id',
        () async {
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async => host.contains('lv')
              ? const Duration(milliseconds: 25)
              : const Duration(milliseconds: 45),
        ),
        apiClient: SmartSelectApiClient(
          handler: (_) async => const SmartSelectApiResponse(
            serverId: '',
            nodeLoads: {'lv-1': 98.0, 'de-1': 5.0},
          ),
        ),
      );
      final nodes = [
        SubscriptionNode.fromJson({
          ...validNode(id: 'lv-1'),
          'domains': const [
            {'address': 'lv.example', 'priority': 1, 'status': 'active'},
          ],
        }),
        SubscriptionNode.fromJson({
          ...validNode(id: 'de-1'),
          'domains': const [
            {'address': 'de.example', 'priority': 1, 'status': 'active'},
          ],
        }),
      ];

      final result = await scorer.selectBestNode(
        nodes,
        smartSelectionUrl: 'https://api.example/loads',
      );
      expect(result?.server.id, 'de-1');
      expect(result?.fromProviderApi, isFalse);
    });

    test('свежий сбой в профиле сети временно понижает узел в умном выборе',
        () async {
      final storage = TestStorage();
      await storage.init();
      final memory = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () async => 'wifi:home',
      );
      await memory.recordNodeFailure(
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
      );
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async => host.contains('lv')
              ? const Duration(milliseconds: 30)
              : const Duration(milliseconds: 35),
        ),
        networkMemory: memory,
      );
      final nodes = [
        SubscriptionNode.fromJson({
          ...validNode(id: 'lv-1'),
          'domains': const [
            {'address': 'lv.example', 'priority': 1, 'status': 'active'},
          ],
        }),
        SubscriptionNode.fromJson({
          ...validNode(id: 'de-1'),
          'domains': const [
            {'address': 'de.example', 'priority': 1, 'status': 'active'},
          ],
        }),
      ];
      final result = await scorer.selectBestNode(nodes);
      expect(result?.server.id, 'de-1');
    });

    test('pure UDP узлы (без TCP) не отбрасываются при автоподборе', () async {
      final scorer = SmartNodeScorer(
        pingService: PingService(tcpProbe: (_, __, ___) async => null),
      );
      final udpOnly = SubscriptionNode.fromJson({
        ...validNode(id: 'udp-only'),
        'protocols': const [
          {'type': 'hysteria2', 'port': 443, 'password': 'pw', 'priority': 1},
        ],
      });

      final result = await scorer.selectBestNode([udpOnly]);
      expect(result?.server.id, 'udp-only');
    });

    test('autoProtocolFor обходит мёртвый порт TCP и выбирает быстрый канал',
        () async {
      final storage = TestStorage();
      await storage.init();
      final memory = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () async => 'wifi:home',
      );
      final roaming = NetworkRoamingController(memory: memory);
      await roaming.updateSnapshot(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:home',
          timestamp: DateTime.now(),
        ),
      );
      final ping = PingService(
        tcpProbe: (_, port, __) async {
          if (port == 443) return null; // VLESS blocked/down
          if (port == 8443) return const Duration(milliseconds: 32);
          return null;
        },
      );
      final controller = ServerListController(
        pingService: ping,
        scorer: SmartNodeScorer(pingService: ping, networkMemory: memory),
        networkMemory: memory,
        roamingController: roaming,
      );
      addTearDown(controller.dispose);

      final tcpOnlyNode = SubscriptionNode.fromJson({
        ...validNode(id: 'multi-tcp'),
        'protocols': const [
          {
            'type': 'vless',
            'port': 443,
            'uuid': '550e8400-e29b-41d4-a716-446655440000',
            'priority': 1,
          },
          {
            'type': 'naive',
            'port': 8443,
            'username': 'u',
            'password': 'p',
            'priority': 2,
          },
        ],
      });

      final chosen = await controller.autoProtocolFor(tcpOnlyNode);
      expect(chosen, ProtocolType.naive);
    });

    test('HomeSelectionController ставит relayHint первым при умном выборе',
        () async {
      final storage = TestStorage();
      await storage.init();
      final memory = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () async => 'wifi:home',
      );
      final roaming = NetworkRoamingController(memory: memory);
      final ping = PingService(
        tcpProbe: (_, __, ___) async => const Duration(milliseconds: 25),
      );
      final scorer = SmartNodeScorer(
        pingService: ping,
        networkMemory: memory,
        apiClient: SmartSelectApiClient(
          handler: (_) async => const SmartSelectApiResponse(
            serverId: 'de-1',
            relayId: 'relay-2',
            reasonText: 'Оптимальный маршрут',
          ),
        ),
      );
      final subController = SubscriptionController(
        storage: storage,
        fetcher: (_) async => '',
      );
      await subController.initialize();
      await subController.addFromRaw(
        jsonEncode({
          ...minimalSubscription(nodes: [validNode(id: 'de-1')]),
          'features': {
            'cascade': {
              'enabled': true,
              'relays': [
                {
                  ...validNode(id: 'relay-1'),
                  'attached_exit_nodes': const ['de-1'],
                },
                {
                  ...validNode(id: 'relay-2'),
                  'attached_exit_nodes': const ['de-1'],
                },
              ],
            },
            'smart_selection': {
              'enabled': true,
              'url': 'https://api.example/smart',
            },
          },
        }),
      );
      final providers = ProvidersController(
        primary: subController,
        storage: storage,
        createExtra: (key) => SubscriptionController(
          storage: storage,
          fetcher: (_) async => '',
          storageKey: key,
        ),
      );
      final servers = ServerListController(
        pingService: ping,
        scorer: scorer,
        networkMemory: memory,
        roamingController: roaming,
        subscriptionProvider: () => subController.subscription,
      )..syncWithSubscription(subController.subscription);
      final prefs = NodeProtocolPreferenceController(storage: storage);
      await prefs.initialize();
      final service = VpnConnectionService(mode: VpnServiceMode.mock);
      final connection = ConnectionController(service);
      final home = HomeSelectionController(
        providers: providers,
        servers: servers,
        protocolPreferences: prefs,
        connection: connection,
      );
      addTearDown(() {
        home.dispose();
        connection.dispose();
        servers.dispose();
        subController.dispose();
      });

      final outcome = await home.smartSelect(subController.subscription!);
      await pumpEventQueue();
      expect(outcome, SmartSelectOutcome.applied);
      expect(service.currentRelayNode?.id, 'relay-2');
      await service.disconnect();
    });
  });
}
