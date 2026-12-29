/// Подсказки сетевых параметров от провайдера подписки (`features.network_hints`).
///
/// Помимо протокола и MTU провайдер может задать параметры стелса
/// (фрагментация TLS, отпечаток uTLS, запасной порт) для страны или оператора —
/// это позволяет адаптировать клиента к новой волне блокировок без обновления
/// приложения.
library;

import 'package:meta/meta.dart';

import '../../connection/models/server_node.dart';
import '../../servers/models/network_kind.dart';
import '../../servers/models/network_profile.dart';
import '../../servers/models/network_snapshot.dart';

/// Одно правило подсказки для типа сети, страны или оператора.
@immutable
class NetworkHintRule {
  /// Создаёт правило подсказки.
  const NetworkHintRule({
    this.networkKind,
    this.carrierPattern,
    this.countryPattern,
    this.recommendedProtocol,
    this.recommendedPort,
    this.mtu,
    this.tlsFragment = false,
    this.recordFragment,
    this.utlsFingerprint,
  });

  /// Категория сети (`cellular`, `wifi`, `ethernet`).
  final NetworkKind? networkKind;

  /// Паттерн оператора (подстрока названия или MCC-MNC, например «250», «MTS»).
  final String? carrierPattern;

  /// Код страны/региона устройства (`RU`, `IR`, `CN`) или его подстрока.
  final String? countryPattern;

  /// Рекомендуемый протокол для этой сети.
  final ProtocolType? recommendedProtocol;

  /// Рекомендуемый порт (например, 443 для обхода DPI).
  final int? recommendedPort;

  /// Рекомендуемый размер MTU для TUN-интерфейса.
  final int? mtu;

  /// Включить фрагментацию TLS ClientHello для TLS-протоколов.
  final bool tlsFragment;

  /// Фрагментировать записи TLS (`record_fragment`); `null` — не менять.
  final bool? recordFragment;

  /// Отпечаток uTLS (`chrome`, `firefox`, `safari`, `ios`, `android`...).
  final String? utlsFingerprint;

