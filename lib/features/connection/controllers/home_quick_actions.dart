/// Вспомогательная логика быстрых действий главного экрана:
/// плитка быстрых настроек, ярлыки иконки, виджет и кнопка «Авто» в шторке.
library;

import 'dart:async';

import '../../../core/constants/notification_constants.dart';
import '../../subscription/models/subscription_node.dart';
import '../models/node_channel.dart';
import '../models/server_node.dart' show ProtocolType;
import 'connection_controller.dart';

/// Выполняет быстрое подключение и переключение канала активного узла.
///
/// Выделен из `HomeSelectionController` (AGENTS.md №1, SRP).
class HomeQuickActions {
  /// Создаёт координатор быстрых действий поверх [connection].
  const HomeQuickActions({required this.connection});

  /// Контроллер состояния туннеля.
  final ConnectionController connection;

  /// Подключает узел [resolveNode] или ждёт завершения текущего запуска.
  Future<bool> quickConnect({
    required SubscriptionNode? Function() resolveNode,
    required Future<void> Function(SubscriptionNode node) connectTo,
    required bool Function() isDisposed,
    Future<bool> Function()? confirmConnection,
    Duration settleTimeout = NotificationConstants.quickActionConnectTimeout,
  }) async {
    if (connection.state.isActive) return true;
    if (connection.state.isTransitioning) {
      return waitForSettle(settleTimeout, isDisposed: isDisposed);
    }
    var node = resolveNode();
    if (node == null) return false;
    if (confirmConnection != null) {
      if (!await confirmConnection() || isDisposed()) return false;
      if (connection.state.isActive) return true;
      if (connection.state.isTransitioning) {
        return waitForSettle(settleTimeout, isDisposed: isDisposed);
      }
      node = resolveNode();
      if (node == null) return false;
    }
    await connectTo(node);
    if (!isDisposed() && connection.state.isTransitioning) {
      return waitForSettle(settleTimeout, isDisposed: isDisposed);
    }
    return connection.state.isActive;
  }

  /// Ожидает завершения переходного состояния туннеля с таймаутом.
  Future<bool> waitForSettle(
    Duration timeout, {
    required bool Function() isDisposed,
  }) async {
    if (!connection.state.isTransitioning) return connection.state.isActive;
    final settled = Completer<bool>();
    void onConnectionChanged() {
      if (isDisposed()) {
        if (!settled.isCompleted) settled.complete(false);
        return;
      }
      if (!connection.state.isTransitioning && !settled.isCompleted) {
        settled.complete(connection.state.isActive);
      }
    }

    connection.addListener(onConnectionChanged);
    try {
      return await settled.future.timeout(timeout);
    } on TimeoutException {
      return connection.state.isActive;
    } finally {
      connection.removeListener(onConnectionChanged);
    }
  }

  /// Возвращает канал активного сервера в режим «Авто».
  Future<bool> quickSetAuto({
    required SubscriptionNode? node,
    required String? Function(SubscriptionNode node) currentPreference,
    required Future<void> Function(
      SubscriptionNode node,
      NodeChannel? channel,
    ) chooseProtocol,
  }) async {
    if (node == null || currentPreference(node) == null) return false;
    await chooseProtocol(node, null);
    return currentPreference(node) == null;
  }

  /// Переключает канал активного сервера по быстрому действию из шторки.
  ///
  /// [protocolName] — ключ канала из уведомления. Старые уведомления с именем
  /// [ProtocolType] продолжают работать: выбирается первый канал этого типа.
  Future<bool> quickSetProtocol({
    required String? protocolName,
    required SubscriptionNode? node,
    required String? Function(SubscriptionNode node) currentPreference,
    required Future<void> Function(
      SubscriptionNode node,
      NodeChannel? channel,
    ) chooseProtocol,
    required Future<bool> Function() setAuto,
  }) async {
    if (node == null) return false;
    final raw = protocolName?.trim();
    final isAuto = raw == null || raw.isEmpty || raw == 'auto';
    if (isAuto) return currentPreference(node) == null || await setAuto();
    final target = _resolveChannel(node, raw);
    if (target == null) return false;
    if (currentPreference(node) == target.key &&
        connection.currentNode?.effectiveChannelKey == target.key) {
      return true;
    }
    await chooseProtocol(node, target);
    return currentPreference(node) == target.key;
  }

  /// Точный канал по ключу; legacy-имя протокола → первый канал типа.
  static NodeChannel? _resolveChannel(SubscriptionNode node, String key) {
    final exact = node.channelForKey(key);
    if (exact != null) return exact;
    for (final type in ProtocolType.values) {
      if (type.name == key) return node.firstChannelOf(type);
    }
    return null;
  }
}
