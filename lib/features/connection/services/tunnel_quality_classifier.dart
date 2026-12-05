/// Оценка качества канала для окраски таймера в шторке.
library;

import '../../../core/constants/notification_constants.dart';
import '../models/connection_state.dart';

/// Качество работающего канала.
enum TunnelQuality {
  /// Всё хорошо.
  good(NotificationConstants.qualityGood),

  /// Канал нестабилен.
  degraded(NotificationConstants.qualityDegraded),

  /// Трафик практически не идёт.
  bad(NotificationConstants.qualityBad);

  const TunnelQuality(this.wireName);

  /// Значение для нативного слоя.
  final String wireName;
}

/// Чистая классификация качества канала по состоянию и задержке.
abstract final class TunnelQualityClassifier {
  const TunnelQualityClassifier._();

  /// Оценивает канал.
  ///
  /// [state] — состояние туннеля, [latencyMs] — последняя измеренная
  /// задержка (`null`, пока замера не было — тревогу без данных не поднимаем).
  static TunnelQuality classify(ConnectionState state, int? latencyMs) {
    if (state == ConnectionState.error) return TunnelQuality.bad;
    if (latencyMs == null) return TunnelQuality.good;
    if (latencyMs > NotificationConstants.badLatencyMs) {
      return TunnelQuality.bad;
    }
    if (latencyMs > NotificationConstants.degradedLatencyMs) {
      return TunnelQuality.degraded;
    }
    return TunnelQuality.good;
  }
}
