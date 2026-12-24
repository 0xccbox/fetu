/// Последовательность шагов кнопки «Починить».
///
/// Чистая логика без знания о туннеле: действия приходят из композиционного
/// корня (живое переключение, другой DNS, следующая «дверь»). Сервис только
/// следит за порядком, общим пределом времени и отменой.
library;

import 'dart:async';

import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/features/failover/models/connection_fix_result.dart';
import 'package:fetu/features/failover/models/network_restriction.dart';
import 'package:flutter/foundation.dart';

/// Действие этапа: `true` — этот этап починил подключение.
///
/// Действие получает токен отмены: прервать уже отправленную операцию в ядро
/// нельзя, но до изменения настроек/запуска подключения его хватает, чтобы
/// остановиться и вернуть прежнее состояние.
typedef ConnectionFixAction = Future<bool> Function(
  ConnectionFixCancellation cancellation,
);

/// Сообщение о смене состояния этапа (для шторки прогресса).
typedef ConnectionFixStepListener = void Function(
  ConnectionFixStep step,
  ConnectionFixStepStatus status,
);

/// Токен отмены: интерфейс ставит его по нажатию «Отмена», а починка
/// проверяет между шагами и не запускает следующие.
class ConnectionFixCancellation {
  final Completer<void> _cancelled = Completer<void>();

  /// Отменена ли починка.
  bool get isCancelled => _cancelled.isCompleted;

  /// Завершается сразу после отмены (для ожиданий, которые надо прервать).
  Future<void> get whenCancelled => _cancelled.future;

  /// Отменяет починку; повторный вызов ничего не меняет.
  void cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }
}

/// Проводит починку шаг за шагом в общем бюджете времени.
///
/// Порядок: проверка ограничения оператора → следующая «дверь» (если
/// подключена) → следующий протокол/канал → другой DNS. «Белые списки» и
/// отсутствие интернета останавливают починку сразу: менять протокол или DNS
/// там бесполезно.
class ConnectionFixer {
  /// Создаёт починку из действий, которые умеет выполнять приложение.
  ConnectionFixer({
    required Future<NetworkRestriction> Function() assessRestriction,
    required ConnectionFixAction switchToNextProtocol,
    required ConnectionFixAction switchToAlternativeDns,
    ConnectionFixAction? switchToNextDoor,
    Duration totalBudget = FailoverConstants.connectionFixTotalBudget,
  })  : _assessRestriction = assessRestriction,
        _switchToNextProtocol = switchToNextProtocol,
        _switchToAlternativeDns = switchToAlternativeDns,
        _switchToNextDoor = switchToNextDoor,
        _totalBudget = totalBudget;

  final Future<NetworkRestriction> Function() _assessRestriction;
  final ConnectionFixAction _switchToNextProtocol;
  final ConnectionFixAction _switchToAlternativeDns;
  final ConnectionFixAction? _switchToNextDoor;
  final Duration _totalBudget;

  /// Этапы, которые будут выполнены, в порядке выполнения.
  List<ConnectionFixStep> get steps => <ConnectionFixStep>[
        ConnectionFixStep.checkRestriction,
        if (_switchToNextDoor != null) ConnectionFixStep.nextDoor,
        ConnectionFixStep.nextProtocol,
        ConnectionFixStep.alternativeDns,
      ];

  /// Выполняет починку; отмену и предел времени проверяет перед каждым шагом.
  Future<ConnectionFixResult> run({
    required ConnectionFixStepListener onStep,
    required ConnectionFixCancellation cancellation,
  }) async {
    final stopwatch = Stopwatch()..start();
    if (cancellation.isCancelled) {
      return const ConnectionFixResult(ConnectionFixOutcome.cancelled);
    }
    final restriction = await _checkRestriction(
      onStep: onStep,
      stopwatch: stopwatch,
      cancellation: cancellation,
    );
    if (restriction != null) return restriction;

    final door = _switchToNextDoor;
    if (door != null) {
      final fixed = await _runAction(
        step: ConnectionFixStep.nextDoor,
        action: door,
        success: ConnectionFixOutcome.fixedDoor,
        onStep: onStep,
        stopwatch: stopwatch,
        cancellation: cancellation,
      );
      if (fixed != null) return fixed;
    }

    final protocol = await _runAction(
      step: ConnectionFixStep.nextProtocol,
      action: _switchToNextProtocol,
      success: ConnectionFixOutcome.fixedProtocol,
      onStep: onStep,
      stopwatch: stopwatch,
      cancellation: cancellation,
    );
    if (protocol != null) return protocol;

    final dns = await _runAction(
      step: ConnectionFixStep.alternativeDns,
      action: _switchToAlternativeDns,
      success: ConnectionFixOutcome.fixedDns,
      onStep: onStep,
      stopwatch: stopwatch,
      cancellation: cancellation,
    );
    if (dns != null) return dns;

    return const ConnectionFixResult(ConnectionFixOutcome.failed);
  }

