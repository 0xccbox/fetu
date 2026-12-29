/// Метаданные `sub.md`-подписок OlcRTC (`#key: value` и `##key: value`).
library;

import '../models/subscription_node.dart';
import 'uri_node_merger.dart';

/// Результат разбора строк URI-подписки с метаданными.
typedef UriSubscriptionParseResult = ({
  List<SubscriptionNode> nodes,
  String name,
});

/// Извлекает глобальное имя и локальные поля серверов OlcRTC.
abstract final class UriSubscriptionMetadata {
  const UriSubscriptionMetadata._();

  static final RegExp _directive = RegExp(
    r'^([a-zA-Z][a-zA-Z0-9_-]{0,31})\s*:\s*(.*)$',
  );

  /// Разбирает строки подписки, применяя `#`/`##` только к OlcRTC.
  static UriSubscriptionParseResult processLines(
    Iterable<String> lines, {
    required bool olcrtcSubscription,
    required int maxRaw,
    required SubscriptionNode? Function(String line) parseLine,
  }) {
    final parsed = <SubscriptionNode>[];
    var name = '';
    for (final line in lines) {
      if (line.startsWith('#')) {
        if (!olcrtcSubscription) continue;
        name = _applyGlobalName(line, name);
        if (parsed.isNotEmpty) {
          parsed[parsed.length - 1] = _applyLocalMetadata(
            parsed.last,
            line,
          );
        }
        continue;
      }
      if (parsed.length >= maxRaw) break;
      final node = parseLine(line);
      if (node != null) parsed.add(node);
    }
    return (nodes: parsed, name: name);
  }

  static String _applyGlobalName(String line, String current) {
    if (current.isNotEmpty || line.startsWith('##')) return current;
    final entry = _parse(line.substring(1));
    if (entry == null || entry.key != 'name') return current;
    return _clean(entry.value) ?? current;
  }

  static SubscriptionNode _applyLocalMetadata(
    SubscriptionNode node,
    String line,
  ) {
    if (!line.startsWith('##') || !_isOlcRtc(node)) return node;
    final entry = _parse(line.substring(2));
    if (entry == null || entry.key != 'name') return node;
    final value = _clean(entry.value);
    if (value == null) return node;
    return SubscriptionNode(
      id: node.id,
      name: value,
      protocols: node.protocols,
      country: node.country,
      city: node.city,
      domains: node.domains,
      entries: node.entries,
      badges: node.badges,
      domainRotation: node.domainRotation,
      loadPercent: node.loadPercent,
      weight: node.weight,
      ipType: node.ipType,
    );
  }

  static bool _isOlcRtc(SubscriptionNode node) =>
      node.protocols.any((protocol) => protocol.protocolType?.name == 'olcrtc');

  static ({String key, String value})? _parse(String raw) {
    final match = _directive.firstMatch(raw.trim());
    if (match == null) return null;
    return (
      key: match.group(1)!.toLowerCase(),
      value: match.group(2)!.trim(),
    );
  }

  static String? _clean(String raw) {
    final value = UriNodeMerger.cleanNodeName(raw);
    if (value.isEmpty || value.length > 256) return null;
    if (value.contains(RegExp(r'[\x00-\x1f\x7f]'))) return null;
    return value;
  }
}
