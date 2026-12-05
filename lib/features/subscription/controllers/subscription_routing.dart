/// Правила маршрутизации провайдера: уникальные id и пакеты для UI/ядра.
library;

import '../../../core/constants/subscription_constants.dart';
import '../../split_tunnel/models/routing_pack.dart';
import '../models/subscription_split_tunnel.dart';
import 'subscription_controller.dart';

/// Расширение [SubscriptionController] для маршрутизации по провайдеру.
extension SubscriptionRouting on SubscriptionController {
  /// Префикс id наборов правил этой подписки.
  ///
  /// У основной подписки пуст (сохранённые переключатели остаются в силе),
  /// у дополнительных — стабильный `x<цифры ключа>-`: наборы разных
  /// провайдеров с одинаковыми id не делят кэш, тег sing-box и переключатель.
  String get routingIdPrefix {
    if (storageKey == SubscriptionConstants.storageKey) return '';
    final tail = storageKey.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final start = tail.length > 8 ? tail.length - 8 : 0;
    return 'x${tail.substring(start)}-';
  }

  /// Пакеты маршрутизации этого провайдера (с учётом [routingIdPrefix]).
  List<RoutingPack> get routingPacks =>
      subscription?.splitTunnel?.toRoutingPacks(idPrefix: routingIdPrefix) ??
      const <RoutingPack>[];

  /// `.srs`-наборы провайдера с уникальными id для загрузки и кэша.
  List<SubscriptionRuleSet> get routingRuleSets => [
        for (final set in subscription?.splitTunnel?.ruleSets ??
            const <SubscriptionRuleSet>[])
          set.withIdPrefix(routingIdPrefix),
      ];
}
