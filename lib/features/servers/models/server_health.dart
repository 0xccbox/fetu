/// Результат проверки сервера без подключения VPN.
///
/// Проверка — TCP-рукопожатие с портом узла. Она отвечает на вопрос «сервер
/// принимает соединения?», а не «проходит ли через него трафик»: для узлов
/// без TCP-порта (Hysteria 2, AmneziaWG, WireGuard) честно показываем
/// «не проверить», а не красную точку.
library;

import 'dart:collection';

import 'package:meta/meta.dart';

import '../../subscription/models/subscription_node.dart';

/// Состояние одного сервера после проверки доступности.
enum ServerHealthState {
  /// Проверка ещё идёт.
  checking,

  /// TCP-порт ответил: сервер доступен по сети.
  reachable,

  /// Ни один TCP-порт узла не ответил.
  unreachable,

  /// У узла нет TCP-порта для проверки без подключения.
  unsupported,
}

/// Итог проверки одного узла.
@immutable
class ServerHealthResult {
  /// Создаёт результат проверки.
  const ServerHealthResult({
    required this.state,
    this.latencyMs,
    this.checkedAt,
  });

  /// Итоговое состояние.
  final ServerHealthState state;

  /// Время TCP-рукопожатия, мс (только для [ServerHealthState.reachable]).
  final int? latencyMs;

  /// Когда получен результат.
  final DateTime? checkedAt;
}

/// Снимок проверки серверов одного провайдера.
///
/// Ключи карты — те же объекты узлов, что были переданы в проверку. После
/// обновления подписки объекты пересоздаются, поэтому старые результаты не
/// «прилипают» к новым серверам: [resultFor] вернёт null.
@immutable
class ServerHealthReport {
  /// Создаёт снимок отчёта.
  ServerHealthReport({
    required Map<SubscriptionNode, ServerHealthResult> results,
    this.inProgress = false,
    this.checkedAt,
  }) : results = UnmodifiableMapView<SubscriptionNode, ServerHealthResult>(
          _identityCopy(results),
        );

  static Map<SubscriptionNode, ServerHealthResult> _identityCopy(
    Map<SubscriptionNode, ServerHealthResult> source,
  ) {
    final copy = Map<SubscriptionNode, ServerHealthResult>.identity();
    copy.addAll(source);
    return copy;
  }

  /// Результаты узлов; ключи сравниваются по идентичности объектов.
  final Map<SubscriptionNode, ServerHealthResult> results;

  /// Идёт ли проверка сейчас.
  final bool inProgress;

  /// Когда завершилась (или последний раз обновилась) проверка.
  final DateTime? checkedAt;

  /// Результат для конкретного объекта узла; null — узел не проверялся.
  ServerHealthResult? resultFor(SubscriptionNode node) => results[node];
}
