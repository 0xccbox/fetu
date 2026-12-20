import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/servers/models/network_profile.dart';
import 'package:fetu/features/servers/models/node_reliability_stats.dart';
import 'package:fetu/features/servers/models/protocol_network_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProtocolNetworkStats — затухание штрафов и подсчёт', () {
    test('без сбоев штраф равен нулю', () {
      const stats = ProtocolNetworkStats(
        protocol: ProtocolType.hysteria2,
        successCount: 5,
        failureCount: 0,
      );

      expect(stats.calculatePenalty(), 0.0);
      expect(stats.successRate, 1.0);
    });

    test('свежий сбой (<5 мин) даёт максимальный штраф', () {
      final now = DateTime.now();
      final stats = ProtocolNetworkStats(
        protocol: ProtocolType.hysteria2,
        consecutiveFailures: 3,
        lastFailureAt: now.subtract(const Duration(minutes: 2)),
      );

      final penalty = stats.calculatePenalty(now: now);
      expect(penalty, greaterThanOrEqualTo(50.0));
    });

    test(
        'со временем (>2 часов) штраф затухает, позволяя мягко проверить снова',
        () {
      final now = DateTime.now();
      final recentStats = ProtocolNetworkStats(
        protocol: ProtocolType.hysteria2,
        consecutiveFailures: 2,
        lastFailureAt: now.subtract(const Duration(minutes: 1)),
      );
      final decayedStats = ProtocolNetworkStats(
        protocol: ProtocolType.hysteria2,
        consecutiveFailures: 2,
        lastFailureAt: now.subtract(const Duration(hours: 3)),
      );

      final recentPenalty = recentStats.calculatePenalty(now: now);
      final decayedPenalty = decayedStats.calculatePenalty(now: now);

      expect(recentPenalty, greaterThanOrEqualTo(40.0));
      expect(decayedPenalty, lessThanOrEqualTo(5.0));
    });

    test('успех сбрасывает consecutiveFailures', () {
      final stats = const ProtocolNetworkStats(
        protocol: ProtocolType.vlessReality,
        consecutiveFailures: 3,
        failureCount: 3,
      ).recordSuccess(latencyMs: 85);

      expect(stats.consecutiveFailures, 0);
      expect(stats.successCount, 1);
      expect(stats.lastLatencyMs, 85);
      expect(stats.calculatePenalty(), 0.0);
    });
  });

  group('NetworkProfile — выбор лучшего протокола и адаптация к сотовой сети',
      () {
    test('на сотовой связи UDP протокол со сбоями уступает место TCP стелсу',
        () {
      final now = DateTime.now();
      final profile = NetworkProfile(
        fingerprint: 'cell:mobile',
        kind: NetworkKind.cellular,
        displayName: 'Мобильный интернет',
        stats: {
          ProtocolType.hysteria2: ProtocolNetworkStats(
            protocol: ProtocolType.hysteria2,
            consecutiveFailures: 2,
            lastFailureAt: now.subtract(const Duration(minutes: 3)),
          ),
          ProtocolType.vlessReality: const ProtocolNetworkStats(
            protocol: ProtocolType.vlessReality,
            successCount: 10,
          ),
        },
        updatedAt: now,
      );

      final best = profile.selectBestProtocol(
        [ProtocolType.hysteria2, ProtocolType.vlessReality],
        now: now,
      );

      expect(best, ProtocolType.vlessReality);
    });

    test('на Wi-Fi при равных условиях выбирается самый быстрый UDP протокол',
        () {
      final now = DateTime.now();
      final profile = NetworkProfile(
        fingerprint: 'wifi:home',
        kind: NetworkKind.wifi,
        displayName: 'Домашний Wi-Fi',
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
      );

      final best = profile.selectBestProtocol(
        [ProtocolType.hysteria2, ProtocolType.vlessReality],
        now: now,
      );

      expect(best, ProtocolType.hysteria2);
    });

    test('ручное закрепление пользователем имеет наивысший приоритет', () {
      final now = DateTime.now();
      final profile = NetworkProfile(
        fingerprint: 'wifi:home',
        kind: NetworkKind.wifi,
        displayName: 'Домашний Wi-Fi',
        preferredProtocol: ProtocolType.naive,
        updatedAt: now,
      );

      final best = profile.selectBestProtocol(
        [ProtocolType.hysteria2, ProtocolType.vlessReality, ProtocolType.naive],
        now: now,
      );

      expect(best, ProtocolType.naive);
    });

    test('round-trip JSON сохраняет все поля и статистику', () {
      final profile = NetworkProfile(
        fingerprint: 'wifi:test',
        kind: NetworkKind.wifi,
        displayName: 'Test Wi-Fi',
        isTrusted: true,
        customMtu: 1420,
        preferredProtocol: ProtocolType.vlessReality,
        stats: const {
          ProtocolType.vlessReality: ProtocolNetworkStats(
            protocol: ProtocolType.vlessReality,
            successCount: 4,
          ),
        },
        updatedAt: DateTime(2026, 11, 30),
      );

      final json = profile.toJson();
      final restored = NetworkProfile.fromJson(json);

      expect(restored.fingerprint, 'wifi:test');
      expect(restored.isTrusted, isTrue);
      expect(restored.customMtu, 1420);
      expect(restored.preferredProtocol, ProtocolType.vlessReality);
      expect(restored.stats[ProtocolType.vlessReality]?.successCount, 4);
    });

    test('история узлов сохраняется в JSON, старый профиль читается', () {
      final timestamp = DateTime(2026, 12, 20, 12);
      final profile = NetworkProfile(
        fingerprint: 'wifi:test',
        kind: NetworkKind.wifi,
        displayName: 'Test Wi-Fi',
        updatedAt: timestamp,
      )
          .recordNodeFailure(
            nodeId: 'lv-1',
            nodeAddress: 'lv.example',
            at: timestamp,
          )
          .recordNodeSuccess(
            nodeId: 'nl-1',
            nodeAddress: 'nl.example',
            at: timestamp,
          );

      final restored = NetworkProfile.fromJson(profile.toJson());
      final failed = restored
          .nodeReliability[NodeReliabilityStats.buildKey('lv-1', 'lv.example')];
      final succeeded = restored
          .nodeReliability[NodeReliabilityStats.buildKey('nl-1', 'nl.example')];
      expect(failed?.consecutiveFailures, 1);
      expect(failed?.nodeAddress, 'lv.example');
      expect(succeeded?.successCount, 1);
      expect(succeeded?.consecutiveFailures, 0);

      final legacyJson = profile.toJson()..remove('node_reliability');
      expect(
        NetworkProfile.fromJson(legacyJson).nodeReliability,
        isEmpty,
      );
    });
  });
}
