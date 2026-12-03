/// Группировка и слияние одноимённых URI-узлов с разными протоколами.
///
/// Выделен из [UriSubscriptionParser] для соблюдения SRP и лимита строк (AGENTS.md #1).
library;

import '../models/node_domain_entry.dart';
import '../models/node_protocol.dart';
import '../models/subscription_node.dart';

/// Утилиты нормализации имён и объединения протоколов одного сервера.
class UriNodeMerger {
  const UriNodeMerger._();

  /// Убирает суффиксы протоколов (` • TCP`, ` • UDP`) из имени узла.
  static String cleanNodeName(String name) {
    var cleaned = name.trim();
    for (final suffix in const [' • TCP', ' • tcp', ' • UDP', ' • udp']) {
      if (cleaned.endsWith(suffix)) {
        cleaned = cleaned.substring(0, cleaned.length - suffix.length).trim();
      }
    }
    return cleaned;
  }

  /// Ключ группировки узлов одного сервера с разными протоколами.
  static String groupKey(SubscriptionNode node) {
    final host = (node.primaryAddress ?? '').trim().toLowerCase();
    final baseName = cleanNodeName(node.name).toLowerCase();
    return '$host|$baseName';
  }

  /// Объединяет [base] и [incoming] в один [SubscriptionNode] без дублей протоколов.
  static SubscriptionNode merge(
    SubscriptionNode base,
    SubscriptionNode incoming,
  ) {
    final seenTypes = {
      for (final protocol in base.protocols) protocol.type,
    };
    final combined = [
      ...base.protocols,
      for (final protocol in incoming.protocols)
        if (!seenTypes.contains(protocol.type)) protocol,
    ]..sort((a, b) => a.priority.compareTo(b.priority));
    final cleanBaseName = cleanNodeName(base.name);
    return SubscriptionNode(
      id: base.id,
      name: cleanBaseName.isEmpty ? base.name : cleanBaseName,
      country: base.country ?? incoming.country,
      city: base.city ?? incoming.city,
      domains: base.domains,
      protocols: List.unmodifiable(combined),
      badges: base.badges.isNotEmpty ? base.badges : incoming.badges,
      domainRotation: base.domainRotation,
    );
  }

  /// Строит узел с одним протоколом и автоопределением кода страны по флагу.
  static SubscriptionNode buildSingleProtocolNode({
    required String id,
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
      id: id,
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

  /// Извлекает двухбуквенный код страны из эмодзи-флага в названии.
  static String? extractCountryCode(String name) {
    final runes = name.runes.toList();
    for (var i = 0; i + 1 < runes.length; i++) {
      final first = runes[i];
      final second = runes[i + 1];
      if (_isRegionalIndicator(first) && _isRegionalIndicator(second)) {
        final a = String.fromCharCode(0x41 + (first - 0x1F1E6));
        final b = String.fromCharCode(0x41 + (second - 0x1F1E6));
        return '$a$b';
      }
    }
    return null;
  }

  static bool _isRegionalIndicator(int rune) =>
      rune >= 0x1F1E6 && rune <= 0x1F1FF;

  /// Определяет тип записи адреса (IP или домен).
  static NodeDomainType domainEntryType(String host) {
    final isIpv4 = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host);
    final isIpv6 = host.contains(':');
    return (isIpv4 || isIpv6) ? NodeDomainType.ip : NodeDomainType.domain;
  }
}
