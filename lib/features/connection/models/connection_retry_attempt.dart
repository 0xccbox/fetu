import 'package:meta/meta.dart';

import 'server_node.dart';

/// Последняя попытка подключения для одной кнопки «Повторить» в ошибке.
@immutable
class ConnectionRetryAttempt {
  /// Создаёт снимок последней попытки подключения.
  const ConnectionRetryAttempt(
    this.node,
    this.fallbackNodes,
    this.relayCandidates,
    this.origin,
    this.isSmart,
    this.smartReason,
  );

  /// Основной узел попытки.
  final ServerNode node;

  /// Резервные каналы основного узла.
  final List<ServerNode> fallbackNodes;

  /// Кандидаты каскадного входного узла.
  final List<ServerNode> relayCandidates;

  /// Исходный объект выбора для UI.
  final Object? origin;

  /// Была ли попытка умным выбором.
  final bool isSmart;

  /// Причина умного выбора.
  final String? smartReason;
}
