/// Статистика успешности и сбоев протокола в конкретной сети с затуханием.
library;

import 'package:meta/meta.dart';

import '../../connection/models/server_node.dart';

/// Статистика работы протокола в заданной сети.
@immutable
class ProtocolNetworkStats {
  /// Создаёт запись статистики протокола.
  const ProtocolNetworkStats({
    required this.protocol,
    this.successCount = 0,
    this.failureCount = 0,
    this.consecutiveFailures = 0,
    this.lastSuccessAt,
    this.lastFailureAt,
    this.lastLatencyMs,
  });

  /// Тип протокола.
  final ProtocolType protocol;

  /// Общее количество успешных сессий/проверок.
  final int successCount;

  /// Общее количество сбоев/таймаутов.
  final int failureCount;

  /// Количество подряд идущих неудач (сбрасывается при успехе).
  final int consecutiveFailures;

  /// Время последнего успешного подключения.
  final DateTime? lastSuccessAt;

  /// Время последнего сбоя/глушения.
  final DateTime? lastFailureAt;

  /// Последняя замеренная задержка (мс).
  final int? lastLatencyMs;

  /// Доля успешных попыток (0.0 .. 1.0).
  double get successRate {
    final total = successCount + failureCount;
    if (total == 0) return 0.5; // Неизвестно — нейтрально
    return (successCount / total).clamp(0.0, 1.0);
  }

  /// Штрафной балл за недавние сбои с затуханием по времени (0.0 .. 100.0).
  ///
  /// Недавний сбой (в пределах 5 минут) даёт сильный штраф, чтобы FailoverOrchestrator
  /// не выбирал заблокированный протокол снова. Со временем (спустя часы)
  /// штраф затухает, позволяя мягко проверить протокол при изменении политики оператора.
  double calculatePenalty({DateTime? now}) {
    if (consecutiveFailures <= 0 || lastFailureAt == null) return 0.0;

    final currentTime = now ?? DateTime.now();
    final elapsedMinutes = currentTime.difference(lastFailureAt!).inMinutes;

    if (elapsedMinutes < 0) return 40.0;

    final basePenalty = (consecutiveFailures * 25.0).clamp(25.0, 90.0);

    // Затухание:
    // < 5 мин: 100% штрафа
    // 5-30 мин: 60% штрафа
    // 30-120 мин: 25% штрафа
    // > 2 часов: 5% штрафа (почти снят)
    if (elapsedMinutes < 5) {
      return basePenalty;
    } else if (elapsedMinutes < 30) {
      return basePenalty * 0.6;
    } else if (elapsedMinutes < 120) {
      return basePenalty * 0.25;
    } else {
      return basePenalty * 0.05;
    }
  }

  /// Фиксирует успешное подключение.
  ProtocolNetworkStats recordSuccess({int? latencyMs, DateTime? at}) {
    final timestamp = at ?? DateTime.now();
    return ProtocolNetworkStats(
      protocol: protocol,
      successCount: successCount + 1,
      failureCount: failureCount,
      consecutiveFailures: 0,
      lastSuccessAt: timestamp,
      lastFailureAt: lastFailureAt,
      lastLatencyMs: latencyMs ?? lastLatencyMs,
    );
  }

  /// Фиксирует сбой подключения или глушение протокола.
  ProtocolNetworkStats recordFailure({DateTime? at}) {
    final timestamp = at ?? DateTime.now();
    return ProtocolNetworkStats(
      protocol: protocol,
      successCount: successCount,
      failureCount: failureCount + 1,
      consecutiveFailures: consecutiveFailures + 1,
      lastSuccessAt: lastSuccessAt,
      lastFailureAt: timestamp,
      lastLatencyMs: lastLatencyMs,
    );
  }

  /// Восстанавливает статистику из JSON.
  factory ProtocolNetworkStats.fromJson(Map<String, dynamic> json) =>
      ProtocolNetworkStats(
        protocol: ProtocolType.values.firstWhere(
          (p) => p.name == json['protocol'],
          orElse: () => ProtocolType.vlessReality,
        ),
        successCount: (json['success_count'] as num?)?.toInt() ?? 0,
        failureCount: (json['failure_count'] as num?)?.toInt() ?? 0,
        consecutiveFailures:
            (json['consecutive_failures'] as num?)?.toInt() ?? 0,
        lastSuccessAt:
            DateTime.tryParse(json['last_success_at'] as String? ?? ''),
        lastFailureAt:
            DateTime.tryParse(json['last_failure_at'] as String? ?? ''),
        lastLatencyMs: (json['last_latency_ms'] as num?)?.toInt(),
      );

  /// Сериализует статистику в JSON.
  Map<String, dynamic> toJson() => {
        'protocol': protocol.name,
        'success_count': successCount,
        'failure_count': failureCount,
        'consecutive_failures': consecutiveFailures,
        if (lastSuccessAt != null)
          'last_success_at': lastSuccessAt!.toIso8601String(),
        if (lastFailureAt != null)
          'last_failure_at': lastFailureAt!.toIso8601String(),
        if (lastLatencyMs != null) 'last_latency_ms': lastLatencyMs,
      };

  /// Создаёт копию с обновлёнными полями.
  ProtocolNetworkStats copyWith({
    ProtocolType? protocol,
    int? successCount,
    int? failureCount,
    int? consecutiveFailures,
    DateTime? lastSuccessAt,
    DateTime? lastFailureAt,
    int? lastLatencyMs,
  }) =>
      ProtocolNetworkStats(
        protocol: protocol ?? this.protocol,
        successCount: successCount ?? this.successCount,
        failureCount: failureCount ?? this.failureCount,
        consecutiveFailures: consecutiveFailures ?? this.consecutiveFailures,
        lastSuccessAt: lastSuccessAt ?? this.lastSuccessAt,
        lastFailureAt: lastFailureAt ?? this.lastFailureAt,
        lastLatencyMs: lastLatencyMs ?? this.lastLatencyMs,
      );

  @override
  bool operator ==(Object other) =>
      other is ProtocolNetworkStats &&
      other.protocol == protocol &&
      other.successCount == successCount &&
      other.failureCount == failureCount &&
      other.consecutiveFailures == consecutiveFailures &&
      other.lastSuccessAt == lastSuccessAt &&
      other.lastFailureAt == lastFailureAt &&
      other.lastLatencyMs == lastLatencyMs;

  @override
  int get hashCode => Object.hash(
        protocol,
        successCount,
        failureCount,
        consecutiveFailures,
        lastSuccessAt,
        lastFailureAt,
        lastLatencyMs,
      );
}
