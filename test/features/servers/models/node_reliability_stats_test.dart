import 'package:fetu/features/servers/models/node_reliability_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NodeReliabilityStats', () {
    final now = DateTime(2026, 12, 20, 12, 0);

    test('без истории вклад нейтральный — ноль', () {
      const stats = NodeReliabilityStats(nodeId: 'lv-1');

      expect(stats.reliabilityBonus(now: now), 0.0);
    });

    test('свежие сбои подряд сильно понижают, но со временем затухают', () {
      var stats = const NodeReliabilityStats(nodeId: 'lv-1');
      for (var i = 0; i < 3; i++) {
        stats = stats.recordFailure(at: now);
      }

      final fresh = stats.reliabilityBonus(now: now);
      final decayed = stats.reliabilityBonus(
        now: now.add(const Duration(hours: 3)),
      );

      expect(fresh, lessThan(-40));
      expect(decayed, lessThan(0));
      expect(decayed, greaterThan(fresh));
      expect(decayed, greaterThan(-10));
    });

    test('успех сбрасывает сбои и даёт ограниченный бонус', () {
      var stats = const NodeReliabilityStats(nodeId: 'nl-1')
          .recordFailure(at: now)
          .recordSuccess(at: now);
      final firstSuccess = stats.reliabilityBonus(now: now);

      expect(stats.consecutiveFailures, 0);
      expect(firstSuccess, greaterThan(0));
      for (var i = 0; i < 5; i++) {
        stats = stats.recordSuccess(at: now);
      }
      expect(stats.reliabilityBonus(now: now), 20.0);
    });

    test('старый успех не считается доказательством для текущей сети', () {
      final stats = const NodeReliabilityStats(nodeId: 'nl-1')
          .recordSuccess(at: now)
          .recordSuccess(at: now);

      expect(
        stats.reliabilityBonus(now: now.add(const Duration(days: 8))),
        0.0,
      );
    });

    test('JSON round-trip сохраняет историю узла', () {
      final stats = const NodeReliabilityStats(
        nodeId: 'us-1',
        nodeAddress: 'us.example',
      )
          .recordSuccess(at: now)
          .recordFailure(at: now.add(const Duration(minutes: 1)));

      final restored = NodeReliabilityStats.fromJson(
        stats.toJson(),
        nodeId: 'fallback',
      );

      expect(restored, stats);
      expect(restored.nodeId, 'us-1');
      expect(restored.nodeAddress, 'us.example');
      expect(restored.nodeKey, 'us-1@us.example');
      expect(restored.consecutiveFailures, 1);
    });

    test('жёсткий кулдаун длится только три минуты после последнего сбоя', () {
      final stats = const NodeReliabilityStats(
        nodeId: 'lv-1',
        nodeAddress: 'lv.example',
      ).recordFailure(at: now);

      expect(stats.isInCooldown(now: now), isTrue);
      expect(
        stats.isInCooldown(now: now.add(const Duration(minutes: 2))),
        isTrue,
      );
      expect(
        stats.isInCooldown(now: now.add(const Duration(minutes: 4))),
        isFalse,
      );
    });
  });
}
