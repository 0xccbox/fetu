/// Сохранение итога реального подключения в память сети и скоринга.
///
/// Вынесено из `ServerListController`, чтобы контроллер только делегировал
/// событие, а решение «что запомнить» жило рядом с памятью сети. Записи
/// выполняются строго по очереди: успех и последующий сбой не могут
/// переставиться из-за разной задержки определения сети.
library;

import 'package:meta/meta.dart';

import '../../../core/constants/protocol_constants.dart';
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
    @visibleForTesting DateTime Function()? clock,
  })  : _memory = memory,
        _onNodeOutcome = onNodeOutcome,
        _clock = clock ?? DateTime.now;

  final NetworkProfileMemory? _memory;
  final NodeOutcomeCallback? _onNodeOutcome;
  final DateTime Function() _clock;
  final Map<String, DateTime> _lastNodeSuccessAt = <String, DateTime>{};
  Future<void> _tail = Future<void>.value();

  /// Ключ узла в конкретной сети: успех в другой сети считается отдельно.
  Future<String> _successKey(String nodeId, String? nodeAddress) async {
    final fingerprint = await _memory?.currentFingerprint() ?? '';
    return '$fingerprint|$nodeId@${(nodeAddress ?? '').toLowerCase()}';
  }

  /// Чистый предикат для тестов: можно ли записывать повторный успех узла
  /// при последнем времени успеха [lastAt] и текущем времени [now].
  @visibleForTesting
  static bool shouldRecordRepeatedNodeSuccess(
    DateTime? lastAt,
    DateTime now,
  ) =>
      lastAt == null ||
      now.difference(lastAt).abs() >= ProtocolConstants.nodeSuccessDedupWindow;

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
        final key = await _successKey(nodeId, nodeAddress);
        final now = _clock();
        if (shouldRecordRepeatedNodeSuccess(_lastNodeSuccessAt[key], now)) {
          _lastNodeSuccessAt[key] = now;
          await _memory?.recordNodeSuccess(
            nodeId: nodeId,
            nodeAddress: nodeAddress ?? '',
          );
        }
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
        _lastNodeSuccessAt.remove(await _successKey(nodeId, nodeAddress));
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
