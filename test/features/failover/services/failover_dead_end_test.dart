import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/failover/models/protocol_health.dart';
import 'package:fetu/features/failover/services/failover_dead_end.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

/// «Тихая смерть сервера»: failover исчерпал каналы, но UI не должен
/// оставаться зелёным. Оркестратор обязан эскалировать через
/// dead-end-обработчик — после окна подтверждения и двухслойной канарейки.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const node = ServerNode(
    id: 'dead-node',
    name: 'Dead Node',
    countryCode: 'US',
    address: '1.2.3.4:443',
    protocol: ProtocolType.hysteria2,
    config: {},
  );

  // Узел с единственным каналом: исчерпание протоколов наступает сразу,
  // поведение dead-end не зависит от длины всей цепочки.
  const singleChannel = [ProtocolType.hysteria2];

  FailoverOrchestrator buildOrchestrator(
    ProtocolHealthMonitor monitor, {
    required Future<void> Function() onDeadEnd,
  }) {
    final orchestrator = FailoverOrchestrator(
      healthMonitor: monitor,
      deadEndWindow: const Duration(milliseconds: 80),
      networkHandoverGrace: const Duration(milliseconds: 120),
    );
    orchestrator.bindDeadEndHandler(onDeadEnd);
    return orchestrator;
  }

  group('FailoverOrchestrator dead-end', () {
    test('эскалирует один раз, когда все каналы исчерпаны', () async {
      final monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(milliseconds: 25),
        healthProbe: (_) async => false,
        canaryProbe: (_, __) async => false,
      );
      var deadEndCalls = 0;
      final orchestrator = buildOrchestrator(
        monitor,
        onDeadEnd: () async {
          deadEndCalls++;
        },
      );
      addTearDown(orchestrator.dispose);
      addTearDown(monitor.dispose);

      await orchestrator.start(
        node,
        ProtocolType.hysteria2,
        availableProtocols: singleChannel,
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));

      expect(deadEndCalls, 1, reason: 'должна быть ровно одна эскалация');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(deadEndCalls, 1, reason: 'повторной эскалации быть не должно');
    });

    test('восстановление здоровья отменяет эскалацию', () async {
      var probeIndex = 0;
      final monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(milliseconds: 25),
        // Сначала канал умирает, потом оживает — типичная кратковременная
        // просадка, из-за которой рвать туннель нельзя.
        healthProbe: (_) async => ++probeIndex > 2,
        canaryProbe: (_, __) async => false,
      );
      var deadEndCalls = 0;
      final orchestrator = buildOrchestrator(
        monitor,
        onDeadEnd: () async {
          deadEndCalls++;
        },
      );
      addTearDown(orchestrator.dispose);
      addTearDown(monitor.dispose);

      await orchestrator.start(
        node,
        ProtocolType.hysteria2,
        availableProtocols: singleChannel,
      );
      await Future<void>.delayed(const Duration(milliseconds: 500));

      expect(deadEndCalls, 0);
    });

    test('без физического интернета эскалация откладывается', () async {
      var internetUp = false;
      final monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(milliseconds: 25),
        healthProbe: (_) async => false,
        bypassTcpProbe: (_, __, ___) async => false,
        referenceTcpProbe: (_) async => internetUp,
      );
      var deadEndCalls = 0;
      final orchestrator = buildOrchestrator(
        monitor,
        onDeadEnd: () async {
          deadEndCalls++;
        },
      );
      addTearDown(orchestrator.dispose);
      addTearDown(monitor.dispose);

      await orchestrator.start(
        node,
        ProtocolType.hysteria2,
        availableProtocols: singleChannel,
      );
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(deadEndCalls, 0, reason: 'утечки без интернета невозможны');

      internetUp = true;
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(deadEndCalls, 1, reason: 'интернет вернулся — эскалация');
    });

    test('живой узел в обход туннеля подтверждает эскалацию', () async {
      var referenceCalls = 0;
      final monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(milliseconds: 25),
        healthProbe: (_) async => false,
        bypassTcpProbe: (_, __, ___) async => true,
        referenceTcpProbe: (_) async {
          referenceCalls++;
          return false;
        },
      );
      var deadEndCalls = 0;
      final orchestrator = buildOrchestrator(
        monitor,
        onDeadEnd: () async {
          deadEndCalls++;
        },
      );
      addTearDown(orchestrator.dispose);
      addTearDown(monitor.dispose);

      await orchestrator.start(
        node,
        ProtocolType.hysteria2,
        availableProtocols: singleChannel,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(deadEndCalls, 1);
      expect(referenceCalls, 0, reason: 'узел жив — референс не нужен');
    });

    test('onNetworkRestored разрешает новую эскалацию', () async {
      final monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(milliseconds: 25),
        healthProbe: (_) async => false,
        canaryProbe: (_, __) async => false,
      );
      var deadEndCalls = 0;
      final orchestrator = buildOrchestrator(
        monitor,
        onDeadEnd: () async {
          deadEndCalls++;
        },
      );
      addTearDown(orchestrator.dispose);
      addTearDown(monitor.dispose);

      await orchestrator.start(
        node,
        ProtocolType.hysteria2,
        availableProtocols: singleChannel,
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(deadEndCalls, 1);

      orchestrator.onNetworkRestored();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(
        deadEndCalls,
        1,
        reason: 'в окне устаканивания новая эскалация ещё не запускается',
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(deadEndCalls, 2, reason: 'после возврата сети цикл заново');
    });

    test('до мониторинга здоровье не требует failover', () {
      final monitor = ProtocolHealthMonitor();
      addTearDown(monitor.dispose);

      expect(monitor.currentHealth.requiresFailover, isFalse);
      expect(ProtocolHealth.failed.requiresFailover, isTrue);
    });
  });

  group('FailoverDeadEndWatcher (гонки и одноразовость)', () {
    FailoverDeadEndWatcher buildWatcher({
      required bool Function() healthStillFailed,
      required Future<bool?> Function() probeNodeBypass,
      required Future<bool?> Function() probeReferenceConnectivity,
      required Future<void> Function() onEscalate,
      Duration window = const Duration(milliseconds: 200),
    }) =>
        FailoverDeadEndWatcher(
          window: window,
          isSessionActive: () => true,
          isNetworkUnavailable: () => false,
          healthStillFailed: healthStillFailed,
          probeNodeBypass: probeNodeBypass,
          probeReferenceConnectivity: probeReferenceConnectivity,
          onEscalate: onEscalate,
        );

    test('восстановление во время зондов отменяет эскалацию', () async {
      var healthFailed = true;
      var escalated = false;
      final watcher = buildWatcher(
        healthStillFailed: () => healthFailed,
        // Обходной зонд «идёт» долго: канал оживает, пока он не завершился.
        probeNodeBypass: () async {
          await Future<void>.delayed(const Duration(milliseconds: 150));
          return true;
        },
        probeReferenceConnectivity: () async => true,
        onEscalate: () async {
          escalated = true;
        },
      );
      addTearDown(watcher.dispose);

      watcher.schedule();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      healthFailed = false; // ожил после первой проверки, до конца зондов
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(escalated, isFalse, reason: 'живую сессию рвать нельзя');
    });

    test('ошибка обработчика не глушит эскалацию навсегда', () async {
      var calls = 0;
      final watcher = buildWatcher(
        healthStillFailed: () => true,
        probeNodeBypass: () async => true,
        probeReferenceConnectivity: () async => true,
        onEscalate: () async {
          calls++;
          if (calls == 1) throw Exception('escalation failed');
        },
      );
      addTearDown(watcher.dispose);

      watcher.schedule();
      await Future<void>.delayed(const Duration(milliseconds: 600));

      expect(calls, 2, reason: 'после сбоя — повтор в новом окне');
    });

    test('повторное исчерпание не продлевает окно', () async {
      DateTime? escalatedAt;
      final startedAt = DateTime.now();
      final watcher = buildWatcher(
        healthStillFailed: () => true,
        probeNodeBypass: () async => true,
        probeReferenceConnectivity: () async => true,
        onEscalate: () async {
          escalatedAt = DateTime.now();
        },
      );
      addTearDown(watcher.dispose);

      watcher.schedule();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      watcher.schedule(); // мигающее здоровье: новое исчерпание в окне
      await Future<void>.delayed(const Duration(milliseconds: 350));

      expect(escalatedAt, isNotNull);
      final elapsed = escalatedAt!.difference(startedAt).inMilliseconds;
      expect(
        elapsed,
        lessThan(300),
        reason: 'окно отсчитывается от первого исчерпания',
      );
    });
  });
}
