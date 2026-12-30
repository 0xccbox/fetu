/// Единый порядок Слоя 2 маршрутизации: block → proxy → direct.
///
/// Инлайн-правила и бинарные `.srs`-наборы должны сортироваться вместе:
/// иначе поздний `.srs`-блок не перекроет ранний inline-proxy и наоборот.
library;

import '../../split_tunnel/models/rule_action.dart';

/// Стабильная сортировка правил Слоя 2 по действию.
abstract final class SingBoxLayerOrder {
  /// Ранг действия: блокировка важнее прокси и закреплённых серверов,
  /// они — важнее direct.
  static int actionRank(RuleAction action) => switch (action) {
        RuleAction.block => 0,
        RuleAction.proxy => 1,
        RuleAction.server => 1,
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
  ///
  /// Закреплённые выходы (`srv_...`) стоят на одном уровне с `proxy`: они
  /// должны успеть до direct-наборов, но не перекрывать явные блокировки.
  static int jsonRuleRank(Map<String, dynamic> rule) {
    if (rule['action'] == 'reject') return 0;
    final outbound = rule['outbound'];
    if (outbound == RuleAction.proxy.outboundTag) return 1;
    if (outbound is String && outbound.startsWith('srv_')) return 1;
    return 2;
  }
}
