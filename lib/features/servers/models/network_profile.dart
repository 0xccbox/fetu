/// Профиль сети и сохранённые предпочтения протоколов.
library;

import 'package:meta/meta.dart';

import '../../connection/models/server_node.dart';
import 'network_kind.dart';
import 'node_reliability_stats.dart';
import 'protocol_network_stats.dart';

/// Обратно-совместимая запись предпочтения для [SmartNodeScorer].
@immutable
class NetworkProfilePreference {
  /// Создаёт запись предпочтения.
  const NetworkProfilePreference({
    required this.fingerprint,
    required this.protocol,
    this.relayId,
    required this.updatedAt,
  });

  /// Хешированный отпечаток сети.
  final String fingerprint;

  /// Протокол, успешно работавший в этой сети.
  final ProtocolType protocol;

  /// Входной каскадный релей (если использовался).
  final String? relayId;

  /// Время последнего подтверждения.
  final DateTime updatedAt;

  /// Восстанавливает запись из JSON.
  factory NetworkProfilePreference.fromJson(Map<String, dynamic> json) =>
      NetworkProfilePreference(
        fingerprint: json['fingerprint'] as String? ?? 'default',
        protocol: ProtocolType.values.firstWhere(
          (p) => p.name == json['protocol'],
          orElse: () => ProtocolType.vlessReality,
        ),
        relayId: json['relay_id'] as String?,
        updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );

  /// Сериализует запись в JSON.
  Map<String, dynamic> toJson() => {
        'fingerprint': fingerprint,
        'protocol': protocol.name,
        if (relayId != null) 'relay_id': relayId,
        'updated_at': updatedAt.toIso8601String(),
      };
}

/// Сохранённый профиль конкретной физической сети.
@immutable
class NetworkProfile {
  /// Создаёт профиль сети.
  const NetworkProfile({
    required this.fingerprint,
    required this.kind,
    required this.displayName,
    this.isTrusted = false,
    this.preferredProtocol,
    this.preferredRelayId,
    this.customMtu,
    this.stats = const <ProtocolType, ProtocolNetworkStats>{},
    this.nodeReliability = const <String, NodeReliabilityStats>{},
    required this.updatedAt,
  });

  /// Обезличенный отпечаток сети (`wifi:<hash>`, `cell:<mcc_mnc>`, `eth:wired`).
  final String fingerprint;

  /// Тип сети.
  final NetworkKind kind;

  /// Название сети для UI (например, «Домашний Wi-Fi», «Мобильный интернет»).
  final String displayName;

  /// Помечена ли сеть пользователем как доверенная (например, домашний роутер).
  final bool isTrusted;

  /// Явно выбранный или исторически лучший протокол.
  final ProtocolType? preferredProtocol;

  /// Предпочтительный входной релей каскада.
  final String? preferredRelayId;

  /// Индивидуальный MTU для этой сети (если замерен или настроен).
  final int? customMtu;

  /// Статистика по каждому протестированному протоколу.
  final Map<ProtocolType, ProtocolNetworkStats> stats;

  /// История реальных подключений узлов именно в этой сети (`id → статистика`).
  final Map<String, NodeReliabilityStats> nodeReliability;

  /// Время последнего обновления профиля.
  final DateTime updatedAt;

  /// Преобразует в легковесный [NetworkProfilePreference] для скорера.
  NetworkProfilePreference? toPreference() {
    final proto = preferredProtocol;
    if (proto == null) return null;
    return NetworkProfilePreference(
      fingerprint: fingerprint,
      protocol: proto,
      relayId: preferredRelayId,
      updatedAt: updatedAt,
    );
  }

  /// Выбирает лучший протокол из [candidates] с учётом штрафов затухания и типа сети.
  ProtocolType selectBestProtocol(
    List<ProtocolType> candidates, {
    DateTime? now,
  }) {
    if (candidates.isEmpty) return ProtocolType.vlessReality;
    if (candidates.length == 1) return candidates.first;

    // Пользовательское закрепление имеет наивысший приоритет
    if (preferredProtocol != null && candidates.contains(preferredProtocol)) {
      return preferredProtocol!;
    }

    final scored = candidates.map((p) {
      final pStats = stats[p];
      final penalty = pStats?.calculatePenalty(now: now) ?? 0.0;

      // Если сотовая связь, и UDP протокол (Hysteria2/AmneziaWG) уже имеет сбои,
      // даём дополнительный штраф за риск глушения UDP сотовым оператором
      double cellularPenalty = 0.0;
      if (kind.isCellular && p.isUdp) {
        if (pStats != null && pStats.consecutiveFailures > 0) {
          cellularPenalty = 30.0;
        }
      }

      // Базовый вес от приоритета (hysteria2: 1 -> 10, mieru: 5 -> 50)
      final baseWeight = p.priority * 5.0;
      final totalScore = baseWeight + penalty + cellularPenalty;
      return (protocol: p, score: totalScore);
    }).toList();

    scored.sort((a, b) => a.score.compareTo(b.score));
    return scored.first.protocol;
  }

