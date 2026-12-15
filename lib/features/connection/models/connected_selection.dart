/// Запись активного выбора узла в [ConnectionController] с сопоставлением origin.
library;

import 'package:meta/meta.dart';

import '../../subscription/models/subscription_node.dart';
import 'server_node.dart';

/// Хранит последний запущенный [ServerNode] и его исходную карточку подписки.
@immutable
class ConnectedSelection {
  /// Создаёт снимок выбора узла.
  const ConnectedSelection({
    required this.node,
    this.origin,
    required this.isSmart,
    this.smartReason,
  });

  /// Запущенный канал сервера.
  final ServerNode node;

  /// Исходный объект выбора (например, [SubscriptionNode] или каскад).
  final Object? origin;

  /// Был ли узел выбран умным выбором.
  final bool isSmart;

  /// Причина умного выбора.
  final String? smartReason;

  /// Соответствует ли текущий [candidate] сохранённому выбору (включая смену хоста
  /// канала внутри того же [SubscriptionNode] при failover).
  bool matches(ServerNode? candidate) {
    if (candidate == null) return false;
    if (identical(candidate, node) ||
        (candidate.id == node.id && candidate.address == node.address)) {
      return true;
    }
    final source = origin;
    if (source is SubscriptionNode) {
      return source.id == candidate.id && source.ownsAddress(candidate.address);
    }
    return false;
  }
}
