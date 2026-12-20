import 'dart:async';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/models/node_health_score.dart';
import 'package:fetu/features/servers/models/node_reliability_stats.dart';
import 'package:fetu/features/servers/models/smart_select_api.dart';
import 'package:fetu/features/servers/services/connection_outcome_recorder.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/servers/services/smart_select_api_client.dart';
import 'package:fetu/features/servers/services/smart_selection_ranking.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/models/subscription_cascade.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';

SubscriptionNode _node(
  Map<String, dynamic> json, {
  String? address,
}) =>
    SubscriptionNode.fromJson({
      ...json,
      if (address != null)
        'domains': [
          {'address': address, 'priority': 1, 'status': 'active'},
        ],
    });

SmartSelectApiClient _offlineApi() =>
    SmartSelectApiClient(handler: (_) async => null);

Future<NetworkProfileMemory> _memory({
  String fingerprint = 'wifi:home',
}) async {
  final storage = TestStorage();
  await storage.init();
  return NetworkProfileMemory(
    storage: storage,
    fingerprintProvider: () async => fingerprint,
  );
}

String _key(String nodeId, String address) =>
    NodeReliabilityStats.buildKey(nodeId, address);

void main() {
  group('Умный выбор: узлы только с UDP и данные провайдера', () {
    test('выбирает менее загруженный UDP-узел, а не первый по списку',
        () async {
      final nodes = [
        _node({...udpOnlyNode(id: 'lv-1'), 'load_percent': 90}),
        _node({...udpOnlyNode(id: 'nl-1'), 'load_percent': 10}),
        _node({...udpOnlyNode(id: 'us-1'), 'load_percent': 30}),
      ];
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (_, __, ___) async =>
              throw StateError('у чисто-UDP узлов нет TCP-порта для замера'),
        ),
        apiClient: _offlineApi(),
      );

      final result = await scorer.selectBestNode(nodes);

      expect(result?.server.id, 'nl-1');
      expect(result?.fromProviderApi, isFalse);
    });

    test('чисто-UDP узел с низкой нагрузкой обходит загруженный TCP-узел',
        () async {
      final latvia = _node(
        {...validNode(id: 'lv-1'), 'load_percent': 95},
        address: 'lv.example',
      );
      final netherlands = _node(
        {...udpOnlyNode(id: 'nl-1'), 'load_percent': 5},
      );
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async =>
              host == 'lv.example' ? const Duration(milliseconds: 25) : null,
        ),
        apiClient: _offlineApi(),
      );

      final result = await scorer.selectBestNode([latvia, netherlands]);

      expect(result?.server.id, 'nl-1');
      expect(result?.fromProviderApi, isFalse);
    });

    test('node_loads из API применяется и к узлу без TCP-замера', () async {
      final latvia = _node(validNode(id: 'lv-1'), address: 'lv.example');
      final netherlands = _node(udpOnlyNode(id: 'nl-1'));
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async =>
              host == 'lv.example' ? const Duration(milliseconds: 25) : null,
        ),
        apiClient: SmartSelectApiClient(
          handler: (_) async => const SmartSelectApiResponse(
            serverId: '',
            nodeLoads: {'lv-1': 95.0, 'nl-1': 10.0},
          ),
        ),
      );

      final result = await scorer.selectBestNode(
        [latvia, netherlands],
        smartSelectionUrl: 'https://api.example/loads',
        networkFingerprint: 'wifi:test',
        networkKind: 'wifi',
      );

      expect(result?.server.id, 'nl-1');
      expect(result?.fromProviderApi, isFalse);
    });

    test('в API не отправляется reachable=false для непроверяемого UDP-узла',
        () async {
      SmartSelectApiRequest? captured;
      final latvia = _node(validNode(id: 'lv-1'), address: 'lv.example');
      final netherlands = _node(udpOnlyNode(id: 'nl-1'));
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async =>
              host == 'lv.example' ? const Duration(milliseconds: 25) : null,
        ),
        apiClient: SmartSelectApiClient(
          handler: (request) async {
            captured = request;
            return null;
          },
        ),
      );

      await scorer.selectBestNode(
        [latvia, netherlands],
        smartSelectionUrl: 'https://api.example/smart',
        networkFingerprint: 'wifi:test',
        networkKind: 'wifi',
      );

      final candidates = captured!.candidates;
      final tcp = candidates.singleWhere((c) => c.id == 'lv-1');
      final udp = candidates.singleWhere((c) => c.id == 'nl-1');
      expect(tcp.reachable, isTrue);
      expect(udp.reachable, isNull);
      expect(udp.toJson().containsKey('reachable'), isFalse);
    });

    test('медиана задержки не обрезается сверху и не дарит UDP-узлу перевес',
        () async {
      final latvia = _node(validNode(id: 'lv-1'), address: 'lv.example');
      final netherlands = _node(udpOnlyNode(id: 'nl-1'));
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async =>
              host == 'lv.example' ? const Duration(milliseconds: 600) : null,
        ),
        apiClient: _offlineApi(),
      );

      final result = await scorer.selectBestNode([latvia, netherlands]);

      expect(SmartSelectionRanking.referenceDelayMs([600, 700, 800]), 700);
      expect(result?.server.id, 'lv-1');
    });
  });

  group('Умный выбор: свежий сбой из профиля сильнее формальных признаков', () {
    test('свежий локальный сбой не перебивается рекомендацией API', () async {
      final memory = await _memory(fingerprint: 'wifi:test');
      await memory.recordNodeFailure(
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
      );
      final latvia = _node(validNode(id: 'lv-1'), address: 'lv.example');
      final netherlands = _node(
        validNode(id: 'nl-1'),
        address: 'nl.example',
      );
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async => host == 'lv.example'
              ? const Duration(milliseconds: 25)
              : const Duration(milliseconds: 45),
        ),
        networkMemory: memory,
        apiClient: SmartSelectApiClient(
          handler: (_) async => const SmartSelectApiResponse(serverId: 'lv-1'),
        ),
      );

      final result = await scorer.selectBestNode(
        [latvia, netherlands],
        smartSelectionUrl: 'https://api.example/smart',
        networkFingerprint: 'wifi:test',
        networkKind: 'wifi',
      );

      expect(result, isNotNull);
      expect(result!.server.id, 'nl-1');
      expect(result.fromProviderApi, isFalse);
    });

    test('только что сбойный быстрый узел уступает медленному рабочему',
        () async {
      final memory = await _memory(fingerprint: 'wifi:test');
      await memory.recordNodeFailure(
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
      );
      final latvia = _node(validNode(id: 'lv-1'), address: 'lv.example');
      final usa = _node(validNode(id: 'us-1'), address: 'us.example');
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async => host == 'lv.example'
              ? const Duration(milliseconds: 20)
              : const Duration(milliseconds: 200),
        ),
        networkMemory: memory,
        apiClient: _offlineApi(),
      );

      final result = await scorer.selectBestNode(
        [latvia, usa],
        networkFingerprint: 'wifi:test',
      );

      expect(result?.server.id, 'us-1');
    });

    test('свежий сбой переживает перезапуск и отклоняет server_id', () async {
      final storage = TestStorage();
      await storage.init();
      final before = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () async => 'wifi:home',
      );
      await before.recordNodeFailure(
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
      );
      final after = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () async => 'wifi:home',
      );
      final latvia = _node(validNode(id: 'lv-1'), address: 'lv.example');
      final netherlands = _node(
        validNode(id: 'nl-1'),
        address: 'nl.example',
      );
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async => host == 'lv.example'
              ? const Duration(milliseconds: 25)
              : const Duration(milliseconds: 45),
        ),
        networkMemory: after,
        apiClient: SmartSelectApiClient(
          handler: (_) async => const SmartSelectApiResponse(serverId: 'lv-1'),
        ),
      );

      final result = await scorer.selectBestNode(
        [latvia, netherlands],
        smartSelectionUrl: 'https://api.example/smart',
        networkFingerprint: 'wifi:home',
        networkKind: 'wifi',
      );

      expect(result?.server.id, 'nl-1');
      expect(result?.fromProviderApi, isFalse);
    });

    test('вчерашний одиночный сбой не исключает быстрый узел навсегда',
        () async {
      final memory = await _memory(fingerprint: 'wifi:test');
      await memory.recordNodeFailure(
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
        at: DateTime.now().subtract(const Duration(days: 1)),
      );
      final latvia = _node(validNode(id: 'lv-1'), address: 'lv.example');
      final netherlands = _node(
        validNode(id: 'nl-1'),
        address: 'nl.example',
      );
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async => host == 'lv.example'
              ? const Duration(milliseconds: 25)
              : const Duration(milliseconds: 60),
        ),
        networkMemory: memory,
        apiClient: _offlineApi(),
      );

      final result = await scorer.selectBestNode(
        [latvia, netherlands],
        networkFingerprint: 'wifi:test',
      );

      expect(result?.server.id, 'lv-1');
    });

    test('сбой в сотовой сети не исключает узел в Wi-Fi', () async {
      final memory = await _memory(fingerprint: 'cell:mts');
      await memory.recordNodeFailure(
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
      );
      final latvia = _node(validNode(id: 'lv-1'), address: 'lv.example');
      final netherlands = _node(
        validNode(id: 'nl-1'),
        address: 'nl.example',
      );
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async => host == 'lv.example'
              ? const Duration(milliseconds: 25)
              : const Duration(milliseconds: 60),
        ),
        networkMemory: memory,
        apiClient: _offlineApi(),
      );

      final inWifi = await scorer.selectBestNode(
        [latvia, netherlands],
        networkFingerprint: 'wifi:home',
      );
      final inCell = await scorer.selectBestNode(
        [latvia, netherlands],
        networkFingerprint: 'cell:mts',
      );

      expect(inWifi?.server.id, 'lv-1');
      expect(inCell?.server.id, 'nl-1');
    });
  });

  group('Умный выбор: сохранённая история узла в сети', () {
    test('свежий сбой из сохранённого профиля меняет выбор', () async {
      final memory = await _memory();
      await memory.recordNodeFailure(
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
      );
      final latvia = _node(validNode(id: 'lv-1'), address: 'lv.example');
      final netherlands = _node(validNode(id: 'nl-1'), address: 'nl.example');
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async => host == 'lv.example'
              ? const Duration(milliseconds: 25)
              : const Duration(milliseconds: 60),
        ),
        networkMemory: memory,
        apiClient: _offlineApi(),
      );

      final result = await scorer.selectBestNode([latvia, netherlands]);

      expect(result?.server.id, 'nl-1');
    });

    test('успешное подключение сохраняет узел и снимает свежий сбой', () async {
      final memory = await _memory();
      await memory.recordNodeFailure(
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
      );
      final ping = PingService(
        tcpProbe: (host, _, __) async => host == 'lv.example'
            ? const Duration(milliseconds: 25)
            : const Duration(milliseconds: 60),
      );
      final scorer = SmartNodeScorer(
        pingService: ping,
        networkMemory: memory,
        apiClient: _offlineApi(),
      );
      final controller = ServerListController(
        pingService: ping,
        scorer: scorer,
        networkMemory: memory,
      );
      addTearDown(controller.dispose);
      final latvia = _node(validNode(id: 'lv-1'), address: 'lv.example');
      final netherlands = _node(validNode(id: 'nl-1'), address: 'nl.example');

      await controller.recordConnectionSuccess(
        protocol: ProtocolType.vlessReality,
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
      );
      final profile = await memory.getProfile();
      final stats = profile?.nodeReliability[_key('lv-1', 'lv.example')];
      expect(stats?.successCount, 1);
      expect(stats?.consecutiveFailures, 0);

      final result = await scorer.selectBestNode([latvia, netherlands]);
      expect(result?.server.id, 'lv-1');
    });

    test('сбой при старте сохраняется в историю конкретного узла', () async {
      final memory = await _memory();
      final ping = PingService(
        tcpProbe: (_, __, ___) async => const Duration(milliseconds: 25),
      );
      final controller = ServerListController(
        pingService: ping,
        scorer: SmartNodeScorer(pingService: ping, networkMemory: memory),
        networkMemory: memory,
      );
      addTearDown(controller.dispose);

      await controller.recordConnectionFailure(
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
        protocol: ProtocolType.vlessReality,
      );

      final profile = await memory.getProfile();
      final stats = profile?.nodeReliability[_key('lv-1', 'lv.example')];
      expect(stats?.failureCount, 1);
      expect(stats?.consecutiveFailures, 1);
      expect(stats?.isInCooldown(), isTrue);
    });

    test('одинаковый id у разных адресов не делит историю сбоев', () async {
      final memory = await _memory(fingerprint: 'wifi:test');
      await memory.recordNodeFailure(
        nodeId: 'shared',
        nodeAddress: 'a.example',
      );
      final first = _node(validNode(id: 'shared'), address: 'a.example');
      final second = _node(validNode(id: 'shared'), address: 'b.example');
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async => host == 'a.example'
              ? const Duration(milliseconds: 20)
              : const Duration(milliseconds: 100),
        ),
        networkMemory: memory,
        apiClient: _offlineApi(),
      );

      final result = await scorer.selectBestNode(
        [first, second],
        networkFingerprint: 'wifi:test',
      );

      expect(result?.server.id, 'shared');
      expect(result?.server.node.ownsAddress('b.example'), isTrue);
      final profile = await memory.getProfile(fingerprint: 'wifi:test');
      expect(profile?.nodeReliability.length, 1);
      expect(profile?.nodeReliability[_key('shared', 'a.example')], isNotNull);
    });
  });

  group('NodeHealthScore: честные неизвестные и неприменимые сигналы', () {
    test('неизвестная загрузка нейтральна, а не идеально свободна', () {
      final unknown = NodeHealthScore.calculate(realDelayMs: 25);
      final neutral = NodeHealthScore.calculate(
        realDelayMs: 25,
        serverLoadPercent: 50,
      );
      final idle = NodeHealthScore.calculate(
        realDelayMs: 25,
        serverLoadPercent: 0,
      );
      final overloaded = NodeHealthScore.calculate(
        realDelayMs: 25,
        serverLoadPercent: 95,
      );

      expect(unknown.score, neutral.score);
      expect(unknown.score, lessThan(idle.score));
      expect(unknown.score, greaterThan(overloaded.score));
    });

    test('отсутствие TCP-замера у UDP-узла не обнуляет рейтинг', () {
      final unmeasured = NodeHealthScore.calculate(
        realDelayMs: -1,
        latencyMeasured: false,
        assumedDelayMs: 150,
        serverLoadPercent: 10,
      );

      expect(unmeasured.score, greaterThan(0));
      expect(unmeasured.realDelayMs, -1);
      expect(unmeasured.isBlocked, isFalse);
    });

    test('настоящий jitter учитывается отдельно, а RTT — по своему весу', () {
      final withoutJitter = NodeHealthScore.calculate(realDelayMs: 40);
      final withJitter = NodeHealthScore.calculate(
        realDelayMs: 40,
        jitterMs: 20,
      );

      expect(withJitter.score, lessThan(withoutJitter.score));
    });
  });

  group('Умный выбор: сотовый UDP-стелс', () {
    Future<String?> chooseHint({required bool cellularStealth}) async {
      final memory = await _memory(fingerprint: 'cell:mts');
      final roaming = NetworkRoamingController(
        memory: memory,
        cellularStealthOnly: () => cellularStealth,
      );
      await roaming.updateSnapshot(
        NetworkSnapshot(
          kind: NetworkKind.cellular,
          fingerprint: 'cell:mts',
          timestamp: DateTime.now(),
        ),
      );
      final ping = PingService(
        tcpProbe: (_, __, ___) async => const Duration(milliseconds: 25),
      );
      final controller = ServerListController(
        pingService: ping,
        scorer: SmartNodeScorer(
          pingService: ping,
          networkMemory: memory,
          apiClient: SmartSelectApiClient(
            handler: (_) async => const SmartSelectApiResponse(
              serverId: 'de-1',
              protocol: 'hysteria2',
            ),
          ),
        ),
        networkMemory: memory,
        roamingController: roaming,
      );
      addTearDown(controller.dispose);
      final subscription = Subscription.fromJson({
        ...minimalSubscription(nodes: [validNode(id: 'de-1')]),
        'features': const {
          'smart_selection': {
            'enabled': true,
            'url': 'https://api.example/smart',
          },
        },
      });

      final node = await controller.selectSmartServerWithContext(
        subscription: subscription,
      );
      expect(node?.id, 'de-1');
      return controller.lastSmartResult?.protocolHint?.name;
    }

    test('на сотовой со стелсом UDP-подсказка API игнорируется', () async {
      expect(await chooseHint(cellularStealth: true), isNull);
    });

    test('без стелса та же подсказка API сохраняется', () async {
      expect(await chooseHint(cellularStealth: false), 'hysteria2');
    });

    test('со стелсом рабочий TCP-узел обходит свободный UDP-only', () async {
      final latvia = _node(
        {...validNode(id: 'lv-1'), 'load_percent': 100},
        address: 'lv.example',
      );
      final netherlands = _node(
        {...udpOnlyNode(id: 'nl-1'), 'load_percent': 0},
      );
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async =>
              host == 'lv.example' ? const Duration(milliseconds: 25) : null,
        ),
        apiClient: _offlineApi(),
      );

      final stealth = await scorer.selectBestNode(
        [latvia, netherlands],
        preferTcpTransport: true,
      );
      final wifi = await scorer.selectBestNode([latvia, netherlands]);

      expect(stealth?.server.id, 'lv-1');
      expect(wifi?.server.id, 'nl-1');
    });

    test('со стелсом server_id чисто-UDP узла не применяется при живом TCP',
        () async {
      final latvia = _node(validNode(id: 'lv-1'), address: 'lv.example');
      final netherlands = _node(
        {...udpOnlyNode(id: 'nl-1'), 'load_percent': 0},
      );
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async =>
              host == 'lv.example' ? const Duration(milliseconds: 25) : null,
        ),
        apiClient: SmartSelectApiClient(
          handler: (_) async => const SmartSelectApiResponse(
            serverId: 'nl-1',
            protocol: 'hysteria2',
          ),
        ),
      );

      final result = await scorer.selectBestNode(
        [latvia, netherlands],
        smartSelectionUrl: 'https://api.example/smart',
        networkFingerprint: 'cell:mts',
        networkKind: 'cellular',
        preferTcpTransport: true,
      );

      expect(result?.server.id, 'lv-1');
      expect(result?.fromProviderApi, isFalse);
      expect(result?.protocolHint, isNull);
    });

    test('если TCP-кандидатов нет, стелс оставляет UDP-узел последним шансом',
        () async {
      final nodes = [
        _node({...udpOnlyNode(id: 'lv-1'), 'load_percent': 90}),
        _node({...udpOnlyNode(id: 'nl-1'), 'load_percent': 10}),
      ];
      final scorer = SmartNodeScorer(
        pingService: PingService(tcpProbe: (_, __, ___) async => null),
        apiClient: _offlineApi(),
      );

      final result = await scorer.selectBestNode(
        nodes,
        preferTcpTransport: true,
      );

      expect(result?.server.id, 'nl-1');
    });
  });

  group('Умный выбор: мёртвый релей чистого UDP-каскада', () {
    SubscriptionCascade deadRelayCascade() => SubscriptionCascade.fromJson({
          'enabled': true,
          'relays': [
            {
              ...validNode(id: 'relay-1'),
              'domains': const [
                {
                  'address': 'relay.example',
                  'priority': 1,
                  'status': 'active',
                },
              ],
              'attached_exit_nodes': const ['nl-1'],
            },
          ],
        });

    SubscriptionNode udpExit() => _node(
          {...udpOnlyNode(id: 'nl-1'), 'load_percent': 0},
        );

    SubscriptionNode liveTcp() => _node(
          {...validNode(id: 'lv-1'), 'load_percent': 80},
          address: 'lv.example',
        );

    test('проваленный TCP-замер релея не считается неприменимым зондом',
        () async {
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async =>
              host == 'lv.example' ? const Duration(milliseconds: 100) : null,
        ),
        apiClient: _offlineApi(),
      );

      final result = await scorer.selectBestNode(
        [liveTcp(), udpExit()],
        cascade: deadRelayCascade(),
      );

      expect(result?.server.id, 'lv-1');
    });

    test('API не может вернуть чисто-UDP узел с мёртвым релеем', () async {
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async =>
              host == 'lv.example' ? const Duration(milliseconds: 100) : null,
        ),
        apiClient: SmartSelectApiClient(
          handler: (_) async => const SmartSelectApiResponse(
            serverId: 'nl-1',
            relayId: 'relay-1',
          ),
        ),
      );

      final result = await scorer.selectBestNode(
        [liveTcp(), udpExit()],
        cascade: deadRelayCascade(),
        smartSelectionUrl: 'https://api.example/smart',
        networkFingerprint: 'wifi:test',
        networkKind: 'wifi',
      );

      expect(result?.server.id, 'lv-1');
      expect(result?.fromProviderApi, isFalse);
    });
  });

  group('Умный выбор: вес, стабильность порядка и очередь исходов', () {
    test('нечисловой weight не превращает рейтинг в NaN', () {
      final infinite = _node({
        ...validNode(id: 'bad-weight'),
        'weight': double.infinity,
      });
      final finite = _node({
        ...validNode(id: 'good-weight'),
        'weight': 2.5,
      });

      expect(infinite.weight, isNull);
      expect(finite.weight, 2.5);
    });

    test('при равном рейтинге сохраняется порядок подписки', () async {
      final nodes = List.generate(
        64,
        (i) => _node({...udpOnlyNode(id: 'u-$i'), 'load_percent': 50}),
      );
      final scorer = SmartNodeScorer(
        pingService: PingService(tcpProbe: (_, __, ___) async => null),
        apiClient: _offlineApi(),
      );

      final result = await scorer.selectBestNode(nodes);

      expect(result?.server.id, 'u-0');
    });
  });

  group('ConnectionOutcomeRecorder: порядок событий не переставляется', () {
    Future<({NetworkProfileMemory memory, int Function() calls})>
        slowFirst() async {
      final storage = TestStorage();
      await storage.init();
      var calls = 0;
      final first = Completer<String>();
      final memory = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () {
          calls++;
          if (calls == 1) return first.future;
          return Future.value('wifi:home');
        },
      );
      final recorder = ConnectionOutcomeRecorder(memory: memory);
      final success = recorder.recordSuccess(
        protocol: ProtocolType.vlessReality,
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
      );
      final failure = recorder.recordFailure(
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
        protocol: ProtocolType.vlessReality,
      );
      await pumpEventQueue();
      expect(calls, 1, reason: 'вторая запись ждёт завершения первой');
      first.complete('wifi:home');
      await Future.wait([success, failure]);
      return (memory: memory, calls: () => calls);
    }

    test('успех → сбой: последним сохранён именно сбой', () async {
      final result = await slowFirst();
      final profile = await result.memory.getProfile(fingerprint: 'wifi:home');
      final stats = profile?.nodeReliability[_key('lv-1', 'lv.example')];

      expect(stats?.successCount, 1);
      expect(stats?.failureCount, 1);
      expect(stats?.consecutiveFailures, 1);
      expect(stats?.isInCooldown(), isTrue);
    });
  });

  group('Умный выбор: сотовый стелс и UDP-выход через живой TCP-релей', () {
    SubscriptionCascade liveRelayCascade() => SubscriptionCascade.fromJson({
          'enabled': true,
          'relays': [
            {
              ...validNode(id: 'relay-1'),
              'domains': const [
                {
                  'address': 'relay.example',
                  'priority': 1,
                  'status': 'active',
                },
              ],
              'attached_exit_nodes': const ['nl-1'],
            },
          ],
        });

    SubscriptionNode directTcp() => _node(
          {...validNode(id: 'lv-1'), 'load_percent': 80},
          address: 'lv.example',
        );

    SubscriptionNode udpExit() => _node(
          {...udpOnlyNode(id: 'nl-1'), 'load_percent': 0},
        );

    PingService ping() => PingService(
          tcpProbe: (host, _, __) async {
            if (host == 'relay.example') {
              return const Duration(milliseconds: 15);
            }
            if (host == 'lv.example') {
              return const Duration(milliseconds: 100);
            }
            return null;
          },
        );

    test('живой TCP-релей не делает чисто-UDP выход TCP-кандидатом', () async {
      final scorer = SmartNodeScorer(
        pingService: ping(),
        apiClient: _offlineApi(),
      );

      final result = await scorer.selectBestNode(
        [directTcp(), udpExit()],
        cascade: liveRelayCascade(),
        preferTcpTransport: true,
      );

      expect(result?.server.id, 'lv-1');
      expect(result?.fromProviderApi, isFalse);
    });

    test('API server_id UDP-каскада не обходит стелс при живом TCP', () async {
      final scorer = SmartNodeScorer(
        pingService: ping(),
        apiClient: SmartSelectApiClient(
          handler: (_) async => const SmartSelectApiResponse(
            serverId: 'nl-1',
            protocol: 'hysteria2',
            relayId: 'relay-1',
          ),
        ),
      );

      final result = await scorer.selectBestNode(
        [directTcp(), udpExit()],
        cascade: liveRelayCascade(),
        smartSelectionUrl: 'https://api.example/smart',
        networkFingerprint: 'cell:mts',
        networkKind: 'cellular',
        preferTcpTransport: true,
      );

      expect(result?.server.id, 'lv-1');
      expect(result?.fromProviderApi, isFalse);
      expect(result?.protocolHint, isNull);
    });
  });

  group('Умный выбор: профиль изменился во время запроса API', () {
    final latvia = _node(validNode(id: 'lv-1'), address: 'lv.example');
    final netherlands = _node(
      validNode(id: 'nl-1'),
      address: 'nl.example',
    );

    Future<SmartNodeScorer> scorerWith({
      required NetworkProfileMemory memory,
      required Future<void> Function() duringApi,
      required SmartSelectApiResponse? response,
    }) async =>
        SmartNodeScorer(
          pingService: PingService(
            tcpProbe: (host, _, __) async => host == 'lv.example'
                ? const Duration(milliseconds: 25)
                : const Duration(milliseconds: 45),
          ),
          networkMemory: memory,
          apiClient: SmartSelectApiClient(
            handler: (_) async {
              await duringApi();
              return response;
            },
          ),
        );

    test('сбой во время ожидания отменяет server_id и выбирает другой узел',
        () async {
      final memory = await _memory(fingerprint: 'wifi:test');
      final scorer = await scorerWith(
        memory: memory,
        duringApi: () => memory.recordNodeFailure(
          nodeId: 'lv-1',
          nodeAddress: 'lv.example',
        ),
        response: const SmartSelectApiResponse(serverId: 'lv-1'),
      );

      final result = await scorer.selectBestNode(
        [latvia, netherlands],
        smartSelectionUrl: 'https://api.example/smart',
        networkFingerprint: 'wifi:test',
        networkKind: 'wifi',
      );

      expect(result?.server.id, 'nl-1');
      expect(result?.fromProviderApi, isFalse);
    });

    test('сбой во время ожидания учитывает локальный fallback при null API',
        () async {
      final memory = await _memory(fingerprint: 'wifi:test');
      final scorer = await scorerWith(
        memory: memory,
        duringApi: () => memory.recordNodeFailure(
          nodeId: 'lv-1',
          nodeAddress: 'lv.example',
        ),
        response: null,
      );

      final result = await scorer.selectBestNode(
        [latvia, netherlands],
        smartSelectionUrl: 'https://api.example/smart',
        networkFingerprint: 'wifi:test',
        networkKind: 'wifi',
      );

      expect(result?.server.id, 'nl-1');
      expect(result?.fromProviderApi, isFalse);
    });

    test('успех во время ожидания снимает кулдаун для server_id', () async {
      final memory = await _memory(fingerprint: 'wifi:test');
      await memory.recordNodeFailure(
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
      );
      final scorer = await scorerWith(
        memory: memory,
        duringApi: () => memory.recordNodeSuccess(
          nodeId: 'lv-1',
          nodeAddress: 'lv.example',
        ),
        response: const SmartSelectApiResponse(serverId: 'lv-1'),
      );

      final result = await scorer.selectBestNode(
        [latvia, netherlands],
        smartSelectionUrl: 'https://api.example/smart',
        networkFingerprint: 'wifi:test',
        networkKind: 'wifi',
      );

      expect(result?.server.id, 'lv-1');
      expect(result?.fromProviderApi, isTrue);
    });
  });
}
