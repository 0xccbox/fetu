/// Поиск узла подписки в текущем снимке списка.
///
/// После обновления подписки объекты узлов пересоздаются, поэтому
/// сравнение только по идентичности теряет активную карточку.
library;

import '../models/subscription_node.dart';

/// Утилиты сопоставления узлов между снимками подписки.
abstract final class NodeLookup {
  const NodeLookup._();

  /// Индекс [target] в [nodes] или -1, если узел не найден.
  ///
  /// Сначала проверяется идентичность объекта (быстрый путь), затем —
  /// уникальный `id`. Повторяющиеся `id` намеренно не сопоставляются,
  /// чтобы не подсветить чужую карточку.
  static int indexOf(List<SubscriptionNode> nodes, SubscriptionNode? target) {
    if (target == null) return -1;
    final exact = nodes.indexWhere((node) => identical(node, target));
    if (exact >= 0) return exact;

    var match = -1;
    for (var index = 0; index < nodes.length; index++) {
      if (nodes[index].id != target.id) continue;
      if (match >= 0) return -1;
      match = index;
    }
    return match;
  }
}
