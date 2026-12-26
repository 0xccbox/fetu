import 'dart:async';

import 'package:fetu/core/di/modules/network_restriction_coordinator.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/failover/models/network_restriction.dart';
import 'package:fetu/features/failover/models/probe_point.dart';
import 'package:fetu/features/failover/services/network_restriction_detector.dart';
import 'package:fetu/features/failover/services/physical_connectivity_probe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ru = (host: '10.0.0.1', port: 443);
  const world = (host: '10.0.0.2', port: 443);

  late StreamController<ConnectionState> states;
  var whitelist = true;
  var probeRounds = 0;

  NetworkRestrictionCoordinator build({
    ConnectionState initial = ConnectionState.disconnected,
  }) {
    final probe = PhysicalConnectivityProbe(
      probePoint: (point, _) async {
        probeRounds++;
        return whitelist ? point == ru : true;
      },
      systemState: () async => null,
      networkPoints: const <ProbePoint>[],
      timeout: const Duration(milliseconds: 50),
      systemTimeout: const Duration(milliseconds: 50),
    );
    return NetworkRestrictionCoordinator(
      detector: NetworkRestrictionDetector(
        probe: probe,
        domesticPoints: const <ProbePoint>[ru],
        foreignPoints: const <ProbePoint>[world],
        confirmDelay: Duration.zero,
        wait: (_) async {},
      ),
      states: states.stream,
      currentState: () => initial,
    );
  }

  setUp(() {
    states = StreamController<ConnectionState>.broadcast();
    whitelist = true;
    probeRounds = 0;
  });

  tearDown(() => states.close());

  test('ошибка подключения запускает замер и выставляет «белый список»',
      () async {
    final coordinator = build();
    states.add(ConnectionState.error);
    await coordinator.assess();
    expect(coordinator.isWhitelist, isTrue);
    coordinator.dispose();
  });

  test('любое другое состояние туннеля сбрасывает вывод', () async {
    final coordinator = build();
    await coordinator.assess();
    expect(coordinator.isWhitelist, isTrue);
    states.add(ConnectionState.connecting);
    await Future<void>.delayed(Duration.zero);
    expect(coordinator.restriction, NetworkRestriction.none);
    coordinator.dispose();
  });

  test('без ошибки замеры сами не запускаются', () async {
    final coordinator = build();
    states.add(ConnectionState.connected);
    states.add(ConnectionState.disconnected);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(probeRounds, 0);
    coordinator.dispose();
  });

  test('параллельные вызовы делят один замер', () async {
    final coordinator = build();
    final a = coordinator.assess();
    final b = coordinator.assess();
    expect(identical(a, b), isTrue);
    await a;
    coordinator.dispose();
  });

  test('устаревший результат отбрасывается после смены состояния', () async {
    final coordinator = build();
    final running = coordinator.assess();
    states.add(ConnectionState.connecting);
    await running;
    expect(coordinator.restriction, NetworkRestriction.none);
    coordinator.dispose();
  });

  test('уже существующая ошибка при создании проверяется сразу', () async {
    final coordinator = build(initial: ConnectionState.error);
    expect(coordinator.isChecking, isTrue);
    await coordinator.assess();
    expect(coordinator.isWhitelist, isTrue);
    coordinator.dispose();
  });

  test('параллельные preflight для одной сети делят один запрос', () async {
    final coordinator = build();
    final a = coordinator.preflight(cacheKey: 'phys:net_1');
    final b = coordinator.preflight(cacheKey: 'phys:net_1');
    expect(identical(a, b), isTrue);
    await a;
    coordinator.dispose();
  });

  test('preflight unknown не затирает подтверждённое ограничение той же сети',
      () async {
    var mode = 'whitelist';
    final probe = PhysicalConnectivityProbe(
      probePoint: (point, _) async {
        if (mode == 'unknown') return null;
        return point == ru;
      },
      systemState: () async => null,
      networkPoints: const <ProbePoint>[],
      timeout: const Duration(milliseconds: 50),
      systemTimeout: const Duration(milliseconds: 50),
    );
    final coordinator = NetworkRestrictionCoordinator(
      detector: NetworkRestrictionDetector(
        probe: probe,
        domesticPoints: const <ProbePoint>[ru],
        foreignPoints: const <ProbePoint>[world],
        confirmDelay: Duration.zero,
        wait: (_) async {},
      ),
      states: states.stream,
      currentState: () => ConnectionState.disconnected,
    );
    addTearDown(coordinator.dispose);

    final first = await coordinator.preflight(
      cacheKey: 'phys:net_1',
      ttl: Duration.zero,
    );
    expect(first, NetworkRestriction.operatorWhitelist);

    mode = 'unknown';
    final second = await coordinator.preflight(
      cacheKey: 'phys:net_1',
      ttl: Duration.zero,
    );
    expect(second, NetworkRestriction.operatorWhitelist);
  });

  test('устаревший preflight старой сети не перезаписывает кэш новой',
      () async {
    final gateA = Completer<bool>();
    final probe = PhysicalConnectivityProbe(
      probePoint: (point, _) async {
        if (whitelist) {
          await gateA.future;
          return point == ru;
        }
        return true;
      },
      systemState: () async => null,
      networkPoints: const <ProbePoint>[],
      timeout: const Duration(milliseconds: 50),
      systemTimeout: const Duration(milliseconds: 50),
    );
    final coordinator = NetworkRestrictionCoordinator(
      detector: NetworkRestrictionDetector(
        probe: probe,
        domesticPoints: const <ProbePoint>[ru],
        foreignPoints: const <ProbePoint>[world],
        confirmDelay: Duration.zero,
        wait: (_) async {},
      ),
      states: states.stream,
      currentState: () => ConnectionState.disconnected,
    );
    addTearDown(coordinator.dispose);

    final reqA = coordinator.preflight(cacheKey: 'netA');
    whitelist = false;
    final resB = await coordinator.preflight(cacheKey: 'netB');
    expect(resB, NetworkRestriction.none);

    gateA.complete(true);
    await reqA;

    final cachedB = await coordinator.preflight(cacheKey: 'netB');
    expect(cachedB, NetworkRestriction.none);
  });
}