  /// Фиксирует успешную работу протокола в профиле.
  NetworkProfile recordSuccess({
    required ProtocolType protocol,
    String? relayId,
    int? latencyMs,
    DateTime? at,
  }) {
    final timestamp = at ?? DateTime.now();
    final currentStats =
        stats[protocol] ?? ProtocolNetworkStats(protocol: protocol);
    final nextStats =
        currentStats.recordSuccess(latencyMs: latencyMs, at: timestamp);

    final updatedMap = Map<ProtocolType, ProtocolNetworkStats>.from(stats)
      ..[protocol] = nextStats;

    return copyWith(
      preferredProtocol: protocol,
      preferredRelayId: relayId ?? preferredRelayId,
      stats: Map.unmodifiable(updatedMap),
      updatedAt: timestamp,
    );
  }

  /// Фиксирует сбой или таймаут протокола в профиле.
  NetworkProfile recordFailure({
    required ProtocolType protocol,
    DateTime? at,
  }) {
    final timestamp = at ?? DateTime.now();
    final currentStats =
        stats[protocol] ?? ProtocolNetworkStats(protocol: protocol);
    final nextStats = currentStats.recordFailure(at: timestamp);

    final updatedMap = Map<ProtocolType, ProtocolNetworkStats>.from(stats)
      ..[protocol] = nextStats;

    // Если текущий preferredProtocol потерпел сбой, снимаем закрепление
    final newPreferred =
        preferredProtocol == protocol ? null : preferredProtocol;

    return copyWith(
      preferredProtocol: newPreferred,
      stats: Map.unmodifiable(updatedMap),
      updatedAt: timestamp,
    );
  }

  /// Отмечает подтверждённое подключение через узел [nodeId] в этой сети.
  NetworkProfile recordNodeSuccess({
    required String nodeId,
    String nodeAddress = '',
    DateTime? at,
  }) {
    final timestamp = at ?? DateTime.now();
    final address = nodeAddress.trim().toLowerCase();
    final key = NodeReliabilityStats.buildKey(nodeId, address);
    final current = nodeReliability[key] ??
        NodeReliabilityStats(nodeId: nodeId, nodeAddress: address);
    final updated = Map<String, NodeReliabilityStats>.from(nodeReliability)
      ..[key] = current.recordSuccess(at: timestamp);
    return copyWith(
      nodeReliability: Map.unmodifiable(updated),
      updatedAt: timestamp,
    );
  }

  /// Отмечает сбой подключения/проверки трафика узла [nodeId] в этой сети.
  NetworkProfile recordNodeFailure({
    required String nodeId,
    String nodeAddress = '',
    DateTime? at,
  }) {
    final timestamp = at ?? DateTime.now();
    final address = nodeAddress.trim().toLowerCase();
    final key = NodeReliabilityStats.buildKey(nodeId, address);
    final current = nodeReliability[key] ??
        NodeReliabilityStats(nodeId: nodeId, nodeAddress: address);
    final updated = Map<String, NodeReliabilityStats>.from(nodeReliability)
      ..[key] = current.recordFailure(at: timestamp);
    return copyWith(
      nodeReliability: Map.unmodifiable(updated),
      updatedAt: timestamp,
    );
  }

