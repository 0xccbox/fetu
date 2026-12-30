import 'dart:async';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/failover/models/protocol_health.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProtocolHealthMonitor', () {
    late ProtocolHealthMonitor monitor;
    late ServerNode testNode;

    setUp(() {
      monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(milliseconds: 100),
        healthProbe: (_) async => true,
        canaryProbe: (_, __) async => true,
      );

      testNode = const ServerNode(
        id: 'test-node-1',
        name: 'Test Server',
        countryCode: 'US',
        address: '1.2.3.4:8080',
        protocol: ProtocolType.hysteria2,
        config: {},
      );
    });

    tearDown(() {
      monitor.dispose();
    });

    test('должен начинать со статуса unknown', () {
      expect(monitor.currentHealth, ProtocolHealth.unknown);
    });

    test('должен запускать и останавливать мониторинг', () {
      monitor.startMonitoring(testNode);
      expect(monitor.currentHealth, ProtocolHealth.unknown);

      monitor.stopMonitoring();
    });

    test('должен эмитить события здоровья в stream', () async {
      final healthEvents = <ProtocolHealth>[];

      monitor.healthStream.listen(healthEvents.add);
      monitor.startMonitoring(testNode);

      // Ждём несколько проверок
      await Future.delayed(const Duration(milliseconds: 500));

      expect(healthEvents, isNotEmpty);
      monitor.stopMonitoring();
    });

    test('должен парсить ошибки блокировки из логов', () {
      expect(
        monitor.parseErrorFromLog('connection reset by peer'),
        ProtocolHealth.blocked,
      );

      expect(
        monitor.parseErrorFromLog('TLS handshake failure'),
        ProtocolHealth.blocked,
      );
    });

    test('должен парсить ошибки сбоя из логов', () {
      expect(
        monitor.parseErrorFromLog('connection refused'),
        ProtocolHealth.failed,
      );

      expect(
        monitor.parseErrorFromLog('no route to host'),
        ProtocolHealth.failed,
      );
    });

    test('должен парсить ошибки деградации из логов', () {
      expect(
        monitor.parseErrorFromLog('high packet loss detected'),
        ProtocolHealth.degraded,
      );

      expect(
        monitor.parseErrorFromLog('high latency warning'),
        ProtocolHealth.degraded,
      );
    });

    test('должен сбрасывать метрики', () {
      monitor.startMonitoring(testNode);
      monitor.reset();

      expect(monitor.currentHealth, ProtocolHealth.unknown);
    });

    test('переходит в failed при провале зонда', () async {
      final failing = ProtocolHealthMonitor(
        checkInterval: const Duration(milliseconds: 50),
        healthProbe: (_) async => false,
      );
      final events = <ProtocolHealth>[];
      failing.healthStream.listen(events.add);
      failing.startMonitoring(testNode);
      await Future.delayed(const Duration(milliseconds: 180));
      failing.dispose();

      expect(events, contains(ProtocolHealth.failed));
    });

    test('одиночный сбой не переводит сразу в failed (нужно минимум 2 замера)',
        () async {
      var probeIndex = 0;
      final transient = ProtocolHealthMonitor(
        checkInterval: const Duration(milliseconds: 50),
        healthProbe: (_) async => ++probeIndex != 1,
      );
      final events = <ProtocolHealth>[];
      transient.healthStream.listen(events.add);
      transient.startMonitoring(testNode);
      await Future.delayed(const Duration(milliseconds: 180));
      transient.dispose();

      expect(events, isNot(contains(ProtocolHealth.failed)));
    });
  });

  group('Тяжёлая проба', () {
    const node = ServerNode(
      id: 'heavy-node',
      name: 'Heavy Node',
      countryCode: 'LV',
      address: '1.2.3.4:8448',
      protocol: ProtocolType.anytls,
      config: {},
    );
    final heavyUrl = Uri.parse('https://probe.example/heavy');

    test('первая проверка после старта — тяжёлая', () async {
      var heavyCalls = 0;
      final monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(milliseconds: 50),
        heavyProbeUrlsProvider: () => [heavyUrl],
        heavyProbe: (_, __) async {
          heavyCalls++;
          return 64 * 1024;
        },
      );
      addTearDown(monitor.dispose);

      monitor.startMonitoring(node);
      await Future.delayed(const Duration(milliseconds: 120));
      monitor.stopMonitoring();

      expect(heavyCalls, greaterThan(0));
      expect(monitor.currentHealth, ProtocolHealth.healthy);
    });

    test('замерзший канал сразу переводит в failed', () async {
      // Лёгкая проба через замерзший канал проходит, поэтому без тяжёлой пробы
      // монитор держал бы «здоров» на мёртвом канале.
      final monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(milliseconds: 50),
        heavyProbeUrlsProvider: () => [heavyUrl],
        heavyProbe: (_, __) async => 16 * 1024,
      );
      final events = <ProtocolHealth>[];
      monitor.healthStream.listen(events.add);
      addTearDown(monitor.dispose);

      monitor.startMonitoring(node);
      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while (!events.contains(ProtocolHealth.failed) &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      monitor.stopMonitoring();

      expect(events, contains(ProtocolHealth.failed));
    });

    test('одиночный провал тяжёлой пробы подтверждается второй', () async {
      var calls = 0;
      final confirmed = Completer<void>();
      final monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(milliseconds: 50),
        heavyProbeUrlsProvider: () => [heavyUrl],
        heavyProbe: (_, __) async {
          calls++;
          // Первая проба неудачна (медленный канал), вторая проходит.
          final result = calls == 1 ? 0 : 64 * 1024;
          if (calls >= 2 && !confirmed.isCompleted) confirmed.complete();
          return result;
        },
      );
      addTearDown(monitor.dispose);

      monitor.startMonitoring(node);
      await confirmed.future.timeout(const Duration(seconds: 2));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      monitor.stopMonitoring();

      expect(calls, greaterThanOrEqualTo(2));
      expect(monitor.currentHealth, isNot(ProtocolHealth.failed));
    });

    test('без адресов провайдера тяжёлая проба не выполняется', () async {
      var heavyCalls = 0;
      final monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(milliseconds: 50),
        heavyProbeUrlsProvider: () => const <Uri>[],
        probeUrlsProvider: () => const <Uri>[],
        heavyProbe: (_, __) async {
          heavyCalls++;
          return 64 * 1024;
        },
      );
      addTearDown(monitor.dispose);

      monitor.startMonitoring(node);
      await Future.delayed(const Duration(milliseconds: 120));
      monitor.stopMonitoring();

      expect(heavyCalls, 0);
    });
  });

  group('Канарейка 2-го слоя', () {
    const probeNode = ServerNode(
      id: 'probe-node',
      name: 'Probe Node',
      countryCode: 'US',
      address: '1.2.3.4',
      protocol: ProtocolType.vlessReality,
      config: {'port': 8080},
    );

    test('probeReferenceConnectivity возвращает три состояния', () async {
      bool? reference;
      final monitor = ProtocolHealthMonitor(
        referenceTcpProbe: (_) async => reference,
      );
      addTearDown(monitor.dispose);

      reference = null;
      expect(await monitor.probeReferenceConnectivity(), isNull);
      reference = true;
      expect(await monitor.probeReferenceConnectivity(), isTrue);
      reference = false;
      expect(await monitor.probeReferenceConnectivity(), isFalse);
    });

    test('probeReferenceConnectivity без зонда — честный null', () async {
      final monitor = ProtocolHealthMonitor();
      addTearDown(monitor.dispose);
      expect(await monitor.probeReferenceConnectivity(), isNull);
    });

    test('checkNodeBypassTcp не подменяет обход сокетом внутри туннеля',
        () async {
      final monitor = ProtocolHealthMonitor(
        // Нативный обход недоступен, а «внутритуннельный» сокет — ловушка:
        // для dead-end решения его результат использовать нельзя.
        bypassTcpProbe: (_, __, ___) async => null,
        canaryProbe: (_, __) async => true,
      );
      addTearDown(monitor.dispose);

      expect(await monitor.checkNodeBypassTcp(probeNode), isNull);
    });

    test('checkNodeBypassTcp передаёт порт узла в обходной зонд', () async {
      int? probedPort;
      final monitor = ProtocolHealthMonitor(
        bypassTcpProbe: (_, port, __) async {
          probedPort = port;
          return false;
        },
      );
      addTearDown(monitor.dispose);

      expect(await monitor.checkNodeBypassTcp(probeNode), isFalse);
      expect(probedPort, 8080);
    });
  });
}
