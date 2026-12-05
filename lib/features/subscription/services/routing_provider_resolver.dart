/// Выбор провайдера, правила маршрутизации которого действуют сейчас.
///
/// Списки и `.srs`-наборы провайдера придуманы под его серверы, поэтому при
/// подключении к серверу провайдера B применяются правила B, а не основного
/// провайдера A. Класс — чистая логика без Flutter и DI (SRP, правило 11).
library;

import '../../connection/models/server_node.dart';
import '../controllers/subscription_controller.dart';

/// Определяет, чьи правила маршрутизации применять для узла.
class RoutingProviderResolver {
  /// Создаёт резолвер поверх [providers] (основной провайдер — первый).
  const RoutingProviderResolver({
    required List<SubscriptionController> Function() providers,
  }) : _providers = providers;

  final List<SubscriptionController> Function() _providers;

  /// Провайдер, которому принадлежит [node], или null, если не найден.
  ///
  /// Сначала сверяется id вместе с адресом (одинаковые id у разных
  /// провайдеров возможны), затем — по одному id.
  SubscriptionController? ownerOfNode(ServerNode? node) {
    if (node == null) return null;
    final providers = [
      for (final c in _providers())
        if (c.subscription != null && !c.isExpired) c,
    ];
    for (final c in providers) {
      final nodes = c.subscription!.nodes;
      if (nodes
          .any((n) => n.id == node.id && n.primaryAddress == node.address)) {
        return c;
      }
    }
    for (final c in providers) {
      if (c.subscription!.nodes.any((n) => n.id == node.id)) return c;
    }
    return null;
  }

  /// Провайдер для правил: владелец [node], иначе [fallback], иначе основной.
  SubscriptionController? active(
    ServerNode? node, {
    SubscriptionController? fallback,
  }) {
    final owner = ownerOfNode(node);
    if (owner != null) return owner;
    final providers = _providers();
    if (fallback != null && providers.contains(fallback)) return fallback;
    return providers.isEmpty ? null : providers.first;
  }
}
