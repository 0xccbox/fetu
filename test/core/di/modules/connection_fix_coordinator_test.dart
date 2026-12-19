import 'dart:async';

import 'package:fetu/core/di/modules/connection_fix_coordinator.dart';
import 'package:fetu/features/failover/models/connection_fix_result.dart';
import 'package:fetu/features/failover/models/network_restriction.dart';
import 'package:fetu/features/failover/services/connection_fixer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ConnectionFixCoordinator', () {
    test('ведёт этапы от ожидания до итога', () async {
      final gate = Completer<void>();
      final coordinator = ConnectionFixCoordinator(
        fixer: ConnectionFixer(
          assessRestriction: () async {
            await gate.future;
            return NetworkRestriction.none;
          },
          switchToNextProtocol: (_) async => true,
          switchToAlternativeDns: (_) async => false,
        ),
      );
      addTearDown(coordinator.dispose);

      final running = coordinator.start();
      await Future<void>.delayed(Duration.zero);

      expect(coordinator.isRunning, isTrue);
      expect(
        coordinator.steps.map((step) => step.status),
        [
          ConnectionFixStepStatus.running,
          ConnectionFixStepStatus.pending,
          ConnectionFixStepStatus.pending,
        ],
      );

      gate.complete();
      await running;

      expect(coordinator.isRunning, isFalse);
      expect(coordinator.outcome, ConnectionFixOutcome.fixedProtocol);
      expect(
        coordinator.steps.map((step) => step.status),
        [
          ConnectionFixStepStatus.succeeded,
          ConnectionFixStepStatus.succeeded,
          ConnectionFixStepStatus.skipped,
        ],
      );
    });

    test('отмена останавливает починку и запоминает итог', () async {
      final gate = Completer<bool>();
      var dnsCalled = false;
      final coordinator = ConnectionFixCoordinator(
        fixer: ConnectionFixer(
          assessRestriction: () async => NetworkRestriction.none,
          switchToNextProtocol: (_) => gate.future,
          switchToAlternativeDns: (_) async {
            dnsCalled = true;
            return true;
          },
        ),
      );
      addTearDown(coordinator.dispose);

      final running = coordinator.start();
      await Future<void>.delayed(Duration.zero);
      coordinator.cancel();
      expect(coordinator.isCancelling, isTrue);

      gate.complete(false);
      await running;

      expect(coordinator.isRunning, isFalse);
      expect(coordinator.outcome, ConnectionFixOutcome.cancelled);
      expect(dnsCalled, isFalse);
      expect(coordinator.isCancelling, isFalse);
    });

    test('повторный старт во время работы и reset после итога', () async {
      final gate = Completer<bool>();
      var protocolCalls = 0;
      final coordinator = ConnectionFixCoordinator(
        fixer: ConnectionFixer(
          assessRestriction: () async => NetworkRestriction.none,
          switchToNextProtocol: (_) {
            protocolCalls++;
            return gate.future;
          },
          switchToAlternativeDns: (_) async => false,
        ),
      );
      addTearDown(coordinator.dispose);

      final first = coordinator.start();
      await Future<void>.delayed(Duration.zero);
      unawaited(coordinator.start());
      gate.complete(true);
      await first;

      expect(protocolCalls, 1);
      expect(coordinator.outcome, ConnectionFixOutcome.fixedProtocol);

      coordinator.reset();
      expect(coordinator.outcome, isNull);
      expect(coordinator.steps, isEmpty);
    });
  });
}
