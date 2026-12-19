/// Чистый резолвер входов («дверей») узла: порядок, мёртвые и следующая дверь.
///
/// Провайдер сам включает двери, передавая `nodes[].entries[]`; без `entries`
/// клиент работает как раньше. Порядок: статус, затем приоритет, затем id.
library;

import 'node_entry.dart';

/// Порядок и выбор входов одного узла без знания о сети и туннеле.
abstract final class EntryDoorResolver {
  /// Флаг включения переключения дверей в боевом режиме.
  static const bool featureEnabled = true;

  /// Все двери в порядке приоритета, включая мёртвые.
  static List<NodeEntry> allOrdered(Iterable<NodeEntry> entries) =>
      List<NodeEntry>.unmodifiable(_sortedAndUnique(entries));

  /// Все двери, начиная с [preferredId], затем остальные по приоритету.
  static List<NodeEntry> orderedStartingWith(
    Iterable<NodeEntry> entries,
    String? preferredId,
  ) {
    final ordered = _sortedAndUnique(entries);
    final wanted = preferredId?.trim().toLowerCase() ?? '';
    if (wanted.isEmpty) return List<NodeEntry>.unmodifiable(ordered);
    final index = ordered.indexWhere(
      (entry) =>
          entry.id.trim().toLowerCase() == wanted ||
          entry.address.trim().toLowerCase() == wanted,
    );
    if (index <= 0) return List<NodeEntry>.unmodifiable(ordered);
    return List<NodeEntry>.unmodifiable([
      ordered[index],
      for (var i = 0; i < ordered.length; i++)
        if (i != index) ordered[i],
    ]);
  }

  /// Живые двери в порядке приоритета: статус, затем priority.
  static List<NodeEntry> ordered(
    Iterable<NodeEntry> entries, {
    Set<String> deadIds = const <String>{},
  }) {
    final dead = _normalizeIds(deadIds);
    return List<NodeEntry>.unmodifiable(
      _sortedAndUnique(entries).where((entry) => !_isDead(entry, dead)),
    );
  }

  /// Следующая живая дверь того же узла после [currentId].
  ///
  /// Не возвращается назад: если после текущей двери живых больше нет, это
  /// `null` — вызывающий код сам решает, переходить ли на другой узел.
  /// Если [currentId] не найден, возвращается первая живая дверь.
  static NodeEntry? nextDoor(
    Iterable<NodeEntry> entries, {
    String? currentId,
    Set<String> deadIds = const <String>{},
  }) {
    final all = _sortedAndUnique(entries);
    if (all.isEmpty) return null;
    final current = currentId?.trim().toLowerCase() ?? '';
    var start = -1;
    if (current.isNotEmpty) {
      start = all.indexWhere(
        (entry) =>
            entry.id.trim().toLowerCase() == current ||
            entry.address.trim().toLowerCase() == current,
      );
    }
    final dead = _normalizeIds(deadIds);
    for (var i = start + 1; i < all.length; i++) {
      if (!_isDead(all[i], dead)) return all[i];
    }
    return null;
  }

  /// Отсортированный список без дублей: при совпадении id остаётся лучший ранг.
  static List<NodeEntry> _sortedAndUnique(Iterable<NodeEntry> entries) {
    final unique = <String, NodeEntry>{};
    for (final entry in entries) {
      final address = entry.address.trim();
      final id = entry.id.trim();
      if (address.isEmpty) continue;
      final key = id.isEmpty
          ? 'addr:${address.toLowerCase()}'
          : 'id:${id.toLowerCase()}';
      final previous = unique[key];
      if (previous == null || entry.rank < previous.rank) {
        unique[key] = entry;
      }
    }
    final result = unique.values.toList()
      ..sort((a, b) {
        final byRank = a.rank.compareTo(b.rank);
        if (byRank != 0) return byRank;
        final byId = a.id.compareTo(b.id);
        if (byId != 0) return byId;
        return a.address.compareTo(b.address);
      });
    return result;
  }

  static Set<String> _normalizeIds(Set<String> ids) => <String>{
        for (final id in ids)
          if (id.trim().isNotEmpty) id.trim().toLowerCase(),
      };

  static bool _isDead(NodeEntry entry, Set<String> deadIds) {
    final id = entry.id.trim().toLowerCase();
    final address = entry.address.trim().toLowerCase();
    return (id.isNotEmpty && deadIds.contains(id)) || deadIds.contains(address);
  }
}
