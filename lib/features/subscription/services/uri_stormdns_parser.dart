/// Разбор ссылок `stormdns://` / `masterdns://` (совместимость WhiteDNS).
///
/// Формат: `stormdns://<base64url(JSON)>`, где JSON имеет схему
/// `whitedns.profile` версии 1: `profile.name`, `profile.server.domain`,
/// `profile.server.encryption_key`, `profile.server.encryption_method`.
library;

import 'dart:convert';

import '../models/subscription_node.dart';
import 'panel_extra_protocol_parser.dart';
import 'uri_node_merger.dart';
import 'vpn_subscription_url.dart';

/// Парсер ссылок StormDNS.
class UriStormDnsParser {
  const UriStormDnsParser._();

  static const Set<String> _schemes = {'stormdns', 'masterdns'};
  static const String _schema = 'whitedns.profile';

  /// Разбирает строку; `null` для битых или небезопасных профилей.
  static SubscriptionNode? parse(String line) {
    final trimmed = line.trim();
    final schemeEnd = trimmed.indexOf('://');
    if (schemeEnd <= 0) return null;
    final scheme = trimmed.substring(0, schemeEnd).toLowerCase();
    if (!_schemes.contains(scheme)) return null;
    var payload = trimmed.substring(schemeEnd + 3).trim();
    final hash = payload.indexOf('#');
    if (hash >= 0) payload = payload.substring(0, hash);
    final question = payload.indexOf('?');
    if (question >= 0) payload = payload.substring(0, question);
    payload = payload.trim();
    if (payload.isEmpty) return null;

    final Object? decoded;
    try {
      final bytes = VpnSubscriptionUrl.decodeBase64(payload);
      decoded = jsonDecode(utf8.decode(bytes, allowMalformed: true));
    } catch (_) {
      return null;
    }
    if (decoded is! Map) return null;
    final root = Map<String, dynamic>.from(decoded);
    final source = <String, dynamic>{};
    String? rawName;
    final schema = root['schema'];
    if (schema != null) {
      if (schema != _schema) return null;
      final version = root['version'] ?? 1;
      if (version is! num || version.toInt() != 1) return null;
      final profile = _asMap(root['profile']);
      final server = _asMap(profile?['server']);
      if (profile == null || server == null) return null;
      source['domains'] = server['domain'];
      source['key'] = server['encryption_key'];
      source['encryption_method'] = server['encryption_method'];
      if (profile['resolvers'] is List) {
        source['resolvers'] = profile['resolvers'];
      }
      rawName = profile['name'] is String ? profile['name'] as String : null;
    } else {
      source['domains'] = root['domains'] ?? root['domain'];
      source['key'] = root['encryption_key'] ?? root['key'];
      source['encryption_method'] =
          root['encryption_method'] ?? root['data_encryption_method'];
      if (root['resolvers'] is List) {
        source['resolvers'] = root['resolvers'];
      } else if (root['dns_servers'] is List) {
        source['resolvers'] = root['dns_servers'];
      }
      rawName = root['name'] is String ? root['name'] as String : null;
    }
    final normalized = PanelExtraProtocolParser.parseStormDns(
      source,
      name: rawName,
    );
    if (normalized == null) return null;
    if (rawName != null && rawName.trim().isNotEmpty) return normalized;
    final domain = normalized.primaryAddress;
    if (domain == null || domain.trim().isEmpty) return normalized;
    return SubscriptionNode(
      id: normalized.id,
      name: UriNodeMerger.cleanNodeName(domain),
      protocols: normalized.protocols,
      country: normalized.country,
      domains: normalized.domains,
    );
  }

  static Map<String, dynamic>? _asMap(Object? raw) {
    if (raw is! Map) return null;
    try {
      return Map<String, dynamic>.from(raw);
    } catch (_) {
      return null;
    }
  }
}