  /// Проверяет, подходит ли подсказка к текущему снимку сети.
  bool matches(NetworkSnapshot snapshot) {
    if (networkKind != null && snapshot.kind != networkKind) {
      return false;
    }
    if (countryPattern != null && countryPattern!.isNotEmpty) {
      final region = snapshot.region?.trim().toLowerCase() ?? '';
      final pattern = countryPattern!.trim().toLowerCase();
      if (region.isEmpty || !region.contains(pattern)) return false;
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

  /// Применяет подсказку к узлу: порт и параметры стелса для TLS-протоколов.
  ///
  /// Возвращает исходный узел, если менять нечего. NaiveProxy управляет TLS
  /// через Cronet и не принимает fragment/utls, поэтому для него меняется
  /// только порт.
  ServerNode applyToNode(ServerNode node) {
    if (node.isModuleTransport) return node;
    final port = recommendedPort;
    final wantsTls = tlsFragment ||
        recordFragment != null ||
        (utlsFingerprint?.trim().isNotEmpty ?? false);
    final supportsTls = _supportsTlsObfuscation(node.protocol);
    if (port == null && (!wantsTls || !supportsTls)) return node;
    final config = Map<String, dynamic>.from(node.config);
    if (port != null && port >= 1 && port <= 65535) {
      if (config.containsKey('server_port')) config['server_port'] = port;
      config['port'] = port;
      config
        ..remove('server_ports')
        ..remove('ports')
        ..remove('mport')
        ..remove('hop_interval');
    }
    if (wantsTls && supportsTls) {
      if (tlsFragment) config['tls_fragment'] = true;
      final record = recordFragment;
      if (record != null) config['tls_record_fragment'] = record;
      final fingerprint = utlsFingerprint?.trim();
      if (fingerprint != null &&
          fingerprint.isNotEmpty &&
          fingerprint.toLowerCase() != 'none') {
        config['utls_fingerprint'] = fingerprint;
      }
    }
    return ServerNode(
      id: node.id,
      name: node.name,
      countryCode: node.countryCode,
      address: node.address,
      protocol: node.protocol,
      config: config,
      channelKey: node.channelKey,
      entryId: node.entryId,
    );
  }

  static bool _supportsTlsObfuscation(ProtocolType protocol) =>
      switch (protocol) {
        ProtocolType.vless ||
        ProtocolType.vlessReality ||
        ProtocolType.vmess ||
        ProtocolType.anytls ||
        ProtocolType.shadowTls ||
        ProtocolType.trojan ||
        ProtocolType.trusttunnel ||
        ProtocolType.masque =>
          true,
        _ => false,
      };

  /// Копия правила с переопределёнными полями (для наложения стелса).
  NetworkHintRule copyWith({
    bool? tlsFragment,
    bool? recordFragment,
    String? utlsFingerprint,
  }) =>
      NetworkHintRule(
        networkKind: networkKind,
        carrierPattern: carrierPattern,
        countryPattern: countryPattern,
        recommendedProtocol: recommendedProtocol,
        recommendedPort: recommendedPort,
        mtu: mtu,
        tlsFragment: tlsFragment ?? this.tlsFragment,
        recordFragment: recordFragment ?? this.recordFragment,
        utlsFingerprint: utlsFingerprint ?? this.utlsFingerprint,
      );

  @override
  bool operator ==(Object other) =>
      other is NetworkHintRule &&
      other.networkKind == networkKind &&
      other.carrierPattern == carrierPattern &&
      other.countryPattern == countryPattern &&
      other.recommendedProtocol == recommendedProtocol &&
      other.recommendedPort == recommendedPort &&
      other.mtu == mtu &&
      other.tlsFragment == tlsFragment &&
      other.recordFragment == recordFragment &&
      other.utlsFingerprint == utlsFingerprint;

  @override
  int get hashCode => Object.hash(
        networkKind,
        carrierPattern,
        countryPattern,
        recommendedProtocol,
        recommendedPort,
        mtu,
        tlsFragment,
        recordFragment,
        utlsFingerprint,
      );

  /// Восстанавливает правило из JSON.
  factory NetworkHintRule.fromJson(Map<String, dynamic> json) {
    final rawKind = json['network_type'] as String? ?? json['kind'] as String?;
    final rawProto =
        json['recommended_protocol'] as String? ?? json['protocol'] as String?;
    final proto = rawProto == null
        ? null
        : ProtocolType.values.where((p) => p.name == rawProto).firstOrNull;
    final rawFragment = json['tls_fragment'] ?? json['fragment'];
    final rawRecord = json['record_fragment'] ?? json['tls_record_fragment'];
    final rawFingerprint =
        json['utls_fingerprint'] ?? json['fingerprint'] ?? json['fp'];
    final fingerprint = rawFingerprint is String &&
            rawFingerprint.trim().isNotEmpty &&
            _fingerprintPattern.hasMatch(rawFingerprint.trim())
        ? rawFingerprint.trim()
        : null;

    return NetworkHintRule(
      networkKind: rawKind == null ? null : NetworkKind.fromName(rawKind),
      carrierPattern: (json['carrier'] as String?)?.trim(),
      countryPattern:
          (json['country'] as String? ?? json['region'] as String?)?.trim(),
      recommendedProtocol: proto,
      recommendedPort: (json['port'] as num?)?.toInt(),
      mtu: NetworkProfile.normalizeMtu((json['mtu'] as num?)?.toInt()),
      tlsFragment: rawFragment == true,
      recordFragment: rawRecord is bool ? rawRecord : null,
      utlsFingerprint: fingerprint,
    );
  }

  static final RegExp _fingerprintPattern = RegExp(r'^[a-z0-9_]{2,24}$');

  /// Сериализует правило в JSON.
  Map<String, dynamic> toJson() => {
        if (networkKind != null) 'network_type': networkKind!.wireName,
        if (carrierPattern != null) 'carrier': carrierPattern,
        if (countryPattern != null) 'country': countryPattern,
        if (recommendedProtocol != null)
          'recommended_protocol': recommendedProtocol!.name,
        if (recommendedPort != null) 'port': recommendedPort,
        if (mtu != null) 'mtu': mtu,
        if (tlsFragment) 'tls_fragment': true,
        if (recordFragment != null) 'record_fragment': recordFragment,
        if (utlsFingerprint != null) 'utls_fingerprint': utlsFingerprint,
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
