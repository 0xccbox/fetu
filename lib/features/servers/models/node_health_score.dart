/// Многофакторный рейтинг узла для `SmartNodeScorer` (0..100 баллов).
///
/// См. `docs/reference/УМНЫЙ_ВЫБОР_СЕРВЕРА.md`.
library;

import 'package:meta/meta.dart';

import '../../../core/constants/server_constants.dart';
import '../../connection/models/server_node.dart';

/// Иммутабельная оценка качества маршрута `(Relay -> Exit -> Protocol)`.
@immutable
class NodeHealthScore {
  /// Создаёт результат оценки узла.
  const NodeHealthScore({
    required this.score,
    required this.realDelayMs,
    required this.jitterMs,
    required this.packetLossPercent,
    required this.serverLoadPercent,
    required this.payloadProbePassed,
    required this.networkMemoryBonus,
    this.nodeReliabilityBonus = 0,
    this.inFailureCooldown = false,
    this.recommendedProtocol,
    this.recommendedRelayId,
  });

  /// Итоговый рейтинг (0..100).
  final double score;

  /// Измеренная задержка (мс); `-1`, если TCP-замер для узла неприменим.
  final int realDelayMs;

  /// Джиттер (мс), только из настоящего многократного замера.
  final double jitterMs;

  /// Потеря пакетов (%).
  final double packetLossPercent;

  /// Учтённая нагрузка сервера (%); для неизвестной используется
  /// нейтральное значение [ServerConstants.unknownServerLoadPercent].
  final double serverLoadPercent;

  /// Пройдена ли проверка полезной нагрузки >24 КБ.
  final bool payloadProbePassed;

  /// Бонус памяти текущего сетевого профиля (протокол/релей).
  final double networkMemoryBonus;

  /// Вклад истории реальных подключений узла в этой сети (может быть < 0).
  final double nodeReliabilityBonus;

  /// Был ли узел в жёстком кулдауне свежего сбоя на момент расчёта.
  final bool inFailureCooldown;

  /// Рекомендованный протокол для этой связки.
  final ProtocolType? recommendedProtocol;

  /// Рекомендованный входной каскадный релей (если использовался каскад).
  final String? recommendedRelayId;

  /// Считается ли маршрут заблокированным/непригодным по замеру.
  bool get isBlocked =>
      !payloadProbePassed ||
      packetLossPercent > ServerConstants.maxPacketLossPercent ||
      score <= 0;

  /// Рассчитывает [NodeHealthScore] по спецификации `SmartNodeScorer`.
  ///
  /// [latencyMeasured] = false — у узла нет TCP-порта для рукопожатия
  /// (чисто-UDP протоколы). Такому узлу нельзя ставить ноль за «недоступность»:
  /// задержка для штрафа берётся как [assumedDelayMs] (медиана измеренных
  /// соседей либо [ServerConstants.neutralLatencyMs]). При этом реальная
  /// задержка остаётся неизвестной (`realDelayMs = -1`).
  ///
  /// [serverLoadPercent] = null — провайдер не передал загрузку; используется
  /// нейтральная середина шкалы, а не идеальные 0%.
  factory NodeHealthScore.calculate({
    required int realDelayMs,
    bool latencyMeasured = true,
    int? assumedDelayMs,
    double jitterMs = 0,
    double packetLossPercent = 0,
    double? serverLoadPercent,
    bool payloadProbePassed = true,
    double networkMemoryBonus = 0,
    double nodeReliabilityBonus = 0,
    bool inFailureCooldown = false,
    ProtocolType? recommendedProtocol,
    String? recommendedRelayId,
  }) {
    final effectiveLoad =
        (serverLoadPercent ?? ServerConstants.unknownServerLoadPercent)
            .clamp(0.0, 100.0)
            .toDouble();
    final delayIsInvalid = latencyMeasured && realDelayMs < 0;

    if (!payloadProbePassed ||
        packetLossPercent > ServerConstants.maxPacketLossPercent ||
        delayIsInvalid) {
      return NodeHealthScore(
        score: 0,
        realDelayMs: latencyMeasured ? realDelayMs : -1,
        jitterMs: jitterMs,
        packetLossPercent: packetLossPercent,
        serverLoadPercent: effectiveLoad,
        payloadProbePassed: payloadProbePassed,
        networkMemoryBonus: networkMemoryBonus,
        nodeReliabilityBonus: nodeReliabilityBonus,
        inFailureCooldown: inFailureCooldown,
        recommendedProtocol: recommendedProtocol,
        recommendedRelayId: recommendedRelayId,
      );
    }

    // Одно TCP-рукопожатие не даёт настоящего джиттера, поэтому вес задержки
    // 0.47 сохраняет прежнюю суммарную силу «задержка + синтетический джиттер»
    // (0.35 + 1.2 × 0.1), но без выдачи производной от RTT за отдельный замер.
    final delayForPenalty = latencyMeasured
        ? realDelayMs
        : (assumedDelayMs ?? ServerConstants.neutralLatencyMs);
    final penalty = (delayForPenalty * 0.47) +
        (jitterMs * 1.2) +
        (packetLossPercent * 18.0) +
        (effectiveLoad * 0.4) -
        networkMemoryBonus -
        nodeReliabilityBonus;

    final clamped = (100.0 - (penalty / 4.0)).clamp(0.0, 100.0);

    return NodeHealthScore(
      score: clamped,
      realDelayMs: latencyMeasured ? realDelayMs : -1,
      jitterMs: jitterMs,
      packetLossPercent: packetLossPercent,
      serverLoadPercent: effectiveLoad,
      payloadProbePassed: payloadProbePassed,
      networkMemoryBonus: networkMemoryBonus,
      nodeReliabilityBonus: nodeReliabilityBonus,
      inFailureCooldown: inFailureCooldown,
      recommendedProtocol: recommendedProtocol,
      recommendedRelayId: recommendedRelayId,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NodeHealthScore &&
      other.score == score &&
      other.realDelayMs == realDelayMs &&
      other.serverLoadPercent == serverLoadPercent &&
      other.nodeReliabilityBonus == nodeReliabilityBonus &&
      other.inFailureCooldown == inFailureCooldown &&
      other.recommendedProtocol == recommendedProtocol &&
      other.recommendedRelayId == recommendedRelayId;

  @override
  int get hashCode => Object.hash(
        score,
        realDelayMs,
        serverLoadPercent,
        nodeReliabilityBonus,
        inFailureCooldown,
        recommendedProtocol,
        recommendedRelayId,
      );

  @override
  String toString() => 'NodeHealthScore(score=${score.toStringAsFixed(1)}, '
      'delay=${realDelayMs}ms, load=${serverLoadPercent.toStringAsFixed(0)}%)';
}
