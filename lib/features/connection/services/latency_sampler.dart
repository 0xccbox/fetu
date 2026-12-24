/// Фоновый замер задержки через туннель.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/diagnostics_constants.dart';

/// Выполняет один замер задержки; `null` — замер не удался.
typedef LatencyProbe = Future<Duration?> Function();

/// Периодически измеряет сквозную задержку, пока туннель активен.
///
/// Нативные слои (Android libbox, Windows Clash API) не отдают ping, поэтому
/// значение берётся из зонда Real-Delay (HTTP 204 через туннель).
/// Замеры не пересекаются: пока предыдущий не завершён, новый не стартует.
class LatencySampler {
  /// Создаёт сэмплер; [onSample] получает задержку в миллисекундах.
  LatencySampler({
    required LatencyProbe probe,
    required void Function(int? milliseconds) onSample,
    Duration firstDelay = DiagnosticsConstants.latencyFirstProbeDelay,
    Duration interval = DiagnosticsConstants.latencySampleInterval,
  })  : _probe = probe,
        _onSample = onSample,
        _firstDelay = firstDelay,
        _interval = interval;

  final LatencyProbe _probe;
  final void Function(int? milliseconds) _onSample;
  final Duration _firstDelay;
  Duration _interval;

  Timer? _timer;
  bool _busy = false;
  bool _firstTickPending = false;
  int _generation = 0;

  /// Текущий интервал замеров.
  Duration get interval => _interval;

  /// Обновляет интервал фоновых замеров (например, для экономии батареи на сотовой сети).
  void updateInterval(Duration newInterval) {
    if (_interval == newInterval) return;
    _interval = newInterval;
    if (_timer == null || _busy || _firstTickPending) return;
    _timer!.cancel();
    final generation = _generation;
    _timer = Timer(_interval, () => _tick(generation));
  }

  /// Запущен ли сэмплер.
  bool get isRunning => _timer != null;

  /// Запускает замеры; повторный вызов перезапускает отсчёт.
  void start() {
    stop();
    final generation = ++_generation;
    _firstTickPending = true;
    _timer = Timer(_firstDelay, () => _tick(generation));
  }

  /// Останавливает замеры и отбрасывает результат незавершённого.
  void stop() {
    _generation++;
    _firstTickPending = false;
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _tick(int generation) async {
    if (generation != _generation) return;
    _firstTickPending = false;
    if (!_busy) {
      _busy = true;
      int? milliseconds;
      try {
        final delay = await _probe();
        milliseconds = delay?.inMilliseconds;
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[LatencySampler] probe failed: ${e.runtimeType}');
        }
      } finally {
        _busy = false;
      }
      // Результат устаревшего замера (туннель уже остановлен) не публикуем.
      if (generation == _generation) {
        try {
          _onSample(milliseconds);
        } catch (e) {
          if (kDebugMode) {
            debugPrint('[LatencySampler] onSample failed: ${e.runtimeType}');
          }
        }
      }
    }
    if (generation == _generation) {
      _timer = Timer(_interval, () => _tick(generation));
    }
  }
}
