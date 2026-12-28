/// Дедупликация, нормализация имён и группировка серверов из URI-подписок.
///
/// Склеивает разные каналы одного физического сервера: только на одном и том же
/// адресе (IP/хосте) и с совпадающим корнем имени. Одинаковые имена на разных
/// адресах — это разные серверы, по названию их не объединяем.
library;

import '../../connection/models/node_channel.dart';
import '../models/node_domain_entry.dart';
import '../models/node_protocol.dart';
import '../models/subscription_node.dart';
import 'uri_node_merge_graph.dart';
import 'uri_node_name_normalizer.dart';

/// Инструменты группировки и идентификации URI-узлов.
class UriNodeMerger {
  const UriNodeMerger._();

  /// Приводит имя одиночного узла к аккуратному виду.
  static String cleanNodeName(String name) =>
      UriNodeNameNormalizer.cleanNodeName(name);

  /// Ключ группировки в формате `host|cleanKey` (для отладки и совместимости).
  static String groupKey(SubscriptionNode node) {
    final host = _normalizedHost(node.primaryAddress);
    final parsed = UriNodeNameNormalizer.analyze(
      node.name,
      country: node.country,
    );
    return parsed.key.isEmpty ? '$host|#${node.id}' : '$host|${parsed.key}';
  }

  /// Добавляет недостающие протоколы [incoming] в [base], сохраняя их хост.
  ///
  /// Если хост канала отличается от `base.primaryAddress`, он записывается в
  /// [NodeProtocol.address].
  static SubscriptionNode merge(
    SubscriptionNode base,
    SubscriptionNode incoming,
  ) {
    final baseHost = _normalizedHost(base.primaryAddress);
    final incomingHost = _nonEmptyTrimmed(incoming.primaryAddress);
    final protocolsByKey = <String, NodeProtocol>{};
    void putProtocol(NodeProtocol p, String? ownerHost) {
      final explicitHost = _nonEmptyTrimmed(p.address);
      final host = explicitHost ?? ownerHost;
      final normalized = host != null && host.toLowerCase() != baseHost
          ? p.copyWith(address: host)
          : p;
      final key = UriNodeMergeGraph.channelKeyOf(normalized);
      final current = protocolsByKey[key];
      if (current == null || normalized.priority < current.priority) {
        protocolsByKey[key] = normalized;
      }
    }

    for (final p in base.protocols) {
      putProtocol(p, _nonEmptyTrimmed(base.primaryAddress));
    }
    for (final p in incoming.protocols) {
      putProtocol(p, incomingHost);
    }

    final combined = protocolsByKey.values.toList()
      ..sort((a, b) => a.priority.compareTo(b.priority));
    final resolvedCountry = base.country ??
        incoming.country ??
        extractCountryCode(base.name) ??
        extractCountryCode(incoming.name);
    final cleanedBase = cleanNodeName(base.name);

    return SubscriptionNode(
      id: canonicalNodeId(base, incoming),
      name: cleanedBase.isEmpty ? base.name : cleanedBase,
      country: resolvedCountry,
      city: base.city ?? incoming.city,
      domains: base.domains,
      entries: base.entries.isNotEmpty ? base.entries : incoming.entries,
      protocols: List.unmodifiable(combined),
      badges: base.badges.isNotEmpty ? base.badges : incoming.badges,
      domainRotation: base.domainRotation,
      loadPercent: base.loadPercent ?? incoming.loadPercent,
      weight: base.weight ?? incoming.weight,
      ipType: base.ipType ?? incoming.ipType,
    );
  }

  /// Детерминированный id пары узлов: не зависит от порядка слияния.
  static String canonicalNodeId(SubscriptionNode a, SubscriptionNode b) {
    final pa = UriNodeMergeGraph.minPriority(a);
    final pb = UriNodeMergeGraph.minPriority(b);
    if (pa != pb) return pa < pb ? a.id : b.id;
    return a.id.compareTo(b.id) <= 0 ? a.id : b.id;
  }

  /// Объединяет каналы одного физического сервера без зависимости от порядка строк.
  static List<SubscriptionNode> mergeByIdentity(
    List<SubscriptionNode> parsed,
  ) {
    if (parsed.length < 2) return List.of(parsed);
    final graph = UriNodeMergeGraph.fromNodes(parsed)
      ..mergeExactIds()
      ..mergeSameHostByName()
      ..mergeSameHostByStem();

    final groups = graph.collectComponents();
    return List.unmodifiable([
      for (final members in groups) _mergeComponent(members),
    ]);
  }

