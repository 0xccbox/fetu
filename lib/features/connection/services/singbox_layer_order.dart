/// Единый порядок Слоя 2 маршрутизации: block → proxy → direct.
///
/// Инлайн-правила и бинарные `.srs`-наборы должны сортироваться вместе:
/// иначе поздний `.srs`-блок не перекроет ранний inline-proxy и наоборот.
library;

import '../../split_tunnel/models/rule_action.dart';

/// Стабильная сортировка правил Слоя 2 по действию.
abstract final class SingBoxLayerOrder {
  /// Ранг действия: блокировка важнее прокси, прокси важнее direct.
  static int actionRank(RuleAction action) => switch (action) {
        RuleAction.block => 0,
        RuleAction.proxy => 1,
        RuleAction.direct => 2,
      };

  /// Стабильно сортирует элементы по рангу действия (равные сохраняют порядок).
  static List<T> byAction<T>(
    Iterable<T> items,
    RuleAction Function(T item) actionOf,
  ) {
    final list = items.toList();
    final order = List<int>.generate(list.length, (index) => index);
    final byIndex = <int, T>{for (var i = 0; i < list.length; i++) i: list[i]};
    order.sort((a, b) {
      final rank = actionRank(actionOf(byIndex[a] as T))
          .compareTo(actionRank(actionOf(byIndex[b] as T)));
      return rank != 0 ? rank : a.compareTo(b);
    });
    return [for (final index in order) byIndex[index] as T];
  }

  /// Ранг уже собранного route-правила sing-box по его JSON.
  static int jsonRuleRank(Map<String, dynamic> rule) {
    if (rule['action'] == 'reject') return 0;
    if (rule['outbound'] == RuleAction.proxy.outboundTag) return 1;
    return 2;
  }
}
