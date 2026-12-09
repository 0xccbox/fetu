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

  // Reality убирается только при группировке: самостоятельный узел
  // сохраняет исходное название провайдера.
  static String _groupName(String name) => cleanNodeName(name)
      .replaceFirst(RegExp(r' • (?:vless )?reality$', caseSensitive: false), '')
      .trim();

  /// Ключ группировки узлов одного сервера с разными протоколами.
  static String groupKey(SubscriptionNode node) {
    final host = (node.primaryAddress ?? '').trim().toLowerCase();
    final baseName = _groupName(node.name).toLowerCase();
    return '$host|$baseName';
  }

  /// Объединяет [base] и [incoming] в один [SubscriptionNode] без дублей протоколов.
  ///
  /// Итоговый id канонический: берётся у узла с более приоритетным
  /// протоколом (при равенстве — лексикографически меньший), поэтому
  /// склеенный узел получает одинаковый id при любом порядке строк
  /// в подписке.
  static SubscriptionNode merge(
    SubscriptionNode base,
    SubscriptionNode incoming,
  ) {
    final seenTypes = {
      for (final protocol in base.protocols)
        protocol.protocolType ?? protocol.type,
    };
    final combined = [
      ...base.protocols,
      for (final protocol in incoming.protocols)
        if (seenTypes.add(protocol.protocolType ?? protocol.type)) protocol,
    ]..sort((a, b) => a.priority.compareTo(b.priority));
    final cleanBaseName =
        combined.length > 1 ? _groupName(base.name) : cleanNodeName(base.name);
    return SubscriptionNode(
      id: canonicalNodeId(base, incoming),
      name: cleanBaseName.isEmpty ? base.name : cleanBaseName,
      country: base.country ?? incoming.country,
      city: base.city ?? incoming.city,
      domains: base.domains,
      protocols: List.unmodifiable(combined),
      badges: base.badges.isNotEmpty ? base.badges : incoming.badges,
      domainRotation: base.domainRotation,
    );
  }

  /// Детерминированный id пары узлов: не зависит от порядка слияния.
  static String canonicalNodeId(SubscriptionNode a, SubscriptionNode b) {
    final pa = _minPriority(a);
    final pb = _minPriority(b);
    if (pa != pb) return pa < pb ? a.id : b.id;
    return a.id.compareTo(b.id) <= 0 ? a.id : b.id;
  }

  /// Собирает итоговый список узлов, объединяя одинаковые серверы.
  ///
  /// Узлы сливаются в компоненты связности по двум ключам: одинаковый
  /// стабильный id (тот же host:port:type) и одинаковый `host + имя`.
  /// Компоненты строятся через union-find до сборки узлов, поэтому
  /// результат — число узлов, id, набор протоколов — не зависит от
  /// порядка строк подписки (конфлюэнтность).
  static List<SubscriptionNode> mergeByIdentity(
    List<SubscriptionNode> parsed,
  ) {
    if (parsed.length < 2) return List.of(parsed);

    final parent = List<int>.generate(parsed.length, (i) => i);
    int find(int i) {
      while (parent[i] != i) {
        parent[i] = parent[parent[i]];
        i = parent[i];
      }
      return i;
    }

    void union(int a, int b) {
      final ra = find(a);
      final rb = find(b);
      if (ra != rb) parent[ra] = rb;
    }

    final byId = <String, int>{};
    final byGroup = <String, int>{};
    for (var i = 0; i < parsed.length; i++) {
      final node = parsed[i];
      final idIndex = byId[node.id];
      if (idIndex == null) {
        byId[node.id] = i;
      } else {
        union(idIndex, i);
      }
      final groupIndex = byGroup[groupKey(node)];
      if (groupIndex == null) {
        byGroup[groupKey(node)] = i;
      } else {
        union(groupIndex, i);
      }
    }

    // Компоненты в порядке первого появления — порядок списка стабилен.
    final membersByRoot = <int, List<int>>{};
    final rootOrder = <int>[];
    for (var i = 0; i < parsed.length; i++) {
      final root = find(i);
      if (membersByRoot.containsKey(root)) {
        membersByRoot[root]!.add(i);
      } else {
        membersByRoot[root] = [i];
        rootOrder.add(root);
      }
    }

    return List.unmodifiable([
      for (final root in rootOrder)
        _mergeComponent(
          [for (final i in membersByRoot[root]!) parsed[i]],
        ),
    ]);
  }

  /// Сводит компонент к одному узлу, попарно применяя [merge].
  static SubscriptionNode _mergeComponent(List<SubscriptionNode> members) {
    var node = members.first;
    for (final member in members.skip(1)) {
      node = merge(node, member);
    }
    return node;
  }

  static int _minPriority(SubscriptionNode node) => node.protocols.fold(
        1 << 30,
        (min, protocol) => protocol.priority < min ? protocol.priority : min,
      );

  /// Строит узел с одним протоколом и автоопределением кода страны по флагу.
  ///
  /// Идентификатор узла — стабильный `'$type-<hash>'` от `host:port`:
  /// он не зависит от позиции строки в подписке и переживает обновления
  /// (идентичность узла для `NodeLookup`, памяти серверов и закрепления
  /// протокола). Адрес не попадает в id открытым текстом: id сохраняется
  /// в обычном хранилище через preference (AGENTS.md, правило 16).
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
      id: stableNodeId(host: host, port: port, type: type),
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

  /// Стабильный идентификатор URI-узла: `type` + 10 hex-символов
  /// FNV-1a-хеша от `host:port`.
  ///
  /// Один и тот же сервер (host, порт, протокол) получает одинаковый id
  /// при любом порядке строк подписки; смена учётных данных id не меняет.
  static String stableNodeId({
    required String host,
    required int port,
    required String type,
  }) {
    // int на Dart VM — знаковый 64-битный с заворачиванием, поэтому
    // умножение не переполняется. Обрезка до 48 бит гарантирует
    // неотрицательное значение (toUnsigned(64) на VM знак не убирает),
    // id всегда содержит ровно 10 hex-цифр без «минуса».
    var hash = 0xcbf29ce484222325;
    for (final code in '$host:$port'.codeUnits) {
      hash ^= code;
      hash *= 0x100000001b3;
    }
    return '$type-'
        '${hash.toUnsigned(48).toRadixString(16).padLeft(12, '0').substring(0, 10)}';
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
