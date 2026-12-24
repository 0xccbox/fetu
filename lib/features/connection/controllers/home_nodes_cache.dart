/// Кэш объединённого списка узлов и принадлежности подпискам для главного
/// экрана.
library;

import 'dart:collection';

import '../../subscription/controllers/providers_controller.dart';
import '../../subscription/controllers/subscription_controller.dart';
import '../../subscription/models/subscription.dart';
import '../../subscription/models/subscription_node.dart';

/// Кэширует узлы всех не истёкших провайдеров и поиск их источника.
///
/// Главный экран читает [nodes] и [sourceOf] на каждую строку списка и
/// перестроение секций; результат пересобирается только при смене состава
/// провайдеров, снимка подписки или её срока действия.
class HomeNodesCache {
  /// Создаёт кэш поверх [providers].
  HomeNodesCache(this._providers);

  final ProvidersController _providers;

  List<SubscriptionController>? _lastProviders;
  List<Subscription?>? _lastSubscriptions;
  List<bool>? _lastExpired;
  List<SubscriptionNode> _nodes = const <SubscriptionNode>[];
  Map<SubscriptionNode, Subscription> _sources = HashMap.identity();

  /// Все доступные узлы всех не истёкших провайдеров.
  List<SubscriptionNode> get nodes {
    _refresh();
    return _nodes;
  }

  /// Подписка, которой принадлежит [node], или null.
  Subscription? sourceOf(SubscriptionNode node) {
    _refresh();
    return _sources[node];
  }

  void _refresh() {
    final all = _providers.all;
    if (_isFresh(all)) return;
    final nodes = <SubscriptionNode>[];
    final sources = HashMap<SubscriptionNode, Subscription>.identity();
    final subscriptions = <Subscription?>[];
    final expired = <bool>[];
    for (final controller in all) {
      final subscription = controller.subscription;
      final isExpired = controller.isExpired;
      subscriptions.add(subscription);
      expired.add(isExpired);
      if (isExpired) continue;
      final providerNodes = controller.nodes;
      nodes.addAll(providerNodes);
      if (subscription != null) {
        for (final node in providerNodes) {
          sources[node] = subscription;
        }
      }
    }
    _lastProviders = all;
    _lastSubscriptions = subscriptions;
    _lastExpired = expired;
    _nodes = List<SubscriptionNode>.unmodifiable(nodes);
    _sources = sources;
  }

  bool _isFresh(List<SubscriptionController> all) {
    final lastProviders = _lastProviders;
    if (lastProviders == null ||
        lastProviders.length != all.length ||
        _lastSubscriptions!.length != all.length ||
        _lastExpired!.length != all.length) {
      return false;
    }
    for (var i = 0; i < all.length; i++) {
      final controller = all[i];
      if (!identical(lastProviders[i], controller) ||
          !identical(_lastSubscriptions![i], controller.subscription) ||
          _lastExpired![i] != controller.isExpired) {
        return false;
      }
    }
    return true;
  }
}
