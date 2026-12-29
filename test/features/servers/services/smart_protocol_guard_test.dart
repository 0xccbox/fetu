import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/servers/models/server_info.dart';
import 'package:fetu/features/servers/models/smart_select_api.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/servers/services/smart_select_api_client.dart';
import 'package:fetu/features/servers/services/smart_selection_ranking.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';

SubscriptionNode _node(Map<String, dynamic> json) => SubscriptionNode.fromJson({
      ...json,
      'domains': const [
        {'address': 'de.example', 'priority': 1, 'status': 'active'},
      ],
    });

void main() {
  group('Подсказка протокола не обходит свежий сбой в сети', () {
    test('protocolHintFor отбрасывает заблокированный протокол', () {
      final node = _node(validNode(id: 'de-1'));
      final info = ServerInfo(node: node);

      expect(
        SmartSelectionRanking.protocolHintFor(
          info,
          ProtocolType.hysteria2.name,
        ),
        ProtocolType.hysteria2,
      );
      expect(
        SmartSelectionRanking.protocolHintFor(
          info,
          ProtocolType.hysteria2.name,
          blockedProtocols: const ['hysteria2'],
        ),
        isNull,
      );
    });

    test('protocolHintFor отбрасывает UDP-only профиль при allowUdp=false', () {
      final quicNode = SubscriptionNode.fromJson({
        ...validNode(id: 'de-1'),
        'domains': const [
          {'address': 'de.example', 'priority': 1, 'status': 'active'},
        ],
        'protocols': const [
          {
            'type': 'trusttunnel',
            'port': 443,
            'credentials': {'username': 'u', 'password': 'p', 'quic': true},
          },
        ],
      });
      final quicInfo = ServerInfo(node: quicNode);
      expect(
        SmartSelectionRanking.protocolHintFor(
          quicInfo,
          ProtocolType.trusttunnel.name,
          allowUdp: false,
        ),
        isNull,
      );
      expect(
        SmartSelectionRanking.protocolHintFor(
          quicInfo,
          ProtocolType.trusttunnel.name,
        ),
        ProtocolType.trusttunnel,
      );

      final h2Node = SubscriptionNode.fromJson({
        ...validNode(id: 'de-2'),
        'domains': const [
          {'address': 'de.example', 'priority': 1, 'status': 'active'},
        ],
        'protocols': const [
          {
            'type': 'trusttunnel',
            'port': 443,
            'credentials': {'username': 'u', 'password': 'p'},
          },
        ],
      });
      expect(
        SmartSelectionRanking.protocolHintFor(
          ServerInfo(node: h2Node),
          ProtocolType.trusttunnel.name,
          allowUdp: false,
        ),
        ProtocolType.trusttunnel,
      );
    });

    test('умный выбор не применяет подсказку API для протокола в кулдауне',
        () async {
      final storage = TestStorage();
      await storage.init();
      final memory = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () async => 'wifi:office',
      );
      await memory.recordFailure(protocol: ProtocolType.hysteria2);

      final node = _node(validNode(id: 'de-1'));
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async =>
              host == 'de.example' ? const Duration(milliseconds: 30) : null,
        ),
        networkMemory: memory,
        apiClient: SmartSelectApiClient(
          handler: (_) async => const SmartSelectApiResponse(
            serverId: 'de-1',
            protocol: 'hysteria2',
          ),
        ),
      );

      final result = await scorer.selectBestNode(
        [node],
        smartSelectionUrl: 'https://api.example/smart',
        networkFingerprint: 'wifi:office',
        networkKind: 'wifi',
      );

      expect(result?.server.id, 'de-1');
      expect(result?.fromProviderApi, isTrue);
      expect(
        result?.protocolHint,
        isNull,
        reason: 'свежий сбой протокола в этой сети сильнее ответа API',
      );
    });

    test('ServerInfo сохраняет фактически учтённую нагрузку узла', () async {
      final node = _node({...validNode(id: 'de-1'), 'load_percent': 80});
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (_, __, ___) async => const Duration(milliseconds: 30),
        ),
        apiClient: SmartSelectApiClient(handler: (_) async => null),
      );

      final scored = await scorer.scoreNodes([node]);

      expect(scored.single.loadPercent, 80);
      expect(scored.single.healthScore?.serverLoadPercent, 80);
    });

    test('кэш ответа API разделяется по blocked_protocols', () async {
      final now = DateTime(2026, 12, 3, 12, 0);
      final calls = <List<String>>[];
      final client = SmartSelectApiClient(
        clock: () => now,
        handler: (request) async {
          calls.add(request.blockedProtocols);
          return const SmartSelectApiResponse(
            serverId: 'de-1',
            ttl: Duration(minutes: 5),
          );
        },
      );

      SmartSelectApiRequest request(List<String> blocked) =>
          SmartSelectApiRequest(
            url: 'https://api.example/smart',
            candidates: const [SmartSelectCandidate(id: 'de-1', host: 'de')],
            networkKind: 'wifi',
            appVersion: 'test',
            blockedProtocols: blocked,
          );

      await client.select(request(const []));
      await client.select(request(const []));
      expect(calls, hasLength(1));

      await client.select(request(const ['hysteria2']));
      expect(calls, hasLength(2));
      expect(calls.last, ['hysteria2']);
    });
  });
}
