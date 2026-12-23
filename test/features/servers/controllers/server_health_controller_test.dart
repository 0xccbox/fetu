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
    final controller = ServerHealthController(pingService: ping);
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

    // Обновлённая копия узла с теми же данными — уже другой объект подписки:
    // старый результат к ней не прилипает.
    final freshCopy = SubscriptionNode.fromJson(_tcpNode('ok', 'ok.example'));
    expect(report.resultFor(freshCopy), isNull);
  });

  test('повторный вызов во время проверки не запускает вторую волну', () async {
    final gate = Completer<Duration?>();
    final ping = PingService(
      tcpProbe: (host, port, timeout) => gate.future,
    );
    final controller = ServerHealthController(pingService: ping);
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
    final controller = ServerHealthController(pingService: ping);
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

  test('обновление списка во время проверки перезапускает её для новых узлов',
      () async {
    final firstGate = Completer<Duration?>();
    var probes = 0;
    final ping = PingService(
      tcpProbe: (host, port, timeout) {
        probes++;
        if (probes == 1) return firstGate.future;
        return Future<Duration?>.value(const Duration(milliseconds: 7));
      },
    );
    final controller = ServerHealthController(pingService: ping);
    addTearDown(controller.dispose);
    final oldNode = SubscriptionNode.fromJson(_tcpNode('same', 'same.example'));
    final freshNode =
        SubscriptionNode.fromJson(_tcpNode('same', 'same.example'));

    final first = controller.checkServers(
      ownerKey: 'main',
      nodes: [oldNode],
    );
    final second = controller.checkServers(
      ownerKey: 'main',
      nodes: [freshNode],
    );
    expect(identical(first, second), isFalse);

    await second;
    final afterSecond = controller.reportFor('main')!;
    expect(
      afterSecond.resultFor(freshNode)!.state,
      ServerHealthState.reachable,
    );
    expect(afterSecond.resultFor(oldNode), isNull);
    expect(controller.isCheckingAny, isFalse);

    // Старая попытка завершилась позже — её результат не должен перетереть
    // отчёт актуального списка.
    firstGate.complete(null);
    await first;
    expect(
      controller.reportFor('main')!.resultFor(freshNode)!.state,
      ServerHealthState.reachable,
    );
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
    final controller = ServerHealthController(pingService: ping);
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
    final controller = ServerHealthController(pingService: ping);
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
}
