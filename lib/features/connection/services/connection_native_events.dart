import 'dart:async';

import 'package:fetu/core/platform/vpn_method_channel.dart';

import '../models/connection_metrics.dart';
import '../models/connection_state.dart';

/// Перевод событий платформенного VPN-канала в состояние сервиса подключения.
///
/// Владеет нативными подписками и отменяет их при освобождении.
class ConnectionNativeEvents {
  /// Подписывается на состояние, метрики и ошибки нативного канала.
  ConnectionNativeEvents({
    required VpnMethodChannel channel,
    required int Function() connectionDuration,
    required int? Function() measuredLatency,
    void Function(int? durationSeconds)? onNativeDuration,
    required void Function(ConnectionState) onState,
    required void Function(ConnectionMetrics) onMetrics,
    required void Function(String) onError,
  })  : _connectionDuration = connectionDuration,
        _measuredLatency = measuredLatency,
        _onNativeDuration = onNativeDuration,
        _onState = onState,
        _onMetrics = onMetrics,
        _onError = onError {
    _subscriptions.add(channel.statusStream.listen(_handleStatus));
    _subscriptions.add(channel.metricsStream.listen(_handleMetrics));
    _subscriptions.add(channel.errorStream.listen(_onError));
  }

  final int Function() _connectionDuration;
  final int? Function() _measuredLatency;
  final void Function(int? durationSeconds)? _onNativeDuration;
  final void Function(ConnectionState) _onState;
  final void Function(ConnectionMetrics) _onMetrics;
  final void Function(String) _onError;
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  void _handleStatus(NativeVpnStatus status) =>
      _onState(mapNativeStatus(status));

  /// Преобразует статус платформенного канала в состояние подключения.
  static ConnectionState mapNativeStatus(NativeVpnStatus status) =>
      switch (status) {
        NativeVpnStatus.disconnected => ConnectionState.disconnected,
        NativeVpnStatus.connecting => ConnectionState.connecting,
        NativeVpnStatus.connected => ConnectionState.connected,
        NativeVpnStatus.disconnecting => ConnectionState.disconnecting,
        NativeVpnStatus.error => ConnectionState.error,
      };

  /// Собирает снимок [ConnectionMetrics] из нативных счётчиков и длительности.
  static ConnectionMetrics toConnectionMetrics(
    NativeVpnMetrics metrics, {
    required int connectionDuration,
    int? measuredLatency,
  }) =>
      ConnectionMetrics(
        downloadSpeed: metrics.downloadSpeed,
        uploadSpeed: metrics.uploadSpeed,
        totalDownloaded: metrics.downloadBytes,
        totalUploaded: metrics.uploadBytes,
        connectionDuration: connectionDuration,
        latency: metrics.ping > 0 ? metrics.ping : measuredLatency,
      );

  void _handleMetrics(NativeVpnMetrics metrics) {
    _onNativeDuration?.call(metrics.durationSeconds);
    _onMetrics(
      toConnectionMetrics(
        metrics,
        connectionDuration: _connectionDuration(),
        measuredLatency: _measuredLatency(),
      ),
    );
  }

  /// Отписывается от всех потоков канала.
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
  }
}
