/// Передача качества канала и сообщений о failover в шторку Android.
library;

import 'dart:async';
import 'dart:convert';

import '../../../core/constants/notification_constants.dart';
import '../../../core/platform/android_shell_channel.dart';
import '../../failover/models/failover_event.dart';
import '../models/connection_state.dart';
import 'tunnel_quality_classifier.dart';

/// Следит за качеством канала и отправляет его уведомлению VPN.
///
/// Цвет таймера в шторке показывает состояние канала (зелёный / янтарный /
/// красный), под временем отображается задержка, а при failover на несколько
/// секунд появляется сообщение «Переключение на …». Отправка идёт только при
/// изменении, чтобы не будить сервис впустую.
class TunnelQualityReporter {
  /// Создаёт наблюдателя.
  ///
  /// [states] и [currentState] — состояние туннеля, [latency] — последняя
  /// измеренная задержка, [failovers] — события переключения каналов,
  /// [noticeText] — локализованный текст сообщения о failover.
  TunnelQualityReporter({
    required AndroidShellChannel shell,
    required Stream<ConnectionState> states,
    required ConnectionState Function() currentState,
    required int? Function() latency,
    required Stream<FailoverEvent> failovers,
    required String Function(FailoverEvent event) noticeText,
    Duration pollInterval = NotificationConstants.qualityPollInterval,
  })  : _shell = shell,
        _states = states,
        _currentState = currentState,
        _latency = latency,
        _failovers = failovers,
        _noticeText = noticeText,
        _pollInterval = pollInterval;

  final AndroidShellChannel _shell;
  final Stream<ConnectionState> _states;
  final ConnectionState Function() _currentState;
  final int? Function() _latency;
  final Stream<FailoverEvent> _failovers;
  final String Function(FailoverEvent event) _noticeText;
  final Duration _pollInterval;

  StreamSubscription<ConnectionState>? _stateSub;
  StreamSubscription<FailoverEvent>? _failoverSub;
  Timer? _timer;
  TunnelQuality? _lastQuality;
  int? _lastPing;

  /// Начинает наблюдение.
  void start() {
    _stateSub ??= _states.listen(_onState);
    _failoverSub ??= _failovers.listen(_onFailover);
    _onState(_currentState());
  }

  void _onState(ConnectionState state) {
    if (state == ConnectionState.connected) {
      _timer ??= Timer.periodic(_pollInterval, (_) => _report());
      _report();
      return;
    }
    _timer?.cancel();
    _timer = null;
    _lastQuality = null;
    _lastPing = null;
    if (state == ConnectionState.error) _report(force: true);
  }

  void _onFailover(FailoverEvent event) {
    if (event.reason == FailoverReason.manual) return;
    if (_currentState() != ConnectionState.connected) return;
    _report(notice: _noticeText(event), force: true);
  }

  void _report({String notice = '', bool force = false}) {
    final state = _currentState();
    final ping = _latency();
    final quality = TunnelQualityClassifier.classify(state, ping);
    final previous = _lastPing;
    final pingChanged = (ping == null) != (previous == null) ||
        (ping != null &&
            previous != null &&
            (ping - previous).abs() >=
                NotificationConstants.pingChangeThresholdMs);
    if (!force && quality == _lastQuality && !pingChanged) return;
    _lastQuality = quality;
    _lastPing = ping;
    unawaited(
      _shell.updateTunnelLive(
        jsonEncode({
          'quality': quality.wireName,
          'pingMs': ping ?? -1,
          'notice': notice,
        }),
      ),
    );
  }

  /// Останавливает наблюдение.
  Future<void> dispose() async {
    _timer?.cancel();
    await _stateSub?.cancel();
    await _failoverSub?.cancel();
  }
}
