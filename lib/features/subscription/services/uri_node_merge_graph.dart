/// Граф union-find для конфлюэнтной склейки каналов одного физического сервера.
///
/// Выделен из [UriNodeMerger] для соблюдения SRP и лимита 500 строк.
library;

import '../models/node_protocol.dart';
import '../models/subscription_node.dart';
import 'uri_node_name_normalizer.dart';

/// Строит компоненты связности серверов независимо от порядка строк подписки.
class UriNodeMergeGraph {
  UriNodeMergeGraph._({
    required this.nodes,
    required this.hosts,
    required this.countries,
    required this.names,
    required this.parent,
    required this.compCountry,
    required this.compChannels,
    required this.compMinId,
    required this.compMinPriority,
  });

  /// Инициализирует граф по разобранному списку узлов.
  factory UriNodeMergeGraph.fromNodes(List<SubscriptionNode> nodes) {
    final n = nodes.length;
    final hosts = [
      for (final node in nodes)
        (node.primaryAddress ?? '').trim().toLowerCase(),
    ];
    final countries = [
      for (final node in nodes)
        node.country ?? UriNodeNameNormalizer.extractCountryCode(node.name),
    ];
    final names = [
      for (var i = 0; i < n; i++)
        UriNodeNameNormalizer.analyze(nodes[i].name, country: countries[i]),
    ];
    return UriNodeMergeGraph._(
      nodes: nodes,
      hosts: hosts,
      countries: countries,
      names: names,
      parent: List<int>.generate(n, (i) => i),
      compCountry: List<String?>.of(countries),
      compChannels: [
        for (final node in nodes)
          {for (final p in node.protocols) channelKeyOf(p)},
      ],
      compMinId: [for (final node in nodes) node.id],
      compMinPriority: [for (final node in nodes) minPriority(node)],
    );
  }

  /// Исходные узлы.
  final List<SubscriptionNode> nodes;

  /// Нормализованные основные хосты.
  final List<String> hosts;

  /// Извлечённые ISO-коды стран.
  final List<String?> countries;

  /// Профили имён узлов.
  final List<ParsedNodeName> names;

  /// Таблица родителей union-find.
  final List<int> parent;

  /// Страна каждой компоненты.
  final List<String?> compCountry;

  /// Набор ключей каналов каждой компоненты.
  final List<Set<String>> compChannels;

  /// Минимальный id в компоненте.
  final List<String> compMinId;

  /// Минимальный приоритет протокола в компоненте.
  final List<int> compMinPriority;

  /// Ключ канала протокола.
  static String channelKeyOf(NodeProtocol p) =>
      p.channelKey ?? '${p.type}:${p.port}';

  /// Минимальный приоритет протокола среди каналов узла.
  static int minPriority(SubscriptionNode node) => node.protocols.fold(
        999,
        (best, protocol) => protocol.priority < best ? protocol.priority : best,
      );

  /// Находит корень компоненты.
  int find(int x) {
    while (parent[x] != x) {
      parent[x] = parent[parent[x]];
      x = parent[x];
    }
    return x;
  }

  bool _countriesCompatible(String? a, String? b) =>
      a == null || b == null || a == b;

  bool _union(int a, int b, {required bool requireDisjointChannels}) {
    final ra = find(a);
    final rb = find(b);
    if (ra == rb) return false;
    final ca = compCountry[ra];
    final cb = compCountry[rb];
    if (!_countriesCompatible(ca, cb)) return false;
    if (requireDisjointChannels &&
        compChannels[ra].any(compChannels[rb].contains)) {
      return false;
    }
    final (keep, drop) = _compareRoots(ra, rb) <= 0 ? (ra, rb) : (rb, ra);
    parent[drop] = keep;
    compCountry[keep] ??= compCountry[drop];
    compChannels[keep].addAll(compChannels[drop]);
    if (compMinPriority[drop] < compMinPriority[keep]) {
      compMinPriority[keep] = compMinPriority[drop];
    }
    if (compMinId[drop].compareTo(compMinId[keep]) < 0) {
      compMinId[keep] = compMinId[drop];
    }
    return true;
  }

  int _compareRoots(int a, int b) {
    final byPriority = compMinPriority[a].compareTo(compMinPriority[b]);
    if (byPriority != 0) return byPriority;
    return compMinId[a].compareTo(compMinId[b]);
  }

  /// Проход 0: объединяет записи с совпадающим `node.id` в каноническом порядке.
  void mergeExactIds() {
    final byId = <String, List<int>>{};
    for (var i = 0; i < nodes.length; i++) {
      byId.putIfAbsent(nodes[i].id, () => <int>[]).add(i);
    }
    for (final bucket in byId.values) {
      if (bucket.length < 2) continue;
      // Явная страна раньше `null`, чтобы `[null, DE, FR]` и `[FR, DE, null]`
      // всегда склеивались в одинаковые пары.
      bucket.sort((a, b) {
        final ca = countries[a] ?? '~~';
        final cb = countries[b] ?? '~~';
        final byCountry = ca.compareTo(cb);
        if (byCountry != 0) return byCountry;
        final byPriority =
            minPriority(nodes[a]).compareTo(minPriority(nodes[b]));
        if (byPriority != 0) return byPriority;
        final byKey = names[a].key.compareTo(names[b].key);
        return byKey != 0 ? byKey : nodes[a].name.compareTo(nodes[b].name);
      });
      _unionBucketPairwise(bucket, requireDisjointChannels: false);
    }
  }

