/// Координатор кнопки «Починить»: держит ход и итог для шторки прогресса.
library;

import 'package:fetu/features/failover/models/connection_fix_result.dart';
import 'package:fetu/features/failover/services/connection_fixer.dart';
import 'package:flutter/foundation.dart';

/// Запускает [ConnectionFixer] и хранит видимый человеку прогресс.
///
/// Живёт в композиционном корне, как и координатор ограничений оператора:
/// интерфейс не зависит от деталей шагов и получает готовые снимки этапов.
class ConnectionFixCoordinator extends ChangeNotifier {
  /// Создаёт координатор поверх готовой починки.
  ConnectionFixCoordinator({required ConnectionFixer fixer}) : _fixer = fixer;

  final ConnectionFixer _fixer;

  List<ConnectionFixStepState> _steps = const <ConnectionFixStepState>[];
  ConnectionFixOutcome? _outcome;
  ConnectionFixCancellation? _cancellation;
  bool _running = false;
  bool _disposed = false;
  int _generation = 0;

  /// Идёт ли починка прямо сейчас.
  bool get isRunning => _running;

  /// Человек уже нажал «Отмена», но текущий шаг ещё завершается.
  bool get isCancelling => _cancellation?.isCancelled ?? false;

  /// Итог последней починки (`null` — ещё не закончилась).
  ConnectionFixOutcome? get outcome => _outcome;

  /// Этапы по порядку с их состоянием.
  List<ConnectionFixStepState> get steps =>
      List<ConnectionFixStepState>.unmodifiable(_steps);

  /// Начинает починку; повторный вызов во время работы ничего не меняет.
  Future<void> start() async {
    if (_running || _disposed) return;
    final generation = ++_generation;
    final cancellation = ConnectionFixCancellation();
    _cancellation = cancellation;
    _outcome = null;
    _steps = <ConnectionFixStepState>[
      for (final step in _fixer.steps)
        ConnectionFixStepState(
          step: step,
          status: ConnectionFixStepStatus.pending,
        ),
    ];
    _running = true;
    _notify();

    ConnectionFixOutcome outcome;
    try {
      final result = await _fixer.run(
        onStep: (step, status) {
          if (generation != _generation || _disposed) return;
          _updateStep(step, status);
        },
        cancellation: cancellation,
      );
      outcome = result.outcome;
    } on Object catch (error) {
      // Починка не должна ронять приложение; честный итог — «не получилось».
      if (kDebugMode) {
        debugPrint('[ConnectionFix] run failed: ${error.runtimeType}');
      }
      outcome = ConnectionFixOutcome.failed;
    }
    if (generation != _generation || _disposed) return;
    _running = false;
    _cancellation = null;
    _steps = <ConnectionFixStepState>[
      for (final item in _steps)
        item.status == ConnectionFixStepStatus.pending
            ? ConnectionFixStepState(
                step: item.step,
                status: ConnectionFixStepStatus.skipped,
              )
            : item,
    ];
    _outcome = outcome;
    _notify();
  }

  /// Отменяет починку: следующие шаги запускаться не будут.
  void cancel() {
    final cancellation = _cancellation;
    if (cancellation == null || cancellation.isCancelled) return;
    cancellation.cancel();
    _notify();
  }

  /// Забывает прошлый итог (например, после закрытия шторки).
  void reset() {
    if (_running) return;
    _generation++;
    _outcome = null;
    _steps = const <ConnectionFixStepState>[];
    _notify();
  }

  void _updateStep(ConnectionFixStep step, ConnectionFixStepStatus status) {
    _steps = <ConnectionFixStepState>[
      for (final item in _steps)
        item.step == step
            ? ConnectionFixStepState(step: item.step, status: status)
            : item,
    ];
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _cancellation?.cancel();
    _cancellation = null;
    super.dispose();
  }
}