  static SubscriptionNode _mergeComponent(List<SubscriptionNode> members) {
    if (members.length == 1) return members.single;
    final ordered = List.of(members)
      ..sort((a, b) {
        final byPriority = UriNodeMergeGraph.minPriority(a)
            .compareTo(UriNodeMergeGraph.minPriority(b));
        if (byPriority != 0) return byPriority;
        final byId = a.id.compareTo(b.id);
        if (byId != 0) return byId;
        final ca = UriNodeNameNormalizer.analyze(a.name).clean;
        final cb = UriNodeNameNormalizer.analyze(b.name).clean;
        final byClean = ca.compareTo(cb);
        return byClean != 0 ? byClean : a.name.compareTo(b.name);
      });

    var merged = ordered.first;
    for (var i = 1; i < ordered.length; i++) {
      merged = merge(merged, ordered[i]);
    }
    final displayName = _pickDisplayName(ordered);
    if (displayName == merged.name) return merged;
    return SubscriptionNode(
      id: merged.id,
      name: displayName,
      country: merged.country,
      city: merged.city,
      domains: merged.domains,
      entries: merged.entries,
      protocols: merged.protocols,
      badges: merged.badges,
      domainRotation: merged.domainRotation,
      loadPercent: merged.loadPercent,
      weight: merged.weight,
      ipType: merged.ipType,
    );
  }

  static String _pickDisplayName(List<SubscriptionNode> ordered) {
    final analyses = [
      for (final node in ordered)
        UriNodeNameNormalizer.analyze(node.name, country: node.country),
    ];
    final nonEmptyKeys = {
      for (final a in analyses)
        if (a.key.isNotEmpty) a.key,
    };
    final nonEmptyStems = {
      for (final a in analyses)
        if (a.stemKey.isNotEmpty) a.stemKey,
    };
    if (nonEmptyStems.length == 1 && nonEmptyKeys.length > 1) {
      for (final a in analyses) {
        if (a.stemDisplay.isNotEmpty) return a.stemDisplay;
      }
    }
    for (final a in analyses) {
      if (a.clean.isNotEmpty) return a.clean;
    }
    return cleanNodeName(ordered.first.name);
  }

  static String? _nonEmptyTrimmed(String? raw) {
    final trimmed = raw?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  static String _normalizedHost(String? raw) =>
      (raw ?? '').trim().toLowerCase();

  /// Строит узел подписки с одним протоколом и стабильным id.
  static SubscriptionNode buildSingleProtocolNode({
    required String name,
    required String host,
    required String type,
    required int port,
    int priority = 1,
    required Map<String, dynamic> credentials,
    Map<String, dynamic> obfuscation = const <String, dynamic>{},
    Map<String, dynamic> reality = const <String, dynamic>{},
  }) {
    return SubscriptionNode(
      id: stableNodeId(
        host: host,
        port: port,
        type: type,
        transport: credentials['transport'] is String
            ? credentials['transport'] as String
            : null,
        sni: credentials['tls_sni'] is String
            ? credentials['tls_sni'] as String
            : null,
        flow: credentials['flow'] is String
            ? credentials['flow'] as String
            : null,
        realityKey: reality['public_key'] is String
            ? reality['public_key'] as String
            : null,
      ),
      name: name,
      country: extractCountryCode(name),
      domains: [
        NodeDomainEntry(
          address: host,
          priority: 1,
          type: domainEntryType(host),
        ),
      ],
      protocols: [
        NodeProtocol(
          type: type,
          port: port,
          priority: priority,
          credentials: credentials,
          obfuscation: obfuscation,
          reality: reality,
        ),
      ],
    );
  }

  /// Детерминированный id узла на основе `host:port:type` и параметров
  /// канала: транспорт, SNI, flow и ключ Reality различают узлы на одном
  /// адресе (A31). Пароли и UUID в хэш не входят.
  static String stableNodeId({
    required String host,
    required int port,
    required String type,
    String? transport,
    String? sni,
    String? flow,
    String? realityKey,
  }) {
    final explicitTransport = NodeChannelKey.normalizeTransport(transport);
    // Для VLESS/VMess отсутствие поля транспорта означает обычный TCP:
    // явный `tcp` и пустое значение должны давать один и тот же id.
    final normalizedType = NodeProtocol.normalizeType(type);
    final normalizedTransport = explicitTransport ??
        (normalizedType == 'vless' || normalizedType == 'vmess' ? 'tcp' : null);
    final normalizedSni = (sni ?? '').trim().toLowerCase();
    final normalizedFlow = (flow ?? '').trim();
    final normalizedReality = (realityKey ?? '').trim();
    final material = <Object?>[
      '$host:$port',
      type,
      normalizedTransport,
      normalizedSni,
      normalizedFlow,
      normalizedReality,
    ].join('|');
    var hash = 0xcbf29ce484222325;
    for (final code in material.codeUnits) {
      hash ^= code;
      hash *= 0x100000001b3;
    }
    return '$type-'
        '${hash.toUnsigned(48).toRadixString(16).padLeft(12, '0').substring(0, 10)}';
  }

  /// Извлекает двухбуквенный ISO-код страны из эмодзи-флага или названия.
  static String? extractCountryCode(String name) =>
      UriNodeNameNormalizer.extractCountryCode(name);

  /// Определяет тип записи адреса (IP или домен).
  static NodeDomainType domainEntryType(String host) =>
      UriNodeNameNormalizer.isIpAddress(host)
          ? NodeDomainType.ip
          : NodeDomainType.domain;
}
