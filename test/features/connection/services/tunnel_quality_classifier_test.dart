import 'package:fetu/core/constants/notification_constants.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/services/tunnel_quality_classifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const connected = ConnectionState.connected;

  group('TunnelQualityClassifier', () {
    test('без замера задержки тревогу не поднимаем', () {
      expect(
        TunnelQualityClassifier.classify(connected, null),
        TunnelQuality.good,
      );
    });

    test('нормальная задержка — хорошее качество', () {
      expect(
        TunnelQualityClassifier.classify(connected, 80),
        TunnelQuality.good,
      );
      expect(
        TunnelQualityClassifier.classify(
          connected,
          NotificationConstants.degradedLatencyMs,
        ),
        TunnelQuality.good,
      );
    });

    test('высокая задержка — нестабильно', () {
      expect(
        TunnelQualityClassifier.classify(
          connected,
          NotificationConstants.degradedLatencyMs + 1,
        ),
        TunnelQuality.degraded,
      );
    });

    test('очень высокая задержка — связи нет', () {
      expect(
        TunnelQualityClassifier.classify(
          connected,
          NotificationConstants.badLatencyMs + 1,
        ),
        TunnelQuality.bad,
      );
    });

    test('состояние ошибки — связи нет, даже без замера', () {
      expect(
        TunnelQualityClassifier.classify(ConnectionState.error, null),
        TunnelQuality.bad,
      );
    });

    test('значения для нативного слоя', () {
      expect(TunnelQuality.good.wireName, 'good');
      expect(TunnelQuality.degraded.wireName, 'degraded');
      expect(TunnelQuality.bad.wireName, 'bad');
    });
  });
}