  /// Проход 1: объединяет каналы одного хоста с общим очищенным именем.
  void mergeSameHostByName() {
    final buckets = <String, List<int>>{};
    for (final r in _sortedRoots()) {
      final host = _uniformHostOf(r);
      final keys = _memberKeysOf(r);
      if (host == null || keys == null) continue;
      for (final key in keys) {
        buckets.putIfAbsent('$host|$key', () => <int>[]).add(r);
      }
    }
    for (final bucket in buckets.values) {
      _unionBucketPairwise(bucket, requireDisjointChannels: true);
    }
  }

  /// Проход 2: объединяет каналы одного хоста с общим корнем имени (`Литва #1` + `#2`).
  ///
  /// Намеренно НЕ объединяет произвольные разные имена (например, `Worker A`
  /// и `Worker B` на общем Cloudflare/CDN IP).
  void mergeSameHostByStem() {
    final stemBuckets = <String, List<int>>{};
    for (final r in _sortedRoots()) {
      final host = _uniformHostOf(r);
      final stems = _memberStemsOf(r);
      if (host == null || stems == null) continue;
      for (final stem in stems) {
        stemBuckets.putIfAbsent('$host|$stem', () => <int>[]).add(r);
      }
    }
    for (final bucket in stemBuckets.values) {
      _unionBucketPairwise(bucket, requireDisjointChannels: true);
    }
  }

  /// Проход 3 (Variant 2): консервативно объединяет каналы на разных хостах.
  ///
  /// Требует: одинаковый очищенный ключ (с сохранением `#1`/`#2`), одинаковую
  /// явную страну, непересекающиеся `channelKey` и хотя бы один явный маркер
  /// канала/транспорта в исходном имени.
  void mergeCrossHostVariants() {
    final buckets = <String, List<int>>{};
    for (final r in _sortedRoots()) {
      final key = _uniformNameKeyOf(r);
      if (key == null) continue;
      buckets.putIfAbsent(key, () => <int>[]).add(r);
    }
    for (final bucket in buckets.values) {
      if (bucket.length < 2) continue;
      for (var i = 0; i < bucket.length; i++) {
        for (var j = i + 1; j < bucket.length; j++) {
          final a = find(bucket[i]);
          final b = find(bucket[j]);
          if (a == b || !_canCrossHostMerge(a, b)) continue;
          _union(a, b, requireDisjointChannels: true);
        }
      }
    }
  }

  bool _canCrossHostMerge(int ra, int rb) {
    final ca = compCountry[ra];
    final cb = compCountry[rb];
    if (ca != cb) return false;
    return _componentHadChannelMarker(ra) || _componentHadChannelMarker(rb);
  }

  void _unionBucketPairwise(
    List<int> bucket, {
    required bool requireDisjointChannels,
  }) {
    if (bucket.length < 2) return;
    for (var i = 0; i < bucket.length; i++) {
      for (var j = i + 1; j < bucket.length; j++) {
        _union(
          bucket[i],
          bucket[j],
          requireDisjointChannels: requireDisjointChannels,
        );
      }
    }
  }

  List<int> _sortedRoots() {
    final roots = <int>{};
    for (var i = 0; i < nodes.length; i++) {
      roots.add(find(i));
    }
    return roots.toList()..sort(_compareRoots);
  }

  String? _uniformHostOf(int root) {
    String? host;
    for (var i = 0; i < nodes.length; i++) {
      if (find(i) != root) continue;
      final h = hosts[i];
      if (h.isEmpty) return null;
      host ??= h;
      if (host != h) return null;
    }
    return host;
  }

  String? _uniformNameKeyOf(int root) {
    String? key;
    for (var i = 0; i < nodes.length; i++) {
      if (find(i) != root) continue;
      final k = names[i].key;
      if (k.isEmpty) return null;
      key ??= k;
      if (key != k) return null;
    }
    return key;
  }

  Set<String>? _memberKeysOf(int root) {
    final keys = <String>{};
    for (var i = 0; i < nodes.length; i++) {
      if (find(i) != root) continue;
      final k = names[i].key;
      if (k.isEmpty) return null;
      keys.add(k);
    }
    return keys.isEmpty ? null : keys;
  }

  Set<String>? _memberStemsOf(int root) {
    final stems = <String>{};
    for (var i = 0; i < nodes.length; i++) {
      if (find(i) != root) continue;
      final s = names[i].stemKey;
      if (s.isEmpty) return null;
      stems.add(s);
    }
    return stems.isEmpty ? null : stems;
  }

  bool _componentHadChannelMarker(int root) {
    for (var i = 0; i < nodes.length; i++) {
      if (find(i) == root && names[i].hadChannelMarker) return true;
    }
    return false;
  }

  /// Собирает итоговые компоненты после завершения проходов.
  List<List<SubscriptionNode>> collectComponents() {
    final byRoot = <int, List<SubscriptionNode>>{};
    for (var i = 0; i < nodes.length; i++) {
      byRoot.putIfAbsent(find(i), () => <SubscriptionNode>[]).add(nodes[i]);
    }
    return byRoot.values.toList();
  }
}
