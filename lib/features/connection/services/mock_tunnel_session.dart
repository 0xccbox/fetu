/// Мок-сессия туннеля: имитация подключения без нативного ядра.
library;

import '../../../core/constants/protocol_constants.dart';
import '../models/connection_metrics.dart';
import 'mock_traffic_tracker.dart';

/// Жизненный цикл мок-режима (`VpnServiceMode.mock`) для UI и тестов.
///
/// Отвечает только за задержки подключения/отключения и поток мок-метрик;
/// состояния туннеля остаются в сервисе подключения.
class MockTunnelSession {
  final MockTrafficTracker _tracker = MockTrafficTracker();

  /// Имитирует установку соединения и запускает поток мок-метрик.
  ///
  /// [onMetrics] вызывается раз в секунду, пока сессия активна.
  Future<void> connect(
    void Function(ConnectionMetrics metrics) onMetrics,
  ) async {
    await Future<void>.delayed(ProtocolConstants.mockConnectDelay);
    _tracker.start(onMetrics);
  }

  /// Имитирует разрыв соединения и останавливает метрики.
  Future<void> disconnect() async {
    await Future<void>.delayed(ProtocolConstants.mockDisconnectDelay);
    _tracker.stop();
  }

  /// Останавливает метрики без задержки (при уничтожении сервиса).
  void dispose() => _tracker.stop();
}
