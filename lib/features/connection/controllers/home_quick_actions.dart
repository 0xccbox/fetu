/// Вспомогательная логика быстрых действий главного экрана:
/// плитка быстрых настроек, ярлыки иконки, виджет и кнопка «Авто» в шторке.
library;

import 'dart:async';

import '../../../core/constants/notification_constants.dart';
import '../../subscription/models/subscription_node.dart';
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
    required ProtocolType? Function(SubscriptionNode node) currentPreference,
    required Future<void> Function(
      SubscriptionNode node,
      ProtocolType? protocol,
    ) chooseProtocol,
  }) async {
    if (node == null || currentPreference(node) == null) return false;
    await chooseProtocol(node, null);
    return currentPreference(node) == null;
  }

  /// Переключает канал активного сервера по быстрому действию из шторки.
  Future<bool> quickSetProtocol({
    required String? protocolName,
    required SubscriptionNode? node,
    required ProtocolType? Function(SubscriptionNode node) currentPreference,
    required Future<void> Function(
      SubscriptionNode node,
      ProtocolType? protocol,
    ) chooseProtocol,
    required Future<bool> Function() setAuto,
  }) async {
    if (node == null) return false;
    final isAuto =
        protocolName == null || protocolName.isEmpty || protocolName == 'auto';
    if (isAuto) return currentPreference(node) == null || await setAuto();
    final matches =
        node.supportedProtocolTypes.where((p) => p.name == protocolName);
    if (matches.isEmpty) return false;
    final target = matches.first;
    if (currentPreference(node) == target &&
        connection.currentNode?.protocol == target) {
      return true;
    }
    await chooseProtocol(node, target);
    return currentPreference(node) == target;
  }
}
