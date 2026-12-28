import 'dart:async';

import 'package:fetu/core/constants/server_constants.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/models/node_health_score.dart';
import 'package:fetu/features/servers/models/smart_select_api.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/server_list_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/servers/services/smart_select_api_client.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/models/subscription_cascade.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';

/// Заглушка API-клиента: отвечает фиксированным ответом или бросает
/// исключение (эмуляция недоступности бэкенда).
SmartSelectApiClient _apiClient(
  Future<SmartSelectApiResponse?> Function(SmartSelectApiRequest) handler,
) =>
    SmartSelectApiClient(handler: handler);

SmartSelectApiResponse _response(String serverId, {String? protocol}) =>
    SmartSelectApiResponse(serverId: serverId, protocol: protocol);

void main() {
  group('PingService (кэширование 5 минут)', () {
    test('кэширует замер на 5 минут и обновляет после истечения TTL', () async {
      var now = DateTime(2026, 11, 23, 9, 0);
      var tcpCalls = 0;
      final service = PingService(
        clock: () => now,
        tcpProbe: (host, port, _) async {
          tcpCalls++;
          return Duration(milliseconds: 30 + tcpCalls * 5);
        },
      );

      final node = SubscriptionNode.fromJson(validNode(id: 'nl-1'));

      final first = await service.measureNode(node);
      expect(first.latencyMs, 35);
      expect(tcpCalls, 1);

      // Через 4 минуты — возвращается значение из кэша.
      now = now.add(const Duration(minutes: 4));
      final cached = await service.measureNode(node);
      expect(cached.latencyMs, 35);
      expect(tcpCalls, 1);

      // Через 5 минут — выполняется новый замер.
      now = now.add(const Duration(minutes: 1));
      final refreshed = await service.measureNode(node);
      expect(refreshed.latencyMs, 40);
      expect(tcpCalls, 2);
    });

    test('старый замер не перезаписывает кэш после нового замера', () async {
      final firstProbe = Completer<Duration?>();
      var calls = 0;
      final service = PingService(
        tcpProbe: (_, __, ___) => ++calls == 1
            ? firstProbe.future
            : Future.value(const Duration(milliseconds: 20)),
      );
      final node = SubscriptionNode.fromJson(validNode(id: 'shared'));

      final first = service.measureNode(node);
      expect(
        (await service.measureNode(node, forceRefresh: true)).latencyMs,
        20,
      );
      firstProbe.complete(const Duration(milliseconds: 180));
      expect((await first).latencyMs, 180);
      expect(service.getCached(node)?.latencyMs, 20);
    });

    test('просроченные записи удаляются из кэша при новой записи', () async {
      var now = DateTime(2026, 11, 23, 9, 0);
      final service = PingService(
        clock: () => now,
        tcpProbe: (_, __, ___) async => const Duration(milliseconds: 25),
      );
      final first = SubscriptionNode.fromJson(validNode(id: 'a'));
      final second = SubscriptionNode.fromJson(validNode(id: 'b'));

      await service.measureNode(first);
      expect(service.cachedEntryCount, 1);

      now = now.add(const Duration(minutes: 6));
      await service.measureNode(second);
      expect(service.cachedEntryCount, 1);
      expect(service.getCached(first), isNull);
    });

    test('замер, начатый до очистки, не наполняет кэш заново', () async {
      final probe = Completer<Duration?>();
      final service = PingService(tcpProbe: (_, __, ___) => probe.future);
      final node = SubscriptionNode.fromJson(validNode(id: 'pending'));

      final pending = service.measureNode(node);
      service.clearCache();
      probe.complete(const Duration(milliseconds: 180));
      await pending;

      expect(service.getCached(node), isNull);
    });

    test('TCP-зонд пропускает UDP и пробует разные резервные порты', () async {
      final tried = <int>[];
      final timeouts = <Duration>[];
      final service = PingService(
        tcpProbe: (_, port, timeout) async {
          tried.add(port);
          timeouts.add(timeout);
          return port == 8443 ? const Duration(milliseconds: 50) : null;
        },
      );
      final node = SubscriptionNode.fromJson({
        ...validNode(),
        'protocols': const [
          {'type': 'hysteria2', 'port': 10443, 'priority': 1},
          {'type': 'vless', 'port': 443, 'priority': 2},
          {'type': 'naive', 'port': 443, 'priority': 3},
          {'type': 'mieru', 'port': 8443, 'priority': 4},
        ],
      });

      expect((await service.measureNode(node)).latencyMs, 50);
      expect(tried, [443, 8443]);
      expect(
        timeouts.first,
        lessThanOrEqualTo(ServerConstants.tcpPingTimeout ~/ 2),
      );
    });

    test('очистка останавливает и ожидающие в очереди пробы', () async {
      final probe = Completer<Duration?>();
      final calls = <String>[];
      final service = PingService(
        tcpProbe: (host, _, __) {
          calls.add(host);
          return probe.future;
        },
      );
      const concurrent = ServerConstants.maxConcurrentProbes;
      final nodes = List.generate(
        concurrent + 1,
        (i) => SubscriptionNode.fromJson({
          ...validNode(id: 'node-$i'),
          'domains': [
            {'address': 'node-$i.example'},
          ],
        }),
      );
      final measuring = service.measureAll(nodes);
      expect(calls, hasLength(concurrent));
      service.clearCache();
      probe.complete(const Duration(milliseconds: 50));

      expect(await measuring, isEmpty);
      expect(calls, hasLength(concurrent));
      expect(nodes.map(service.getCached), everyElement(isNull));
    });

    test('TCP-рукопожатие переиспользуется между пингом и выбором протокола',
        () async {
      var now = DateTime(2026, 11, 23, 9, 0);
      var calls = 0;
      final service = PingService(
        clock: () => now,
        tcpProbe: (_, __, ___) async {
          calls++;
          return const Duration(milliseconds: 40);
        },
      );
      final node = SubscriptionNode.fromJson({
        ...validNode(),
        'protocols': const [
          {'type': 'vless', 'port': 443, 'priority': 1},
        ],
      });

      expect((await service.measureNode(node)).latencyMs, 40);
      expect(calls, 1);

      // В пределах TTL тот же host:port не пробуется повторно.
      final rtts = await service.measureProtocols(node);
      expect(rtts[ProtocolType.vless], 40);
      expect(calls, 1);

      // После истечения короткого TTL рукопожатие выполняется заново.
      now = now.add(ServerConstants.endpointRttCacheTtl);
      await service.measureProtocols(node);
      expect(calls, 2);
    });

    test('forceRefresh игнорирует кэш TCP-рукопожатий', () async {
      var calls = 0;
      final service = PingService(
        clock: () => DateTime(2026, 11, 23, 9, 0),
        tcpProbe: (_, __, ___) async {
          calls++;
          return const Duration(milliseconds: 30);
        },
      );
      final node = SubscriptionNode.fromJson({
        ...validNode(),
        'protocols': const [
          {'type': 'vless', 'port': 443, 'priority': 1},
        ],
      });

      await service.measureNode(node);
      await service.measureNode(node, forceRefresh: true);
      expect(calls, 2);
    });

    test('clearCache сбрасывает кэш TCP-рукопожатий', () async {
      var calls = 0;
      final service = PingService(
        tcpProbe: (_, __, ___) async {
          calls++;
          return const Duration(milliseconds: 30);
        },
      );
      final node = SubscriptionNode.fromJson({
        ...validNode(),
        'protocols': const [
          {'type': 'vless', 'port': 443, 'priority': 1},
        ],
      });

      await service.measureNode(node);
      expect(calls, 1);
      service.clearCache();
      await service.measureProtocols(node);
      expect(calls, 2);
    });

    test('рукопожатие, начатое до очистки, не наполняет кэш заново', () async {
      final probe = Completer<Duration?>();
      var calls = 0;
      final service = PingService(
        tcpProbe: (_, __, ___) {
          calls++;
          return probe.future;
        },
      );
      final node = SubscriptionNode.fromJson({
        ...validNode(),
        'protocols': const [
          {'type': 'vless', 'port': 443, 'priority': 1},
        ],
      });

      final pending = service.measureProtocols(node);
      service.clearCache();
      probe.complete(const Duration(milliseconds: 30));
      await pending;

      await service.measureProtocols(node);
      expect(calls, 2);
    });

    test('probeRealDelay204 использует переданный HTTP-204 зонд', () async {
      final service = PingService(
        realDelayProbe: (_, __) async => const Duration(milliseconds: 77),
      );
      final delay = await service.probeRealDelay204();
      expect(delay, const Duration(milliseconds: 77));
    });
  });

  group('NodeHealthScore и SmartNodeScorer', () {
    test('штрафует потерю пакетов >15% и проваленный payload-зонд до score=0',
        () {
      final blockedLoss = NodeHealthScore.calculate(
        realDelayMs: 25,
        packetLossPercent: 20,
      );
      expect(blockedLoss.score, 0);
      expect(blockedLoss.isBlocked, isTrue);

      final blockedPayload = NodeHealthScore.calculate(
        realDelayMs: 25,
        payloadProbePassed: false,
      );
      expect(blockedPayload.score, 0);
      expect(blockedPayload.isBlocked, isTrue);
    });

    test('выбирает узел по минимальной задержке и учитывает память сети',
        () async {
      final storage = TestStorage();
      await storage.init();
      final memory = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () async => 'wifi:home',
      );
      await memory.recordSuccess(protocol: ProtocolType.hysteria2);

      final pingService = PingService(
        tcpProbe: (host, _, __) async {
          if (host.contains('fast')) return const Duration(milliseconds: 20);
          return const Duration(milliseconds: 180);
        },
      );
      final scorer = SmartNodeScorer(
        pingService: pingService,
        networkMemory: memory,
        apiClient: _apiClient((_) async => null),
      );

      final slowNode = SubscriptionNode.fromJson({
        ...validNode(id: 'slow'),
        'name': 'Slow',
        'domains': const [
          {'address': 'slow.vpn.com', 'priority': 1, 'status': 'active'},
        ],
      });
      final fastNode = SubscriptionNode.fromJson({
        ...validNode(id: 'fast'),
        'name': 'Fast',
        'domains': const [
          {'address': 'fast.vpn.com', 'priority': 1, 'status': 'active'},
        ],
      });

      final result = await scorer.selectBestNode([slowNode, fastNode]);
      expect(result, isNotNull);
      expect(result!.server.id, 'fast');
      expect(result.fromProviderApi, isFalse);
      expect(result.server.healthScore!.networkMemoryBonus, greaterThan(0));
    });

    test('медленный, но доступный узел остаётся кандидатом даже с нулём баллов',
        () async {
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (_, __, ___) async => const Duration(seconds: 1),
        ),
      );
      final node = SubscriptionNode.fromJson(validNode());

      final result = await scorer.selectBestNode([node]);
      expect(result?.server.node, same(node));
      expect(result?.server.healthScore?.score, 0);
    });

    test('прямой отрицательный замер не отменяет выбор каскада провайдером',
        () async {
      final scorer = SmartNodeScorer(
        pingService: PingService(tcpProbe: (_, __, ___) async => null),
        apiClient: _apiClient((_) async => _response('exit')),
      );
      final node = SubscriptionNode.fromJson(validNode(id: 'exit'));
      final cascade = SubscriptionCascade.fromJson({
        'enabled': true,
        'relays': [
          {
            ...validNode(id: 'relay'),
            'attached_exit_nodes': const ['exit'],
          },
        ],
      });

      expect(await scorer.selectBestNode([node], cascade: cascade), isNull);
      final result = await scorer.selectBestNode(
        [node],
        cascade: cascade,
        smartSelectionUrl: 'https://api.example/smart',
      );
      expect(result?.server.node, same(node));
      expect(result?.fromProviderApi, isTrue);
      expect(result?.server.latencyMs, isNull);
    });

    test('не рекомендует сервер, если нет ни одного подходящего замера',
        () async {
      final scorer = SmartNodeScorer(
        pingService: PingService(tcpProbe: (_, __, ___) async => null),
        apiClient: _apiClient((_) async => _response('offline')),
      );
      final node = SubscriptionNode.fromJson(validNode(id: 'offline'));

      expect(await scorer.selectBestNode([node]), isNull);
      expect(
        await scorer.selectBestNode(
          [node],
          smartSelectionUrl: 'https://api.example/smart',
        ),
        isNull,
      );
    });

    test('не смешивает замеры двух записей с одинаковыми ID и именем',
        () async {
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (host, _, __) async =>
              Duration(milliseconds: host == 'fast.example' ? 20 : 180),
        ),
        apiClient: _apiClient((_) async => _response('shared')),
      );
      SubscriptionNode node(String host) => SubscriptionNode.fromJson({
            ...validNode(id: 'shared'),
            'domains': [
              {'address': host, 'type': 'domain', 'status': 'active'},
            ],
          });
      final slow = node('slow.example');
      final fast = node('fast.example');
      final result = await scorer.selectBestNode(
        [slow, fast],
        smartSelectionUrl: 'https://api.example/smart',
      );

      expect(result, isNotNull);
      expect(result!.scoredServers.map((info) => info.latencyMs), [180, 20]);
      expect(result.server.node, same(fast));
      // C13: при дубликатах id ответ провайдера применяется к лучшему узлу.
      expect(result.fromProviderApi, isTrue);
    });

    test('использует ответ smart_selection_url провайдера и fallback при сбое',
        () async {
      final pingService = PingService(
        tcpProbe: (_, __, ___) async => const Duration(milliseconds: 50),
      );
      final storage = TestStorage();
      await storage.init();
      final memory = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () async => 'cell:mts',
      );
      final apiScorer = SmartNodeScorer(
        pingService: pingService,
        networkMemory: memory,
        apiClient: _apiClient(
          (_) async => const SmartSelectApiResponse(
            serverId: 'de-2',
            protocol: 'naive',
            reasonText: 'Свободнее на 40%',
          ),
        ),
      );

      final nodes = [
        SubscriptionNode.fromJson(validNode(id: 'de-1')),
        SubscriptionNode.fromJson(validNode(id: 'de-2')),
      ];

      final apiResult = await apiScorer.selectBestNode(
        nodes,
        smartSelectionUrl: 'https://api.example/smart',
      );
      expect(apiResult!.server.id, 'de-2');
      expect(apiResult.fromProviderApi, isTrue);
      // Подсказка протокола поддерживается узлом → передаётся клиенту.
      expect(apiResult.protocolHint, ProtocolType.naive);
      expect(apiResult.reasonText, 'Свободнее на 40%');

      final fallbackScorer = SmartNodeScorer(
        pingService: pingService,
        networkMemory: memory,
        apiClient: _apiClient((_) async => throw StateError('API down')),
      );
      final fallbackResult = await fallbackScorer.selectBestNode(
        nodes,
        smartSelectionUrl: 'https://api.example/smart',
      );
      expect(fallbackResult!.fromProviderApi, isFalse);
      expect(fallbackResult.server.id, 'de-1');
      expect(fallbackResult.protocolHint, isNull);
      expect(fallbackResult.reasonText, isNull);
    });

    test('неподдерживаемая узлом подсказка протокола игнорируется', () async {
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (_, __, ___) async => const Duration(milliseconds: 50),
        ),
        apiClient: _apiClient(
          (_) async => const SmartSelectApiResponse(
            serverId: 'de-1',
            protocol: 'amneziaWg',
          ),
        ),
      );
      final node = SubscriptionNode.fromJson(validNode(id: 'de-1'));

      final result = await scorer.selectBestNode(
        [node],
        smartSelectionUrl: 'https://api.example/smart',
      );
      expect(result!.fromProviderApi, isTrue);
      expect(result.protocolHint, isNull);
    });
  });

  group('ServerListController и ServerListService', () {
    test('фильтрует, сортирует и обновляет задержки с сохранением кэша',
        () async {
      final storage = TestStorage();
      await storage.init();
      final memory = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () async => 'wifi:office',
      );
      final pingService = PingService(
        tcpProbe: (host, _, __) async => host.contains('de')
            ? const Duration(milliseconds: 35)
            : const Duration(milliseconds: 90),
      );
      final scorer = SmartNodeScorer(
        pingService: pingService,
        networkMemory: memory,
      );
      final sub = Subscription.fromJson({
        ...minimalSubscription(
          nodes: [
            {
              ...validNode(id: 'jp-1'),
              'name': 'Tokyo-01',
              'country': 'JP',
              'domains': [
                {'address': 'jp.vpn.com', 'priority': 1, 'status': 'active'},
              ],
            },
            {
              ...validNode(id: 'de-1'),
              'name': 'Berlin-01',
              'country': 'DE',
              'domains': [
                {'address': 'de.vpn.com', 'priority': 1, 'status': 'active'},
              ],
            },
          ],
        ),
      });

      final controller = ServerListController(
        pingService: pingService,
        scorer: scorer,
        networkMemory: memory,
        subscriptionProvider: () => sub,
      );
      addTearDown(controller.dispose);

      controller.syncWithSubscription(sub);
      await controller.refreshLatencies(subscription: sub);

      controller.setSortOrder(ServerSortOrder.lowestLatency);
      expect(controller.filteredServers.first.id, 'de-1');

      controller.setCountryFilter('JP');
      expect(controller.filteredServers.map((s) => s.id), ['jp-1']);

      controller.setCountryFilter('JP');
      controller.setSearchQuery('berlin');
      expect(controller.filteredServers.map((s) => s.id), ['de-1']);
    });
  });

  test('при дубликатах id ответ провайдера выбирает лучший узел (C13)',
      () async {
    // Два узла с одинаковым id, но разными адресами и разной задержкой.
    final slow = SubscriptionNode.fromJson({
      ...validNode(id: 'dup'),
      'domains': const [
        {'address': 'slow.example.com', 'priority': 1, 'type': 'domain'},
      ],
    });
    final fast = SubscriptionNode.fromJson({
      ...validNode(id: 'dup'),
      'domains': const [
        {'address': 'fast.example.com', 'priority': 1, 'type': 'domain'},
      ],
    });
    final scorer = SmartNodeScorer(
      pingService: PingService(
        tcpProbe: (host, _, __) async => host == 'fast.example.com'
            ? const Duration(milliseconds: 20)
            : const Duration(milliseconds: 300),
      ),
      apiClient: _apiClient((_) async => _response('dup')),
    );

    final result = await scorer.selectBestNode(
      [slow, fast],
      smartSelectionUrl: 'https://api.example/smart',
    );

    expect(result, isNotNull);
    expect(result!.fromProviderApi, isTrue);
    expect(result.server.node.primaryAddress, 'fast.example.com');

    // Порядок входа не меняет выбор.
    final reversed = await scorer.selectBestNode(
      [fast, slow],
      smartSelectionUrl: 'https://api.example/smart',
    );
    expect(reversed?.server.node.primaryAddress, 'fast.example.com');
  });
}
