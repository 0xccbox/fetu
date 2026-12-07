/// Периодический опрос счётчиков трафика Windows `sing-box.exe` через Clash API.
library;

import 'dart:async';
import 'dart:math';

import '../../constants/windows_core_constants.dart';
import '../vpn_method_channel.dart';
import 'clash_api_client.dart';

/// Опрашивает Clash API по таймеру (не чаще раза в секунду) и вычисляет скорость.
class WindowsMetricsTracker {
  /// Создаёт трекер метрик с [onMetrics].
  WindowsMetricsTracker({required void Function(NativeVpnMetrics) onMetrics})
      : _onMetrics = onMetrics;

  final void Function(NativeVpnMetrics) _onMetrics;

  Timer? _timer;
  ClashApiClient? _activeClash;
  NativeVpnMetrics? _lastMetrics;
  ClashTotals? _lastTotals;
  DateTime? _lastTotalsAt;
  bool _polling = false;

  /// Последние снятые метрики туннеля.
  NativeVpnMetrics? get lastMetrics => _lastMetrics;

  /// Запускает опрос для текущего [clash].
  void start(ClashApiClient? clash) {
    stop();
    _activeClash = clash;
    _lastTotals = null;
    _lastTotalsAt = null;
    if (clash == null) return;
    _timer = Timer.periodic(
      WindowsCoreConstants.metricsInterval,
      (_) => unawaited(_poll()),
    );
  }

  /// Останавливает опрос и при необходимости очищает последние метрики.
  void stop({bool clearLast = true}) {
    _timer?.cancel();
    _timer = null;
    _activeClash = null;
    if (clearLast) _lastMetrics = null;
  }

  Future<void> _poll() async {
    if (_polling) return;
    final clash = _activeClash;
    if (clash == null) return;
    _polling = true;
    try {
      final totals = await clash.fetchTotals();
      if (totals == null || !identical(clash, _activeClash)) return;
      final now = DateTime.now();
      final previous = _lastTotals;
      final previousAt = _lastTotalsAt;
      _lastTotals = totals;
      _lastTotalsAt = now;
      var downSpeed = 0;
      var upSpeed = 0;
      if (previous != null && previousAt != null) {
        final seconds =
            max(now.difference(previousAt).inMilliseconds, 1) / 1000;
        downSpeed =
            max(0, ((totals.download - previous.download) / seconds).round());
        upSpeed = max(0, ((totals.upload - previous.upload) / seconds).round());
      }
      final metrics = NativeVpnMetrics(
        uploadBytes: totals.upload,
        downloadBytes: totals.download,
        uploadSpeed: upSpeed,
        downloadSpeed: downSpeed,
        ping: 0,
        timestamp: now,
      );
      _lastMetrics = metrics;
      _onMetrics(metrics);
    } finally {
      _polling = false;
    }
  }
}
