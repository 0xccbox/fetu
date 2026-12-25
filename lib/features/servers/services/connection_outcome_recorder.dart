/// Сохранение итога реального подключения в память сети и скоринга.
///
/// Вынесено из `ServerListController`, чтобы контроллер только делегировал
/// событие, а решение «что запомнить» жило рядом с памятью сети. Записи
/// выполняются строго по очереди: успех и последующий сбой не могут
/// переставиться из-за разной задержки определения сети.
library;

import '../../connection/models/server_node.dart' show ProtocolType;
import 'network_profile_memory.dart';

/// Наблюдатель реального исхода подключения узла.
typedef NodeOutcomeCallback = void Function({
  required String nodeId,
  required String nodeAddress,
  required bool reachable,
});

/// Записывает успехи и сбои подключения для узла и протокола.
class ConnectionOutcomeRecorder {
  /// Создаёт записывающий поверх памяти сети.
  ConnectionOutcomeRecorder({
    NetworkProfileMemory? memory,
    NodeOutcomeCallback? onNodeOutcome,
  })  : _memory = memory,
        _onNodeOutcome = onNodeOutcome;

  final NetworkProfileMemory? _memory;
  final NodeOutcomeCallback? _onNodeOutcome;
  Future<void> _tail = Future<void>.value();

  /// Успех подтверждает узел в этой сети, сбрасывает его сбои и учитывает
  /// успешную работу протокола.
  Future<void> recordSuccess({
    required ProtocolType protocol,
    String? relayId,
    String? nodeId,
    String? nodeAddress,
  }) {
    if (nodeId != null) {
      _notifyOutcome(
        nodeId: nodeId,
        nodeAddress: nodeAddress ?? '',
        reachable: true,
      );
    }
    return _enqueue(() async {
      if (nodeId != null) {
        await _memory?.recordNodeSuccess(
          nodeId: nodeId,
          nodeAddress: nodeAddress ?? '',
        );
      }
      await _memory?.recordSuccess(protocol: protocol, relayId: relayId);
    });
  }

  /// Сбой сохраняет недоступность узла в этой сети и штраф протоколу.
  Future<void> recordFailure({
    String? nodeId,
    String? nodeAddress,
    ProtocolType? protocol,
  }) {
    if (nodeId != null) {
      _notifyOutcome(
        nodeId: nodeId,
        nodeAddress: nodeAddress ?? '',
        reachable: false,
      );
    }
    return _enqueue(() async {
      if (nodeId != null) {
        await _memory?.recordNodeFailure(
          nodeId: nodeId,
          nodeAddress: nodeAddress ?? '',
        );
      }
      if (protocol != null) {
        await _memory?.recordFailure(protocol: protocol);
      }
    });
  }

  void _notifyOutcome({
    required String nodeId,
    required String nodeAddress,
    required bool reachable,
  }) {
    try {
      _onNodeOutcome?.call(
        nodeId: nodeId,
        nodeAddress: nodeAddress,
        reachable: reachable,
      );
    } catch (_) {
      // Наблюдатель UI не должен срывать сохранение в память сети.
    }
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final next = _tail.then((_) => action());
    _tail = next.catchError((Object _) {});
    return next;
  }
}
