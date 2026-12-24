import 'dart:async';
import 'dart:convert';

import 'package:fetu/core/constants/server_constants.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/models/smart_select_api.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/servers/services/smart_select_api_client.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/models/subscription_branding.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';

const _firstLatency = Duration(milliseconds: 24);
const _secondLatency = Duration(milliseconds: 170);
const _smartUrl = 'https://selection.example.test/best';

void main() {
  late DateTime now;
  late Subscription? active;
  late Subscription initial;
  late Subscription replacement;
  late PingService ping;

  setUp(() {
    now = DateTime.utc(2026, 1, 1);
    initial = _subscription('first');
    replacement = _subscription('second');
    active = initial;
  });

  ServerListController createController({
    TcpPingProbe? tcpProbe,
    SmartSelectApiHandler? apiHandler,
    bool useProvider = true,
  }) {
    ping = PingService(
      tcpProbe: tcpProbe ?? (_, __, ___) async => _firstLatency,
      realDelayProbe: (_, __) async => throw StateError('Unexpected probe'),
      clock: () => now,
    );
    final controller = ServerListController(
      pingService: ping,
      scorer: SmartNodeScorer(
        pingService: ping,
        networkMemory: NetworkProfileMemory(
          fingerprintProvider: () async => 'test:synthetic',
        ),
        apiClient: SmartSelectApiClient(
          handler: apiHandler ?? (_) async => null,
        ),
      ),
      subscriptionProvider: useProvider ? () => active : null,
      clock: () => now,
    )..syncWithSubscription(initial);
    addTearDown(controller.dispose);
    return controller;
  }

  test('не переносит пинг и рекомендацию на равную по полям подписку',
      () async {
    final controller = createController();
    expect(initial, replacement);
    expect(initial.nodes.single, replacement.nodes.single);
    expect(await controller.selectSmartServer(), same(initial.nodes.single));
    expect(controller.latencyForNode('shared'), _firstLatency.inMilliseconds);
    final previousResult = controller.lastSmartResult;

    // Уведомления DI о загрузке/ошибке не меняют объект текущей подписки.
    controller.syncWithSubscription(initial);
    expect(controller.lastSmartResult, same(previousResult));
    expect(controller.latencyForNode('shared'), _firstLatency.inMilliseconds);

    active = replacement;
    controller.syncWithSubscription(replacement);

    expect(controller.allServers.single.node, same(replacement.nodes.single));
    expect(controller.allServers.single.latencyMs, isNull);
    expect(controller.latencyForNode('shared'), isNull);
    expect(controller.lastSmartResult, isNull);
  });

  test('старый замер не останавливает и не подменяет замер нового снимка',
      () async {
    final firstProbe = Completer<Duration?>();
    final secondProbe = Completer<Duration?>();
    final controller = createController(
      tcpProbe: (host, _, __) => host == initial.nodes.single.primaryAddress
          ? firstProbe.future
          : secondProbe.future,
    );
    final oldRefresh = controller.refreshLatencies();
    controller.syncWithSubscription(initial);
    expect(controller.isMeasuring, isTrue);

    active = replacement;
    controller.syncWithSubscription(replacement);
    final measuringAfterSwitch = controller.isMeasuring;
    final newRefresh = controller.refreshLatencies();
    firstProbe.complete(_firstLatency);
    await oldRefresh;
    final measuringAfterOld = controller.isMeasuring;
    final nodeAfterOld = controller.allServers.single.node;

    secondProbe.complete(_secondLatency);
    await newRefresh;

    expect(measuringAfterSwitch, isFalse);
    expect(measuringAfterOld, isTrue);
    expect(nodeAfterOld, same(replacement.nodes.single));
    expect(controller.isMeasuring, isFalse);
    expect(controller.latencyForNode('shared'), _secondLatency.inMilliseconds);
  });

  test('завершение умного выбора после удаления не возвращает старый узел',
      () async {
    initial = _subscription('first', smart: true);
    active = initial;
    final apiStarted = Completer<void>();
    final apiAnswer = Completer<SmartSelectApiResponse?>();
    final controller = createController(
      apiHandler: (_) {
        apiStarted.complete();
        return apiAnswer.future;
      },
    );

    final selection = controller.selectSmartServer(initial);
    await apiStarted.future;
    active = null;
    controller.syncWithSubscription(active);
    final measuringAfterRemoval = controller.isMeasuring;
    apiAnswer.complete(
      const SmartSelectApiResponse(serverId: 'shared'),
    );

    expect(await selection, isNull);
    expect(measuringAfterRemoval, isFalse);
    expect(controller.allServers, isEmpty);
    expect(controller.latencyForNode('shared'), isNull);
    expect(controller.lastSmartResult, isNull);
  });

  test('проверяет DI-снимок, если источник изменился до уведомления', () async {
    final probe = Completer<Duration?>();
    final controller = createController(tcpProbe: (_, __, ___) => probe.future);
    final selection = controller.selectSmartServer(initial);
    active = replacement;
    probe.complete(_firstLatency);

    expect(await selection, isNull);
    expect(controller.isMeasuring, isFalse);
    expect(controller.allServers.single.node, same(replacement.nodes.single));
    expect(controller.latencyForNode('shared'), isNull);
    expect(controller.lastSmartResult, isNull);
  });

  test('отклоняет явно переданный устаревший снимок при активном DI', () async {
    final controller = createController();
    active = replacement;
    controller.syncWithSubscription(replacement);

    expect(await controller.selectSmartServer(initial), isNull);
    await controller.refreshLatencies(subscription: initial);
    expect(controller.allServers.single.node, same(replacement.nodes.single));
    expect(controller.latencyForNode('shared'), isNull);
  });

  test('операции без DI используют последний явно синхронизированный снимок',
      () async {
    final controller = createController(useProvider: false);

    await controller.refreshLatencies();
    expect(controller.latencyForNode('shared'), _firstLatency.inMilliseconds);
    expect(await controller.selectSmartServer(), same(initial.nodes.single));
  });

  test('при удалении без DI явным sync инвалидирует незавершённый замер',
      () async {
    final probe = Completer<Duration?>();
    final controller = createController(
      tcpProbe: (_, __, ___) => probe.future,
      useProvider: false,
    );
    final refresh = controller.refreshLatencies(subscription: initial);
    controller.syncWithSubscription(null);
    probe.complete(_firstLatency);
    await refresh;

    expect(controller.isMeasuring, isFalse);
    expect(controller.allServers, isEmpty);
    expect(controller.latencyForNode('shared'), isNull);
  });

  test('пинг, достижимость и скоринг перестают читаться на границе TTL',
      () async {
    var probes = 0;
    final controller = createController(
      tcpProbe: (_, __, ___) async =>
          ++probes == 1 ? _firstLatency : _secondLatency,
    );
    await controller.refreshLatencies();
    now = now.add(ServerConstants.pingCacheTtl - const Duration(seconds: 1));
    expect(controller.latencyForNode('shared'), _firstLatency.inMilliseconds);
    expect(controller.filteredServers.single.reachable, isTrue);
    expect(controller.filteredServers.single.healthScore, isNotNull);
    await controller.refreshLatencies();
    expect(probes, 1);

    now = now.add(const Duration(seconds: 1));
    expect(controller.latencyForNode('shared'), isNull);
    expect(controller.allServers.single.measuredAt, isNull);
    expect(controller.filteredServers.single.reachable, isNull);
    expect(controller.filteredServers.single.healthScore, isNull);

    await controller.refreshLatencies();
    expect(probes, 2);
    expect(controller.latencyForNode('shared'), _secondLatency.inMilliseconds);
  });

  test('два одинаковых ID с разными адресами получают разные замеры', () async {
    initial = await SubscriptionParser.parse(
      jsonEncode({
        ...initial.toJson(),
        'nodes': [
          initial.nodes.single.toJson(),
          replacement.nodes.single.toJson(),
        ],
      }),
    );
    active = initial;
    final controller = createController(
      tcpProbe: (host, _, __) async =>
          host == 'first.example.test' ? _firstLatency : _secondLatency,
    );

    await controller.refreshLatencies();
    controller.syncWithSubscription(initial);

    expect(controller.allServers.map((server) => server.latencyMs), [24, 170]);
    expect(controller.latencyForNode('shared'), isNull);
    expect(controller.latencyForNodeInstance(initial.nodes.first), 24);
    expect(controller.latencyForNodeInstance(initial.nodes.last), 170);
    expect(controller.latencyForNodeInstance(replacement.nodes.single), isNull);
  });

  test('актуальная попытка без подходящего узла не показывает старые метрики',
      () async {
    var available = true;
    final controller = createController(
      tcpProbe: (_, __, ___) async => available ? _firstLatency : null,
    );
    expect(await controller.selectSmartServer(), same(initial.nodes.single));
    expect(controller.lastSmartResult, isNotNull);
    expect(controller.allServers.single.healthScore, isNotNull);
    expect(controller.latencyForNode('shared'), _firstLatency.inMilliseconds);

    available = false;
    // Сервис уже переснял замер, но предыдущие UI-метрики ещё внутри TTL.
    final latest =
        await ping.measureNode(initial.nodes.single, forceRefresh: true);
    expect(latest.isReachable, isFalse);
    expect(await controller.selectSmartServer(), isNull);
    expect(controller.lastSmartResult, isNull);
    expect(controller.allServers.single.healthScore, isNull);
    expect(controller.latencyForNode('shared'), isNull);
    expect(controller.isMeasuring, isFalse);
  });

  group('autoProtocolFor — «Авто» при подключении', () {
    late TestStorage storage;
    late NetworkRoamingController roaming;
    late NetworkProfileMemory memory;
    late ServerListController controller;
    late int tcpProbes;

    setUp(() async {
      storage = TestStorage();
      await storage.init();
      tcpProbes = 0;
      memory = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () async => 'wifi:home',
      );
      roaming = NetworkRoamingController(memory: memory);
      controller = ServerListController(
        pingService: PingService(
          tcpProbe: (_, __, ___) async {
            tcpProbes++;
            return _firstLatency;
          },
        ),
        scorer: SmartNodeScorer(
          pingService: PingService(
            tcpProbe: (_, __, ___) async => _firstLatency,
          ),
          networkMemory: memory,
          apiClient: SmartSelectApiClient(handler: (_) async => null),
        ),
        networkMemory: memory,
        roamingController: roaming,
      );
      addTearDown(controller.dispose);
    });

    Subscription multiNode({Map<String, dynamic>? hints}) =>
        Subscription.fromJson({
          'version': 2,
          'name': 'Synthetic',
          'nodes': [
            {
              ...validNode(id: 'multi'),
              'protocols': const [
                {'type': 'hysteria2', 'port': 443, 'priority': 1},
                {'type': 'vless', 'port': 443, 'priority': 2},
                {'type': 'naive', 'port': 8443, 'priority': 3},
              ],
            },
          ],
          if (hints != null) 'features': hints,
        });

    test('подсказка провайдера для текущей сети применяется', () async {
      await roaming.updateSnapshot(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:home',
          timestamp: DateTime.now(),
        ),
      );
      final sub = multiNode(
        hints: {
          'network_hints': {
            'rules': [
              {'network_type': 'wifi', 'recommended_protocol': 'naive'},
            ],
          },
        },
      );

      expect(
        await controller.autoProtocolFor(
          sub.nodes.single,
          subscription: sub,
        ),
        ProtocolType.naive,
      );
    });

    test('UDP-подсказка на сотовой при стелсе уступает TCP-каналу', () async {
      await roaming.updateSnapshot(
        NetworkSnapshot(
          kind: NetworkKind.cellular,
          fingerprint: 'cell:mts',
          timestamp: DateTime.now(),
        ),
      );
      final sub = multiNode(
        hints: {
          'network_hints': {
            'rules': [
              {'network_type': 'cellular', 'recommended_protocol': 'hysteria2'},
            ],
          },
        },
      );

      // Нет истории сети → первый TCP-канал (стелс по умолчанию включён).
      expect(
        await controller.autoProtocolFor(
          sub.nodes.single,
          subscription: sub,
        ),
        ProtocolType.vless,
      );
    });

    test('на сотовой со стелсом даже успешный Hysteria 2 уступает TCP',
        () async {
      await roaming.updateSnapshot(
        NetworkSnapshot(
          kind: NetworkKind.cellular,
          fingerprint: 'cell:mts',
          timestamp: DateTime.now(),
        ),
      );
      // В памяти сети был успешный UDP-канал без свежих сбоев: раньше
      // «Авто» выбирал его по базовому приоритету и мог попасть под глушение.
      await memory.recordSuccess(
        protocol: ProtocolType.hysteria2,
        fingerprint: 'cell:mts',
      );
      final sub = multiNode();

      expect(
        await controller.autoProtocolFor(
          sub.nodes.single,
          subscription: sub,
        ),
        ProtocolType.vless,
      );
    });

    test('память сети побеждает при отсутствии подсказки', () async {
      await roaming.updateSnapshot(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:home',
          timestamp: DateTime.now(),
        ),
      );
      await memory.recordSuccess(protocol: ProtocolType.naive);
      final sub = multiNode();

      expect(
        await controller.autoProtocolFor(
          sub.nodes.single,
          subscription: sub,
        ),
        ProtocolType.naive,
      );
    });

    test('без истории и подсказки — порядок провайдера (null)', () async {
      await roaming.updateSnapshot(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:home',
          timestamp: DateTime.now(),
        ),
      );

      expect(
        await controller.autoProtocolFor(
          multiNode().nodes.single,
          subscription: multiNode(),
        ),
        isNull,
      );
    });

    test('один канал — порядок не важен (null)', () async {
      final single = _subscription('first');
      expect(
        await controller.autoProtocolFor(
          single.nodes.single,
          subscription: single,
        ),
        isNull,
      );
    });

    test('Wi-Fi без истории и подсказки не тратит зонд протоколов', () async {
      await roaming.updateSnapshot(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:unknown',
          timestamp: DateTime.now(),
        ),
      );
      final sub = multiNode();

      expect(
        await controller.autoProtocolFor(
          sub.nodes.single,
          subscription: sub,
        ),
        isNull,
      );
      expect(tcpProbes, 0);
    });

    test('сохранённый UDP-протокол выбирается без TCP-зонда', () async {
      await roaming.updateSnapshot(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:home',
          timestamp: DateTime.now(),
        ),
      );
      await memory.recordSuccess(protocol: ProtocolType.hysteria2);
      final sub = multiNode();

      expect(
        await controller.autoProtocolFor(
          sub.nodes.single,
          subscription: sub,
        ),
        ProtocolType.hysteria2,
      );
      expect(tcpProbes, 0);
    });

    test('сотовая со стелсом и одним TCP-каналом не ждёт TCP-зонд', () async {
      await roaming.updateSnapshot(
        NetworkSnapshot(
          kind: NetworkKind.cellular,
          fingerprint: 'cell:new',
          timestamp: DateTime.now(),
        ),
      );
      final sub = Subscription.fromJson({
        'version': 2,
        'name': 'Synthetic',
        'nodes': [
          {
            ...validNode(id: 'multi'),
            'protocols': const [
              {'type': 'hysteria2', 'port': 443, 'priority': 1},
              {'type': 'vless', 'port': 443, 'priority': 2},
            ],
          },
        ],
      });

      expect(
        await controller.autoProtocolFor(
          sub.nodes.single,
          subscription: sub,
        ),
        ProtocolType.vless,
      );
      expect(tcpProbes, 0);
    });

    test('сохранённый TCP-протокол при единственном TCP выбирается без зонда',
        () async {
      await roaming.updateSnapshot(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:home',
          timestamp: DateTime.now(),
        ),
      );
      await memory.recordSuccess(protocol: ProtocolType.naive);
      final sub = Subscription.fromJson({
        'version': 2,
        'name': 'Synthetic',
        'nodes': [
          {
            ...validNode(id: 'multi'),
            'protocols': const [
              {'type': 'hysteria2', 'port': 443, 'priority': 1},
              {'type': 'naive', 'port': 8443, 'priority': 3},
            ],
          },
        ],
      });

      expect(
        await controller.autoProtocolFor(
          sub.nodes.single,
          subscription: sub,
        ),
        ProtocolType.naive,
      );
      expect(tcpProbes, 0);
    });
  });

  group('allSubscriptionsProvider (дополнительные провайдеры)', () {
    test(
        'разрешает selectSmartServer для дополнительного провайдера и отсекает удалённые',
        () async {
      final primary = _subscription('primary', smart: true);
      final extra = _subscription('extra', smart: true);
      final removed = _subscription('removed', smart: true);
      final known = <Subscription>[primary, extra];

      final controller = ServerListController(
        pingService: PingService(
          tcpProbe: (_, __, ___) async => _firstLatency,
          realDelayProbe: (_, __) async => _firstLatency,
        ),
        scorer: SmartNodeScorer(
          pingService: PingService(
            tcpProbe: (_, __, ___) async => _firstLatency,
            realDelayProbe: (_, __) async => _firstLatency,
          ),
          networkMemory: NetworkProfileMemory(
            fingerprintProvider: () async => 'test',
          ),
          apiClient: SmartSelectApiClient(handler: (_) async => null),
        ),
        subscriptionProvider: () => primary,
        allSubscriptionsProvider: () => known,
      );
      addTearDown(controller.dispose);

      // Дополнительный провайдер поддерживается, а не отбрасывается из-за primary.
      expect(
        await controller.selectSmartServer(extra),
        same(extra.nodes.single),
      );
      // Удалённый/чужой снимок всё ещё отклоняется.
      expect(await controller.selectSmartServer(removed), isNull);
    });
  });
}

Subscription _subscription(String host, {bool smart = false}) => Subscription(
      version: 2,
      name: 'Synthetic',
      nodes: [
        SubscriptionNode.fromJson({
          'id': 'shared',
          'name': 'Node',
          'domains': [
            {'address': '$host.example.test'},
          ],
          'protocols': const [
            {'type': 'vless', 'port': 443},
          ],
        }),
      ],
      branding: smart
          ? const SubscriptionBranding(smartSelectionUrl: _smartUrl)
          : null,
    );
