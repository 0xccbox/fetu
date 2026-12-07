/// Подсказки сетевых параметров от провайдера подписки (`features.network_hints`).
///
/// Позволяет провайдеру VPN передавать клиенту рекомендации по протоколу
/// и безопасному MTU для разных типов сетей (сотовая связь, конкретные операторы MCC-MNC).
library;

import 'package:meta/meta.dart';

import '../../connection/models/server_node.dart';
import '../../servers/models/network_kind.dart';
import '../../servers/models/network_profile.dart';
import '../../servers/models/network_snapshot.dart';

/// Одно правило подсказки для типа сети или оператора.
@immutable
class NetworkHintRule {
  /// Создаёт правило подсказки.
  const NetworkHintRule({
    this.networkKind,
    this.carrierPattern,
    this.recommendedProtocol,
    this.recommendedPort,
    this.mtu,
  });

  /// Категория сети (`cellular`, `wifi`, `ethernet`).
  final NetworkKind? networkKind;

  /// Паттерн оператора (подстрока названия или MCC-MNC, например «250», «MTS»).
  final String? carrierPattern;

  /// Рекомендуемый протокол для этой сети.
  final ProtocolType? recommendedProtocol;

  /// Рекомендуемый порт (например, 443 для обхода DPI).
  final int? recommendedPort;

  /// Рекомендуемый размер MTU для TUN-интерфейса.
  final int? mtu;

  /// Проверяет, подходит ли подсказка к текущему снимку сети.
  bool matches(NetworkSnapshot snapshot) {
    if (networkKind != null && snapshot.kind != networkKind) {
      return false;
    }
    if (carrierPattern != null && carrierPattern!.isNotEmpty) {
      final carrier = snapshot.carrier?.toLowerCase() ?? '';
      final pattern = carrierPattern!.toLowerCase();
      if (!carrier.contains(pattern) &&
          !snapshot.fingerprint.contains(pattern)) {
        return false;
      }
    }
    return true;
  }

  /// Восстанавливает правило из JSON.
  factory NetworkHintRule.fromJson(Map<String, dynamic> json) {
    final rawKind = json['network_type'] as String? ?? json['kind'] as String?;
    final rawProto =
        json['recommended_protocol'] as String? ?? json['protocol'] as String?;
    final proto = rawProto == null
        ? null
        : ProtocolType.values.where((p) => p.name == rawProto).firstOrNull;

    return NetworkHintRule(
      networkKind: rawKind == null ? null : NetworkKind.fromName(rawKind),
      carrierPattern: (json['carrier'] as String?)?.trim(),
      recommendedProtocol: proto,
      recommendedPort: (json['port'] as num?)?.toInt(),
      mtu: NetworkProfile.normalizeMtu((json['mtu'] as num?)?.toInt()),
    );
  }

  /// Сериализует правило в JSON.
  Map<String, dynamic> toJson() => {
        if (networkKind != null) 'network_type': networkKind!.wireName,
        if (carrierPattern != null) 'carrier': carrierPattern,
        if (recommendedProtocol != null)
          'recommended_protocol': recommendedProtocol!.name,
        if (recommendedPort != null) 'port': recommendedPort,
        if (mtu != null) 'mtu': mtu,
      };
}

/// Набор подсказок сети от VPN-провайдера.
@immutable
class SubscriptionNetworkHints {
  /// Создаёт блок подсказок сети.
  const SubscriptionNetworkHints({
    this.enabled = true,
    this.rules = const <NetworkHintRule>[],
  });

  /// Включён ли учёт подсказок провайдера.
  final bool enabled;

  /// Правила подсказок.
  final List<NetworkHintRule> rules;

  /// Подбирает наиболее подходящую подсказку для [snapshot].
  NetworkHintRule? findBestHint(NetworkSnapshot snapshot) {
    if (!enabled || rules.isEmpty) return null;
    for (final rule in rules) {
      if (rule.matches(snapshot)) return rule;
    }
    return null;
  }

  /// Восстанавливает подсказки из JSON.
  factory SubscriptionNetworkHints.fromJson(Map<String, dynamic> json) =>
      SubscriptionNetworkHints(
        enabled: json['enabled'] as bool? ?? true,
        rules: List.unmodifiable([
          for (final entry
              in (json['rules'] as List? ?? json['hints'] as List? ?? const []))
            if (entry is Map<String, dynamic>) NetworkHintRule.fromJson(entry),
        ]),
      );

  /// Сериализует подсказки в JSON.
  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'rules': [for (final r in rules) r.toJson()],
      };
}
