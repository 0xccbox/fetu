import 'dart:async';

import 'package:fetu/features/failover/models/connection_fix_result.dart';
import 'package:fetu/features/failover/models/network_restriction.dart';
import 'package:fetu/features/failover/services/connection_fixer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ConnectionFixer', () {
    test('проходит шаги по порядку и останавливается на DNS', () async {
      final calls = <String>[];
      final statuses = <String>[];
      final fixer = ConnectionFixer(
        assessRestriction: () async {
          calls.add('restriction');
          return NetworkRestriction.none;
        },
        switchToNextProtocol: (_) async {
          calls.add('protocol');
          return false;
        },
        switchToAlternativeDns: (_) async {
          calls.add('dns');
          return true;
        },
      );

      final result = await fixer.run(
        onStep: (step, status) => statuses.add('${step.name}:${status.name}'),
        cancellation: ConnectionFixCancellation(),
      );

      expect(calls, ['restriction', 'protocol', 'dns']);
      expect(result.outcome, ConnectionFixOutcome.fixedDns);
      expect(
        statuses,
        containsAllInOrder([
          'checkRestriction:running',
          'checkRestriction:succeeded',
          'nextProtocol:running',
          'nextProtocol:failed',
          'alternativeDns:running',
          'alternativeDns:succeeded',
        ]),
      );
      expect(
        fixer.steps,
        [
          ConnectionFixStep.checkRestriction,
          ConnectionFixStep.nextProtocol,
          ConnectionFixStep.alternativeDns,
        ],
      );
    });

    test('«белый список» оператора останавливает починку сразу', () async {
      var protocolCalled = false;
      var dnsCalled = false;
      final fixer = ConnectionFixer(
        assessRestriction: () async => NetworkRestriction.operatorWhitelist,
        switchToNextProtocol: (_) async {
          protocolCalled = true;
          return true;
        },
        switchToAlternativeDns: (_) async {
          dnsCalled = true;
          return true;
        },
      );

      final result = await fixer.run(
        onStep: (_, __) {},
        cancellation: ConnectionFixCancellation(),
      );

      expect(result.outcome, ConnectionFixOutcome.notFixableRestricted);
      expect(protocolCalled, isFalse);
      expect(dnsCalled, isFalse);
    });

    test('без интернета починка не пробует протокол и DNS', () async {
      var called = false;
      final fixer = ConnectionFixer(
        assessRestriction: () async => NetworkRestriction.noInternet,
        switchToNextProtocol: (_) async {
          called = true;
          return true;
        },
        switchToAlternativeDns: (_) async => true,
      );

      final result = await fixer.run(
        onStep: (_, __) {},
        cancellation: ConnectionFixCancellation(),
      );

      expect(result.outcome, ConnectionFixOutcome.notFixableNoInternet);
      expect(called, isFalse);
    });

    test('неизвестный результат проверки не мешает пробовать дальше', () async {
      final fixer = ConnectionFixer(
        assessRestriction: () async => NetworkRestriction.unknown,
        switchToNextProtocol: (_) async => true,
        switchToAlternativeDns: (_) async => false,
      );

      final result = await fixer.run(
        onStep: (_, __) {},
        cancellation: ConnectionFixCancellation(),
      );

      expect(result.outcome, ConnectionFixOutcome.fixedProtocol);
    });

    test('таймаут отменяет действие и ждёт его завершения', () async {
      final cancellation = ConnectionFixCancellation();
      var actionSawCancel = false;
      final fixer = ConnectionFixer(
        assessRestriction: () async => NetworkRestriction.none,
        switchToNextProtocol: (token) async {
          while (!token.isCancelled) {
            await Future<void>.delayed(const Duration(milliseconds: 5));
          }
          actionSawCancel = true;
          return false;
        },
        switchToAlternativeDns: (_) async => false,
        totalBudget: const Duration(milliseconds: 40),
      );

      final result = await fixer.run(
        onStep: (_, __) {},
        cancellation: cancellation,
      );

      expect(result.outcome, ConnectionFixOutcome.timedOut);
      expect(cancellation.isCancelled, isTrue);
      expect(actionSawCancel, isTrue);
    });

    test('отмена между шагами не запускает следующий', () async {
      final cancellation = ConnectionFixCancellation();
      var dnsCalled = false;
      final fixer = ConnectionFixer(
        assessRestriction: () async => NetworkRestriction.none,
        switchToNextProtocol: (_) async {
          cancellation.cancel();
          return false;
        },
        switchToAlternativeDns: (_) async {
          dnsCalled = true;
          return true;
        },
      );

      final result = await fixer.run(
        onStep: (_, __) {},
        cancellation: cancellation,
      );

      expect(result.outcome, ConnectionFixOutcome.cancelled);
      expect(dnsCalled, isFalse);
    });

    test('отмена до старта — ни одного шага', () async {
      var called = false;
      final cancellation = ConnectionFixCancellation()..cancel();
      final fixer = ConnectionFixer(
        assessRestriction: () async {
          called = true;
          return NetworkRestriction.none;
        },
        switchToNextProtocol: (_) async => true,
        switchToAlternativeDns: (_) async => true,
      );

      final result = await fixer.run(
        onStep: (_, __) {},
        cancellation: cancellation,
      );

      expect(result.outcome, ConnectionFixOutcome.cancelled);
      expect(called, isFalse);
    });

    test('шаг «дверь» подключается до протокола и может починить', () async {
      final calls = <String>[];
      final fixer = ConnectionFixer(
        assessRestriction: () async {
          calls.add('restriction');
          return NetworkRestriction.none;
        },
        switchToNextDoor: (_) async {
          calls.add('door');
          return true;
        },
        switchToNextProtocol: (_) async {
          calls.add('protocol');
          return true;
        },
        switchToAlternativeDns: (_) async => true,
      );

      final result = await fixer.run(
        onStep: (_, __) {},
        cancellation: ConnectionFixCancellation(),
      );

      expect(result.outcome, ConnectionFixOutcome.fixedDoor);
      expect(calls, ['restriction', 'door']);
      expect(
        fixer.steps,
        [
          ConnectionFixStep.checkRestriction,
          ConnectionFixStep.nextDoor,
          ConnectionFixStep.nextProtocol,
          ConnectionFixStep.alternativeDns,
        ],
      );
    });

    test('упавший шаг не роняет починку и не мешает следующему', () async {
      final fixer = ConnectionFixer(
        assessRestriction: () async => NetworkRestriction.none,
        switchToNextProtocol: (_) async => throw StateError('boom'),
        switchToAlternativeDns: (_) async => true,
      );

      final result = await fixer.run(
        onStep: (_, __) {},
        cancellation: ConnectionFixCancellation(),
      );

      expect(result.outcome, ConnectionFixOutcome.fixedDns);
    });

    test('все шаги не помогли — честный итог failed', () async {
      final fixer = ConnectionFixer(
        assessRestriction: () async => NetworkRestriction.none,
        switchToNextProtocol: (_) async => false,
        switchToAlternativeDns: (_) async => false,
      );

      final result = await fixer.run(
        onStep: (_, __) {},
        cancellation: ConnectionFixCancellation(),
      );

      expect(result.outcome, ConnectionFixOutcome.failed);
    });

    test('отмена во время проверки ограничения не ждёт зонд', () async {
      final gate = Completer<NetworkRestriction>();
      final cancellation = ConnectionFixCancellation();
      final fixer = ConnectionFixer(
        assessRestriction: () => gate.future,
        switchToNextProtocol: (_) async => true,
        switchToAlternativeDns: (_) async => true,
      );

      final pending = fixer.run(
        onStep: (_, __) {},
        cancellation: cancellation,
      );
      await Future<void>.delayed(Duration.zero);
      cancellation.cancel();
      final result = await pending.timeout(const Duration(seconds: 1));

      expect(result.outcome, ConnectionFixOutcome.cancelled);
    });

    test('успех в пределах grace после таймаута считается починкой', () async {
      final fixer = ConnectionFixer(
        assessRestriction: () async => NetworkRestriction.none,
        switchToNextProtocol: (token) async {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          return true;
        },
        switchToAlternativeDns: (_) async => false,
        totalBudget: const Duration(milliseconds: 15),
      );

      final result = await fixer.run(
        onStep: (_, __) {},
        cancellation: ConnectionFixCancellation(),
      );

      expect(result.outcome, ConnectionFixOutcome.fixedProtocol);
    });
  });
}