  Future<ConnectionFixResult?> _checkRestriction({
    required ConnectionFixStepListener onStep,
    required Stopwatch stopwatch,
    required ConnectionFixCancellation cancellation,
  }) async {
    const step = ConnectionFixStep.checkRestriction;
    onStep(step, ConnectionFixStepStatus.running);
    final remaining = _remaining(stopwatch);
    if (remaining <= Duration.zero) {
      onStep(step, ConnectionFixStepStatus.failed);
      return const ConnectionFixResult(ConnectionFixOutcome.timedOut);
    }
    var timedOut = false;
    final restriction = await _runBounded<NetworkRestriction>(
      action: _assessRestriction,
      limit: remaining,
      timeoutValue: NetworkRestriction.unknown,
      onTimeout: () => timedOut = true,
      cancellation: cancellation,
    );
    if (timedOut) {
      onStep(step, ConnectionFixStepStatus.failed);
      return const ConnectionFixResult(ConnectionFixOutcome.timedOut);
    }
    if (cancellation.isCancelled) {
      onStep(step, ConnectionFixStepStatus.failed);
      return const ConnectionFixResult(ConnectionFixOutcome.cancelled);
    }
    onStep(
      step,
      restriction == NetworkRestriction.unknown
          ? ConnectionFixStepStatus.failed
          : ConnectionFixStepStatus.succeeded,
    );
    return switch (restriction) {
      NetworkRestriction.operatorWhitelist => const ConnectionFixResult(
          ConnectionFixOutcome.notFixableRestricted,
        ),
      NetworkRestriction.noInternet => const ConnectionFixResult(
          ConnectionFixOutcome.notFixableNoInternet,
        ),
      NetworkRestriction.none ||
      NetworkRestriction.unknown ||
      NetworkRestriction.dpiFiltering =>
        null,
    };
  }

  Future<ConnectionFixResult?> _runAction({
    required ConnectionFixStep step,
    required ConnectionFixAction action,
    required ConnectionFixOutcome success,
    required ConnectionFixStepListener onStep,
    required Stopwatch stopwatch,
    required ConnectionFixCancellation cancellation,
  }) async {
    onStep(step, ConnectionFixStepStatus.running);
    final remaining = _remaining(stopwatch);
    if (remaining <= Duration.zero) {
      onStep(step, ConnectionFixStepStatus.failed);
      return const ConnectionFixResult(ConnectionFixOutcome.timedOut);
    }
    var timedOut = false;
    // Ошибка действия не должна остаться необработанной, даже если шаг
    // потом проиграет гонку таймауту.
    final settled = Future<bool>.sync(() => action(cancellation)).then<bool>(
      (value) => value,
      onError: (Object error) {
        if (kDebugMode) {
          debugPrint(
            '[ConnectionFixer] ${step.name}: ${error.runtimeType}',
          );
        }
        return false;
      },
    );
    final timeout = Completer<bool>();
    final timer = Timer(remaining, () {
      if (timeout.isCompleted) return;
      timedOut = true;
      // Сообщаем действию, что пора остановиться и вернуть настройки.
      cancellation.cancel();
      timeout.complete(false);
    });
    final fixed = await Future.any<bool>(<Future<bool>>[
      settled,
      timeout.future,
    ]);
    timer.cancel();
    if (timedOut) {
      // Ждём, пока уже начатый шаг увидит отмену и откатит настройки:
      // иначе он продолжил бы менять DNS/подключение за спиной у человека.
      final finishedInGrace = await settled.timeout(
        FailoverConstants.connectionFixAbortGrace,
        onTimeout: () => false,
      );
      if (finishedInGrace) {
        // Действие успело подключиться/применить шаг до отката — говорим
        // человеку правду «получилось», а не «таймаут».
        onStep(step, ConnectionFixStepStatus.succeeded);
        return ConnectionFixResult(success);
      }
      onStep(step, ConnectionFixStepStatus.failed);
      return const ConnectionFixResult(ConnectionFixOutcome.timedOut);
    }
    // Успешный шаг важнее нажатой отмены: подключение уже переключилось,
    // и человеку честнее сказать «готово», чем «отменено».
    if (fixed) {
      onStep(step, ConnectionFixStepStatus.succeeded);
      return ConnectionFixResult(success);
    }
    onStep(step, ConnectionFixStepStatus.failed);
    if (cancellation.isCancelled) {
      return const ConnectionFixResult(ConnectionFixOutcome.cancelled);
    }
    return null;
  }

  /// Выполняет [action] с пределом времени своим `Completer`, а не
  /// `Future.timeout`.
  ///
  /// `Future.timeout` выводит тип `onTimeout` из типа future во время
  /// выполнения: действие, возвращающее `Future<Never>` (например, заглушка,
  /// которая всегда бросает), ломает `onTimeout: () => false` ошибкой типа, и
  /// ошибка действия остаётся необработанной. Здесь же любая ошибка и любой
  /// таймаут превращаются в `timeoutValue`.
  Future<T> _runBounded<T>({
    required Future<T> Function() action,
    required Duration limit,
    required T timeoutValue,
    required void Function() onTimeout,
    ConnectionFixCancellation? cancellation,
  }) {
    final completer = Completer<T>();
    final timer = Timer(limit, () {
      if (completer.isCompleted) return;
      onTimeout();
      completer.complete(timeoutValue);
    });
    if (cancellation != null) {
      unawaited(
        cancellation.whenCancelled.then((_) {
          if (!completer.isCompleted) completer.complete(timeoutValue);
        }),
      );
    }
    unawaited(
      Future<T>.sync(action).then(
        (value) {
          if (!completer.isCompleted) completer.complete(value);
        },
        onError: (Object error) {
          if (kDebugMode) {
            debugPrint('[ConnectionFixer] assess: ${error.runtimeType}');
          }
          if (!completer.isCompleted) completer.complete(timeoutValue);
        },
      ),
    );
    return completer.future.whenComplete(timer.cancel);
  }

  Duration _remaining(Stopwatch stopwatch) {
    final left = _totalBudget - stopwatch.elapsed;
    return left.isNegative ? Duration.zero : left;
  }
}
