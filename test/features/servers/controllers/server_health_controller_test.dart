import 'dart:async';

import 'package:fetu/features/servers/controllers/server_health_controller.dart';
import 'package:fetu/features/servers/models/server_health.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';

Map<String, dynamic> _tcpNode(String id, String host) => {
      ...validNode(id: id),
      'name': id,
      'domains': [
        {
          'address': host,
          'priority': 1,
          'type': 'domain',
          'status': 'active',
        },
      ],
    };

Map<String, dynamic> _tlsOnlyNode(String id, String host) {
  final base = _tcpNode(id, host);
  final protocols = (base['protocols'] as List)
      .cast<Map<String, dynamic>>()
      .where((p) => p['type'] == 'vless')
      .toList();
  return {...base, 'protocols': protocols};
}

Future<Duration?> _okTls(
  String host,
  int port,
  String? sni,
  Duration timeout,
) async =>
    const Duration(milliseconds: 42);

void main() {
  test('проверка помечает отвечающие, молчащие и UDP-only узлы', () async {
    final probed = <String>[];
    final ping = PingService(
      tcpProbe: (host, port, timeout) async {
        probed.add(host);
        if (host == 'ok.example') return const Duration(milliseconds: 42);
        return null;
      },
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
    );
    addTearDown(controller.dispose);

    final ok = SubscriptionNode.fromJson(_tcpNode('ok', 'ok.example'));
    final dead = SubscriptionNode.fromJson(_tcpNode('dead', 'dead.example'));
    final udp = SubscriptionNode.fromJson(udpOnlyNode());

    final future = controller.checkServers(
      ownerKey: 'main',
      nodes: [ok, dead, udp],
    );
    final initial = controller.reportFor('main')!;
    expect(initial.inProgress, isTrue);
    expect(initial.resultFor(ok)!.state, ServerHealthState.checking);
    expect(initial.resultFor(dead)!.state, ServerHealthState.checking);
    expect(initial.resultFor(udp)!.state, ServerHealthState.unsupported);

    await future;
    final report = controller.reportFor('main')!;
    expect(report.inProgress, isFalse);
    expect(report.checkedAt, isNotNull);
    expect(report.resultFor(ok)!.state, ServerHealthState.reachable);
    expect(report.resultFor(ok)!.latencyMs, 42);
    expect(report.resultFor(dead)!.state, ServerHealthState.unreachable);
    expect(report.resultFor(udp)!.state, ServerHealthState.unsupported);
    expect(probed, containsAll(<String>['ok.example', 'dead.example']));
    expect(probed.any((host) => host.contains('hysteria')), isFalse);

    // Копия того же узла после обновления подписки сохраняет свежий результат,
    // а узел с другим адресом — нет.
    final freshCopy = SubscriptionNode.fromJson(_tcpNode('ok', 'ok.example'));
    final movedNode =
        SubscriptionNode.fromJson(_tcpNode('ok', 'moved.example'));
    expect(report.resultFor(freshCopy)?.state, ServerHealthState.reachable);
    expect(report.resultFor(movedNode), isNull);
  });

  test('устаревшие результаты скрываются по истечении TTL', () async {
    var now = DateTime.utc(2026, 12, 25, 12);
    final ping = PingService(
      tcpProbe: (host, port, timeout) async => const Duration(milliseconds: 10),
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
      resultTtl: const Duration(minutes: 10),
      clock: () => now,
    );
    addTearDown(controller.dispose);
    final node = SubscriptionNode.fromJson(_tcpNode('ok', 'ok.example'));

    await controller.checkServers(ownerKey: 'main', nodes: [node]);
    expect(
      controller.reportFor('main')?.resultFor(node, now: now)?.state,
      ServerHealthState.reachable,
    );

    now = now.add(const Duration(minutes: 11));
    expect(controller.reportFor('main'), isNull);
    controller.pruneExpired();
    expect(controller.reportFor('main'), isNull);
  });

  test('TLS-сброс помечает узел недоступным даже при открытом TCP-порте',
      () async {
    final ping = PingService(
      tcpProbe: (host, port, timeout) async => const Duration(milliseconds: 12),
    );
    String? capturedSni;
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: (host, port, sni, timeout) async {
        capturedSni = sni;
        return null;
      },
    );
    addTearDown(controller.dispose);
    final node =
        SubscriptionNode.fromJson(_tlsOnlyNode('reality', 'edge.example'));

    await controller.checkServers(ownerKey: 'main', nodes: [node]);
    final result = controller.reportFor('main')!.resultFor(node)!;
    expect(capturedSni, isNotNull);
    expect(result.state, ServerHealthState.unreachable);
    expect(result.method, ServerHealthMethod.tls);
  });

  test('при активном VPN проверка идёт только в обход туннеля', () async {
    var directTcpCalls = 0;
    var bypassCalls = 0;
    final ping = PingService(
      tcpProbe: (host, port, timeout) async {
        directTcpCalls++;
        return const Duration(milliseconds: 10);
      },
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
      isTunnelActive: () => true,
      bypassTcpProbe: (host, port, timeout) async {
        bypassCalls++;
        return host == 'ok.example';
      },
    );
    addTearDown(controller.dispose);
    final ok = SubscriptionNode.fromJson(_tcpNode('ok', 'ok.example'));
    final blocked =
        SubscriptionNode.fromJson(_tcpNode('blocked', 'blocked.example'));

    await controller.checkServers(ownerKey: 'main', nodes: [ok, blocked]);
    final report = controller.reportFor('main')!;
    expect(directTcpCalls, 0);
    expect(bypassCalls, greaterThanOrEqualTo(2));
    expect(report.resultFor(ok)!.state, ServerHealthState.reachable);
    // Для доменного узла проверен только TCP-обход (без TLS bypass).
    expect(report.resultFor(ok)!.method, ServerHealthMethod.tcp);
    expect(report.resultFor(blocked)!.state, ServerHealthState.unreachable);
  });

  test('реальный исход подключения обновляет даже UDP-only узел', () async {
    final ping = PingService(
      tcpProbe: (host, port, timeout) async => null,
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
    );
    addTearDown(controller.dispose);
    final udp = SubscriptionNode.fromJson(udpOnlyNode(id: 'udp-1'));

    controller
      ..registerNodes('main', [udp])
      ..recordNodeOutcome(
        nodeId: 'udp-1',
        nodeAddress: udp.primaryAddress ?? '',
        reachable: false,
      );

    final result = controller.reportFor('main')!.resultFor(udp)!;
    expect(result.state, ServerHealthState.unreachable);
    expect(result.method, ServerHealthMethod.liveConnection);
  });

  test('повторный вызов во время проверки не запускает вторую волну', () async {
    final gate = Completer<Duration?>();
    final ping = PingService(
      tcpProbe: (host, port, timeout) => gate.future,
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
    );
    addTearDown(controller.dispose);
    final node = SubscriptionNode.fromJson(_tcpNode('ok', 'ok.example'));

    final first = controller.checkServers(ownerKey: 'main', nodes: [node]);
    final second = controller.checkServers(ownerKey: 'main', nodes: [node]);
    expect(identical(first, second), isTrue);
    expect(controller.isChecking('main'), isTrue);
    expect(controller.isCheckingAny, isTrue);
    expect(controller.reportFor('main')!.inProgress, isTrue);

    gate.complete(const Duration(milliseconds: 15));
    await first;
    expect(controller.isCheckingAny, isFalse);
    expect(
      controller.reportFor('main')!.resultFor(node)!.state,
      ServerHealthState.reachable,
    );
    expect(controller.reportFor('main')!.inProgress, isFalse);
  });

  test('checkAll проверяет всех провайдеров и сообщает один итог', () async {
    final ping = PingService(
      tcpProbe: (host, port, timeout) async => const Duration(milliseconds: 5),
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
    );
    addTearDown(controller.dispose);
    final first = SubscriptionNode.fromJson(_tcpNode('one', 'one.example'));
    final second = SubscriptionNode.fromJson(_tcpNode('two', 'two.example'));
    var notifications = 0;
    controller.addListener(() => notifications++);

    await controller.checkAll({
      'main': [first],
      'extra': [second],
    });

    expect(
      controller.reportFor('main')!.resultFor(first)!.state,
      ServerHealthState.reachable,
    );
    expect(
      controller.reportFor('extra')!.resultFor(second)!.state,
      ServerHealthState.reachable,
    );
    expect(notifications, greaterThan(1));
  });

  test('смена списка узлов останавливает старые TCP-зонды', () async {
    final gate = Completer<Duration?>();
    final probed = <String>[];
    final ping = PingService(
      tcpProbe: (host, port, timeout) {
        probed.add('$host:$port');
        if (host == 'old.example' && probed.length == 1) return gate.future;
        return Future<Duration?>.value();
      },
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
    );
    addTearDown(controller.dispose);
    final oldNode = SubscriptionNode.fromJson(_tcpNode('old', 'old.example'));
    final freshNode =
        SubscriptionNode.fromJson(_tcpNode('fresh', 'fresh.example'));

    final first = controller.checkServers(
      ownerKey: 'main',
      nodes: [oldNode],
    );
    for (var i = 0; i < 100 && probed.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    expect(probed, hasLength(1));

    await controller.checkServers(ownerKey: 'main', nodes: [freshNode]);
    gate.complete(null);
    await first;

    expect(
      probed.where((entry) => entry.startsWith('old.example:')),
      hasLength(1),
      reason: 'старая проверка не продолжает перебор портов после смены списка',
    );
  });

  test('прогресс проверки объединяет уведомления UI', () async {
    final ping = PingService(
      tcpProbe: (host, port, timeout) async => const Duration(milliseconds: 1),
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
    );
    addTearDown(controller.dispose);
    final nodes = [
      for (var i = 0; i < 20; i++)
        SubscriptionNode.fromJson(_tcpNode('n$i', 'n$i.example')),
    ];
    var notifications = 0;
    controller.addListener(() => notifications++);

    await controller.checkServers(ownerKey: 'main', nodes: nodes);

    expect(controller.reportFor('main')!.inProgress, isFalse);
    expect(notifications, lessThan(5));
  });

  test('checkAll соблюдает общий лимит и проверяет видимых провайдеров первыми',
      () async {
    var active = 0;
    var peakActive = 0;
    final started = <String>[];
    final gates = <String, Completer<Duration?>>{};
    final ping = PingService(
      tcpProbe: (host, port, timeout) {
        active++;
        if (active > peakActive) peakActive = active;
        started.add(host);
        final gate = Completer<Duration?>();
        gates[host] = gate;
        return gate.future.whenComplete(() => active--);
      },
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
      maxGlobalConcurrent: 2,
    );
    addTearDown(controller.dispose);

    final bgNodes = [
      for (var i = 0; i < 3; i++)
        SubscriptionNode.fromJson(_tcpNode('bg-$i', 'bg$i.example')),
    ];
    final visNodes = [
      for (var i = 0; i < 3; i++)
        SubscriptionNode.fromJson(_tcpNode('vis-$i', 'vis$i.example')),
    ];

    final allDone = controller.checkAll(
      {'bg': bgNodes, 'vis': visNodes},
      priorityOwners: {'vis'},
    );
    await Future<void>.delayed(Duration.zero);
    expect(peakActive, 2);
    expect(started, ['vis0.example', 'vis1.example']);

    // Завершаем видимых по одному — третий видимый узел должен пройти раньше фоновых.
    gates.remove('vis0.example')!.complete(const Duration(milliseconds: 10));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(started[2], 'vis2.example');
    expect(peakActive, 2);

    while (gates.isNotEmpty) {
      final pending = gates.values.toList();
      gates.clear();
      for (final gate in pending) {
        gate.complete(const Duration(milliseconds: 10));
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await allDone;
    expect(peakActive, 2);
    expect(started.take(3), ['vis0.example', 'vis1.example', 'vis2.example']);
    expect(controller.reportFor('bg')!.inProgress, isFalse);
    expect(controller.reportFor('vis')!.inProgress, isFalse);
  });

  test('reuseIfFreshWithin пропускает свежие узлы, но не при смене режима VPN',
      () async {
    var now = DateTime.utc(2026, 12, 25, 12);
    var tunnelActive = false;
    var directProbes = 0;
    var bypassProbes = 0;
    final ping = PingService(
      tcpProbe: (host, port, timeout) async {
        directProbes++;
        return const Duration(milliseconds: 12);
      },
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
      isTunnelActive: () => tunnelActive,
      bypassTcpProbe: (host, port, timeout) async {
        bypassProbes++;
        return true;
      },
      clock: () => now,
    );
    addTearDown(controller.dispose);
    final node = SubscriptionNode.fromJson(_tcpNode('ok', 'ok.example'));

    await controller.checkAll(
      {
        'main': [node],
      },
      reuseIfFreshWithin: const Duration(minutes: 2),
    );
    expect(directProbes, 1);

    // Через 1 минуту массовое обновление переиспользует свежий результат.
    now = now.add(const Duration(minutes: 1));
    await controller.checkAll(
      {
        'main': [node],
      },
      reuseIfFreshWithin: const Duration(minutes: 2),
    );
    expect(directProbes, 1);

    // Ручная проверка (без reuseIfFreshWithin) всегда перепроверяет с нуля.
    await controller.checkServers(ownerKey: 'main', nodes: [node]);
    expect(directProbes, 2);

    // После включения VPN старый прямой замер не переиспользуется.
    tunnelActive = true;
    await controller.checkAll(
      {
        'main': [node],
      },
      reuseIfFreshWithin: const Duration(minutes: 2),
    );
    expect(bypassProbes, greaterThanOrEqualTo(1));
  });

  test('dispose отпускает ожидающие задачи в очереди без зависания', () async {
    final gate = Completer<Duration?>();
    final ping = PingService(
      tcpProbe: (host, port, timeout) => gate.future,
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
      maxGlobalConcurrent: 1,
    );
    final nodes = [
      for (var i = 0; i < 4; i++)
        SubscriptionNode.fromJson(_tcpNode('d$i', 'd$i.example')),
    ];

    final future = controller.checkServers(ownerKey: 'main', nodes: nodes);
    await Future<void>.delayed(Duration.zero);
    controller.dispose();
    gate.complete(null);
    await future.timeout(const Duration(seconds: 2));
  });

  test('повторный запрос с priority 0 поднимает ожидающую фоновую проверку',
      () async {
    final gates = <String, Completer<Duration?>>{};
    final started = <String>[];
    final ping = PingService(
      tcpProbe: (host, port, timeout) {
        started.add(host);
        final gate = Completer<Duration?>();
        gates[host] = gate;
        return gate.future;
      },
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
      maxGlobalConcurrent: 1,
    );
    addTearDown(controller.dispose);
    final first = SubscriptionNode.fromJson(_tcpNode('a', 'a.example'));
    final queued = SubscriptionNode.fromJson(_tcpNode('b', 'b.example'));
    final promoted = SubscriptionNode.fromJson(_tcpNode('c', 'c.example'));

    final f1 = controller.checkServers(
      ownerKey: 'busy',
      nodes: [first],
      priority: 0,
    );
    final f2 = controller.checkServers(
      ownerKey: 'other',
      nodes: [queued],
      priority: 1,
    );
    final f3 = controller.checkServers(
      ownerKey: 'target',
      nodes: [promoted],
      priority: 1,
    );
    await Future<void>.delayed(Duration.zero);
    expect(started, ['a.example']);

    // Поднимаем 'target' до priority 0 — он должен обогнать 'other'.
    final f3Promoted = controller.checkServers(
      ownerKey: 'target',
      nodes: [promoted],
      priority: 0,
    );
    expect(identical(f3, f3Promoted), isTrue);

    gates.remove('a.example')!.complete(const Duration(milliseconds: 5));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(started[1], 'c.example');

    while (gates.isNotEmpty) {
      final pending = gates.values.toList();
      gates.clear();
      for (final gate in pending) {
        gate.complete(const Duration(milliseconds: 5));
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await Future.wait([f1, f2, f3]);
  });

  test('ручная проверка перезапускает провайдера, если текущий прогон взял кэш',
      () async {
    final now = DateTime.utc(2026, 12, 25, 12);
    var probes = 0;
    final gate = Completer<Duration?>();
    final ping = PingService(
      tcpProbe: (host, port, timeout) {
        probes++;
        if (host == 'slow.example' && probes == 2) return gate.future;
        return Future<Duration?>.value(const Duration(milliseconds: 10));
      },
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
      clock: () => now,
    );
    addTearDown(controller.dispose);
    final cached = SubscriptionNode.fromJson(_tcpNode('ok', 'ok.example'));
    final slow = SubscriptionNode.fromJson(_tcpNode('slow', 'slow.example'));

    await controller.checkServers(ownerKey: 'main', nodes: [cached]);
    expect(probes, 1);

    // Массовое обновление переиспользует cached и начинает зондировать slow.
    final bgRun = controller.checkServers(
      ownerKey: 'main',
      nodes: [cached, slow],
      reuseIfFreshWithin: const Duration(minutes: 2),
      priority: 1,
    );
    await Future<void>.delayed(Duration.zero);
    expect(probes, 2);

    // Ручная проверка (без reuseIfFreshWithin) обязана перепроверить и cached.
    final manualRun = controller.checkServers(
      ownerKey: 'main',
      nodes: [cached, slow],
    );
    expect(identical(bgRun, manualRun), isFalse);
    gate.complete(const Duration(milliseconds: 10));
    await Future.wait([bgRun, manualRun]);
    expect(probes, greaterThanOrEqualTo(4));
  });

  test('checkable.isEmpty снимает isChecking до уведомления слушателей',
      () async {
    final gate = Completer<Duration?>();
    final ping = PingService(
      tcpProbe: (host, port, timeout) => gate.future,
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
    );
    addTearDown(controller.dispose);
    final tcp = SubscriptionNode.fromJson(_tcpNode('tcp', 'tcp.example'));
    final udp = SubscriptionNode.fromJson(udpOnlyNode(id: 'udp-only'));

    final first = controller.checkServers(ownerKey: 'main', nodes: [tcp]);
    bool? checkingAtNotify;
    controller.addListener(() => checkingAtNotify = controller.isCheckingAny);

    await controller.checkServers(ownerKey: 'main', nodes: [udp]);
    expect(checkingAtNotify, isFalse);
    gate.complete(null);
    await first;
  });

  test('retainOwners и pruneExpired очищают все карты и пул ожидающих задач',
      () async {
    var now = DateTime.utc(2026, 12, 25, 12);
    final gate = Completer<Duration?>();
    final ping = PingService(
      tcpProbe: (host, port, timeout) => gate.future,
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
      maxGlobalConcurrent: 1,
      resultTtl: const Duration(minutes: 10),
      clock: () => now,
    );
    addTearDown(controller.dispose);
    final a = SubscriptionNode.fromJson(_tcpNode('a', 'a.example'));
    final b = SubscriptionNode.fromJson(_tcpNode('b', 'b.example'));

    final runA = controller.checkServers(ownerKey: 'a', nodes: [a]);
    final runB = controller.checkServers(ownerKey: 'b', nodes: [b]);
    await Future<void>.delayed(Duration.zero);

    controller.retainOwners({'a'});
    await runB.timeout(const Duration(seconds: 2));
    expect(controller.reportFor('b'), isNull);

    gate.complete(const Duration(milliseconds: 10));
    await runA;
    expect(controller.reportFor('a'), isNotNull);

    now = now.add(const Duration(minutes: 11));
    controller.pruneExpired();
    expect(controller.reportFor('a'), isNull);
  });

  test('reportFor возвращает равные снимки, пока данные провайдера не менялись',
      () async {
    var now = DateTime.utc(2026, 12, 25, 12);
    final ping = PingService(
      tcpProbe: (host, port, timeout) async => const Duration(milliseconds: 10),
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
      clock: () => now,
    );
    addTearDown(controller.dispose);
    final tcp = SubscriptionNode.fromJson(_tcpNode('tcp', 'tcp.example'));
    final udp = SubscriptionNode.fromJson(udpOnlyNode(id: 'udp-live'));

    await controller.checkServers(ownerKey: 'main', nodes: [tcp]);
    final first = controller.reportFor('main')!;
    now = now.add(const Duration(seconds: 1));
    final second = controller.reportFor('main')!;
    expect(second, equals(first));
    expect(second.hashCode, first.hashCode);

    // Для live-only отчёта без базовой проверки checkedAt тоже стабилен.
    controller
      ..registerNodes('live', [udp])
      ..recordNodeOutcome(
        nodeId: 'udp-live',
        nodeAddress: udp.primaryAddress ?? '',
        reachable: true,
      );
    final liveFirst = controller.reportFor('live')!;
    now = now.add(const Duration(seconds: 5));
    final liveSecond = controller.reportFor('live')!;
    expect(liveSecond, equals(liveFirst));
    expect(liveSecond.hashCode, liveFirst.hashCode);
  });

  test('bypass=null возвращает unsupported и не зондирует сквозь активный VPN',
      () async {
    var bypassCalls = 0;
    var directCalls = 0;
    final ping = PingService(
      tcpProbe: (host, port, timeout) async {
        directCalls++;
        return const Duration(milliseconds: 18);
      },
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
      isTunnelActive: () => true,
      bypassTcpProbe: (host, port, timeout) async {
        bypassCalls++;
        return null;
      },
    );
    addTearDown(controller.dispose);
    final node = SubscriptionNode.fromJson(_tcpNode('ok', 'ok.example'));

    await controller.checkServers(ownerKey: 'main', nodes: [node]);
    final result = controller.reportFor('main')!.resultFor(node)!;
    expect(result.state, ServerHealthState.unsupported);
    expect(result.method, ServerHealthMethod.none);
    expect(bypassCalls, greaterThanOrEqualTo(1));
    expect(directCalls, 0);
  });

  test('смешанный bypass false+null даёт unreachable, а не unsupported',
      () async {
    var bypassCalls = 0;
    final ping = PingService(
      tcpProbe: (host, port, timeout) async => const Duration(milliseconds: 10),
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
      isTunnelActive: () => true,
      bypassTcpProbe: (host, port, timeout) async {
        bypassCalls++;
        return bypassCalls == 1 ? false : null;
      },
    );
    addTearDown(controller.dispose);
    final node = SubscriptionNode.fromJson(_tcpNode('mixed', 'mixed.example'));

    await controller.checkServers(ownerKey: 'main', nodes: [node]);
    final result = controller.reportFor('main')!.resultFor(node)!;
    expect(result.state, ServerHealthState.unreachable);
    expect(result.method, ServerHealthMethod.bypass);
  });

  test('TLS-обход проверяется и для доменного узла с SNI', () async {
    var tlsBypassCalls = 0;
    final ping = PingService(
      tcpProbe: (host, port, timeout) async => const Duration(milliseconds: 10),
    );
    final controller = ServerHealthController(
      pingService: ping,
      tlsProbe: _okTls,
      isTunnelActive: () => true,
      bypassTcpProbe: (host, port, timeout) async => true,
      bypassTlsProbe: (host, port, sni, timeout) async {
        tlsBypassCalls++;
        return false;
      },
    );
    addTearDown(controller.dispose);
    final node = SubscriptionNode.fromJson(_tlsOnlyNode('tls', 'edge.example'));

    await controller.checkServers(ownerKey: 'main', nodes: [node]);
    final result = controller.reportFor('main')!.resultFor(node)!;
    expect(tlsBypassCalls, greaterThanOrEqualTo(1));
    expect(result.state, ServerHealthState.unreachable);
  });
}