  /// Восстанавливает профиль из JSON.
  factory NetworkProfile.fromJson(Map<String, dynamic> json) {
    final rawStats = json['stats'];
    final parsedStats = <ProtocolType, ProtocolNetworkStats>{};
    if (rawStats is Map<String, dynamic>) {
      for (final entry in rawStats.entries) {
        final proto =
            ProtocolType.values.where((p) => p.name == entry.key).firstOrNull;
        if (proto != null && entry.value is Map<String, dynamic>) {
          parsedStats[proto] = ProtocolNetworkStats.fromJson(
            entry.value as Map<String, dynamic>,
          );
        }
      }
    }

    final parsedReliability = <String, NodeReliabilityStats>{};
    final rawReliability = json['node_reliability'];
    if (rawReliability is Map) {
      for (final entry in rawReliability.entries) {
        if (entry.key is! String || entry.value is! Map) continue;
        final id = entry.key as String;
        if (id.isEmpty) continue;
        final separator = id.indexOf('@');
        final fallbackId = separator < 0 ? id : id.substring(0, separator);
        final fallbackAddress =
            separator < 0 ? '' : id.substring(separator + 1);
        final stats = NodeReliabilityStats.fromJson(
          Map<String, dynamic>.from(entry.value as Map),
          nodeId: fallbackId,
          nodeAddress: fallbackAddress,
        );
        parsedReliability[stats.nodeKey] = stats;
      }
    }

    final rawProto =
        json['preferred_protocol'] as String? ?? json['protocol'] as String?;
    final proto = rawProto == null
        ? null
        : ProtocolType.values.where((p) => p.name == rawProto).firstOrNull;

    return NetworkProfile(
      fingerprint: json['fingerprint'] as String? ?? 'default',
      kind: NetworkKind.fromName(json['kind'] as String?),
      displayName: json['display_name'] as String? ?? 'Сеть',
      isTrusted: json['is_trusted'] as bool? ?? false,
      preferredProtocol: proto,
      preferredRelayId:
          json['preferred_relay_id'] as String? ?? json['relay_id'] as String?,
      customMtu: normalizeMtu((json['custom_mtu'] as num?)?.toInt()),
      stats: Map.unmodifiable(parsedStats),
      nodeReliability: Map.unmodifiable(parsedReliability),
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  /// Минимальный валидный MTU с учётом IPv6 ULA адреса TUN (RFC 8200).
  static const int minValidMtu = 1280;

  /// Максимальный допустимый MTU.
  static const int maxValidMtu = 9000;

  /// Возвращает [mtu], если он в диапазоне `[minValidMtu, maxValidMtu]`, иначе `null`.
  static int? normalizeMtu(int? mtu) =>
      (mtu != null && mtu >= minValidMtu && mtu <= maxValidMtu) ? mtu : null;

  /// Сериализует профиль в JSON.
  Map<String, dynamic> toJson() => {
        'fingerprint': fingerprint,
        'kind': kind.wireName,
        'display_name': displayName,
        'is_trusted': isTrusted,
        if (preferredProtocol != null)
          'preferred_protocol': preferredProtocol!.name,
        if (preferredRelayId != null) 'preferred_relay_id': preferredRelayId,
        if (customMtu != null) 'custom_mtu': customMtu,
        'stats': {
          for (final entry in stats.entries)
            entry.key.name: entry.value.toJson(),
        },
        if (nodeReliability.isNotEmpty)
          'node_reliability': {
            for (final entry in nodeReliability.entries)
              entry.key: entry.value.toJson(),
          },
        'updated_at': updatedAt.toIso8601String(),
      };

  /// Создаёт копию профиля с обновлёнными полями.
  NetworkProfile copyWith({
    String? fingerprint,
    NetworkKind? kind,
    String? displayName,
    bool? isTrusted,
    ProtocolType? preferredProtocol,
    String? preferredRelayId,
    bool clearPreferredRelayId = false,
    int? customMtu,
    bool clearCustomMtu = false,
    Map<ProtocolType, ProtocolNetworkStats>? stats,
    Map<String, NodeReliabilityStats>? nodeReliability,
    DateTime? updatedAt,
  }) =>
      NetworkProfile(
        fingerprint: fingerprint ?? this.fingerprint,
        kind: kind ?? this.kind,
        displayName: displayName ?? this.displayName,
        isTrusted: isTrusted ?? this.isTrusted,
        preferredProtocol: preferredProtocol ?? this.preferredProtocol,
        preferredRelayId: clearPreferredRelayId
            ? null
            : (preferredRelayId ?? this.preferredRelayId),
        customMtu: clearCustomMtu ? null : (customMtu ?? this.customMtu),
        stats: stats ?? this.stats,
        nodeReliability: nodeReliability ?? this.nodeReliability,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  @override
  bool operator ==(Object other) =>
      other is NetworkProfile &&
      other.fingerprint == fingerprint &&
      other.kind == kind &&
      other.isTrusted == isTrusted &&
      other.preferredProtocol == preferredProtocol &&
      other.preferredRelayId == preferredRelayId &&
      other.customMtu == customMtu;

  @override
  int get hashCode => Object.hash(
        fingerprint,
        kind,
        isTrusted,
        preferredProtocol,
        preferredRelayId,
        customMtu,
      );
}
