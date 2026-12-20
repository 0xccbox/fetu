/// Статистика реальных подключений конкретного узла в конкретной сети.
///
/// Нужна, чтобы «Умный выбор» помнил не только задержку TCP-рукопожатия, но и
/// результат работы узла: подтверждённый успех повышает доверие, а недавние
/// сбои с затуханием понижают его. Формат сериализации обратно совместим:
/// старые профили сети просто не содержат записи об узле.
library;

import 'package:meta/meta.dart';

import '../../../core/constants/server_constants.dart';

/// Иммутабельная история успехов и сбоев узла в одной сети.
@immutable
class NodeReliabilityStats {
  /// Создаёт запись истории узла.
  const NodeReliabilityStats({
    required this.nodeId,
    this.nodeAddress = '',
    this.successCount = 0,
    this.failureCount = 0,
    this.consecutiveFailures = 0,
    this.lastSuccessAt,
    this.lastFailureAt,
  });

  /// Идентификатор узла из подписки.
  final String nodeId;

  /// Нормализованный адрес входа, через который подключались (может быть '').
  ///
  /// Вместе с [nodeId] отделяет одинаковые id у разных провайдеров/дублей.
  final String nodeAddress;

  /// Ключ записи в профиле сети: `id@адрес`.
  String get nodeKey => NodeReliabilityStats.buildKey(nodeId, nodeAddress);

  /// Строит ключ надёжности из id и адреса входа.
  static String buildKey(String nodeId, [String? nodeAddress]) =>
      '$nodeId@${(nodeAddress ?? '').trim().toLowerCase()}';

  /// Всего подтверждённых успешных подключений.
  final int successCount;

  /// Всего зафиксированных сбоев.
  final int failureCount;

  /// Сбоев подряд; успешное подключение сбрасывает в ноль.
  final int consecutiveFailures;

  /// Время последнего подтверждённого подключения.
  final DateTime? lastSuccessAt;

  /// Время последнего сбоя.
  final DateTime? lastFailureAt;

  /// Штраф за свежие сбои подряд (0..90) с затуханием по времени.
  ///
  /// Логика та же, что у `ProtocolNetworkStats`: свежий сбой весом 25–90
  /// единиц, через 5 минут — 60%, через 30 минут — 25%, через 2 часа — 5%.
  /// Это не даёт навсегда вычеркнуть узел после временной аварии.
  double failurePenalty({DateTime? now}) {
    if (consecutiveFailures <= 0 || lastFailureAt == null) return 0.0;
    final current = now ?? DateTime.now();
    final elapsedMinutes = current.difference(lastFailureAt!).inMinutes;
    if (elapsedMinutes < 0) return 40.0;
    final base = (consecutiveFailures * 25.0).clamp(25.0, 90.0);
    if (elapsedMinutes < 5) return base;
    if (elapsedMinutes < 30) return base * 0.6;
    if (elapsedMinutes < 120) return base * 0.25;
    return base * 0.05;
  }

  /// Вклад узла в рейтинг (в единицах штрафа до деления на 4).
  ///
  /// Без истории — ноль (нейтрально). Недавний сбой даёт отрицательный вклад.
  /// После успеха сбой сброшен, а свежий успех даёт бонус до
  /// [ServerConstants.nodeReliabilityMaxBonus]; старый успех не считается
  /// доказательством для текущей сети.
  double reliabilityBonus({DateTime? now}) {
    final current = now ?? DateTime.now();
    final penalty = failurePenalty(now: current);
    if (penalty > 0) return -penalty;
    final lastSuccess = lastSuccessAt;
    if (lastSuccess == null) return 0.0;
    final age = current.difference(lastSuccess);
    if (age.isNegative || age > ServerConstants.nodeReliabilityFreshness) {
      return 0.0;
    }
    final proven = successCount.clamp(1, 3) / 3.0;
    return ServerConstants.nodeReliabilityMaxBonus * proven;
  }

  /// Идёт ли сейчас жёсткий кулдаун свежего сбоя (3 минуты).
  bool isInCooldown({DateTime? now}) {
    if (consecutiveFailures <= 0 || lastFailureAt == null) return false;
    final age = (now ?? DateTime.now()).difference(lastFailureAt!);
    return age < ServerConstants.nodeFailureCooldown;
  }

  /// Отмечает подтверждённое подключение через узел.
  NodeReliabilityStats recordSuccess({DateTime? at}) {
    return NodeReliabilityStats(
      nodeId: nodeId,
      nodeAddress: nodeAddress,
      successCount: successCount + 1,
      failureCount: failureCount,
      consecutiveFailures: 0,
      lastSuccessAt: at ?? DateTime.now(),
      lastFailureAt: lastFailureAt,
    );
  }

  /// Отмечает сбой подключения или проверки трафика через узел.
  NodeReliabilityStats recordFailure({DateTime? at}) {
    return NodeReliabilityStats(
      nodeId: nodeId,
      nodeAddress: nodeAddress,
      successCount: successCount,
      failureCount: failureCount + 1,
      consecutiveFailures: consecutiveFailures + 1,
      lastSuccessAt: lastSuccessAt,
      lastFailureAt: at ?? DateTime.now(),
    );
  }

  /// Восстанавливает запись из JSON; [nodeId] — запасной ключ из профиля.
  factory NodeReliabilityStats.fromJson(
    Map<String, dynamic> json, {
    String nodeId = '',
    String nodeAddress = '',
  }) {
    final rawId = (json['node_id'] as String? ?? '').trim();
    final rawAddress = (json['node_address'] as String? ?? '').trim();
    return NodeReliabilityStats(
      nodeId: rawId.isEmpty ? nodeId : rawId,
      nodeAddress:
          (rawAddress.isEmpty ? nodeAddress : rawAddress).trim().toLowerCase(),
      successCount: (json['success_count'] as num?)?.toInt() ?? 0,
      failureCount: (json['failure_count'] as num?)?.toInt() ?? 0,
      consecutiveFailures: (json['consecutive_failures'] as num?)?.toInt() ?? 0,
      lastSuccessAt:
          DateTime.tryParse(json['last_success_at'] as String? ?? ''),
      lastFailureAt:
          DateTime.tryParse(json['last_failure_at'] as String? ?? ''),
    );
  }

  /// Сериализует запись для профиля сети.
  Map<String, dynamic> toJson() => {
        'node_id': nodeId,
        if (nodeAddress.isNotEmpty) 'node_address': nodeAddress,
        'success_count': successCount,
        'failure_count': failureCount,
        'consecutive_failures': consecutiveFailures,
        if (lastSuccessAt != null)
          'last_success_at': lastSuccessAt!.toIso8601String(),
        if (lastFailureAt != null)
          'last_failure_at': lastFailureAt!.toIso8601String(),
      };

  @override
  bool operator ==(Object other) =>
      other is NodeReliabilityStats &&
      other.nodeId == nodeId &&
      other.nodeAddress == nodeAddress &&
      other.successCount == successCount &&
      other.failureCount == failureCount &&
      other.consecutiveFailures == consecutiveFailures &&
      other.lastSuccessAt == lastSuccessAt &&
      other.lastFailureAt == lastFailureAt;

  @override
  int get hashCode => Object.hash(
        nodeId,
        nodeAddress,
        successCount,
        failureCount,
        consecutiveFailures,
        lastSuccessAt,
        lastFailureAt,
      );
}
