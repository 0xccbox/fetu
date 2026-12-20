/// Сохранение итога реального подключения в память сети и скоринга.
///
/// Вынесено из `ServerListController`, чтобы контроллер только делегировал
/// событие, а решение «что запомнить» жило рядом с памятью сети. Записи
/// выполняются строго по очереди: успех и последующий сбой не могут
/// переставиться из-за разной задержки определения сети.
library;

import '../../connection/models/server_node.dart' show ProtocolType;
import 'network_profile_memory.dart';

/// Записывает успехи и сбои подключения для узла и протокола.
class ConnectionOutcomeRecorder {
  /// Создаёт записывающий поверх памяти сети.
  ConnectionOutcomeRecorder({NetworkProfileMemory? memory}) : _memory = memory;

  final NetworkProfileMemory? _memory;
  Future<void> _tail = Future<void>.value();

  /// Успех подтверждает узел в этой сети, сбрасывает его сбои и учитывает
  /// успешную работу протокола.
  Future<void> recordSuccess({
    required ProtocolType protocol,
    String? relayId,
    String? nodeId,
    String? nodeAddress,
  }) {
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

  Future<void> _enqueue(Future<void> Function() action) {
    final next = _tail.then((_) => action());
    _tail = next.catchError((Object _) {});
    return next;
  }
}
