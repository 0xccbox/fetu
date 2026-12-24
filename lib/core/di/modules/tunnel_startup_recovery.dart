import 'package:flutter/foundation.dart';

import '../../../features/connection/models/connection_state.dart';
import '../../../features/connection/models/server_node.dart';
import '../../../features/connection/services/vpn_connection_service.dart';
import '../../../features/failover/services/failover_orchestrator.dart';

/// Коллбэк фиксации отказа стартового протокола/узла в памяти сети.
typedef StartupFailureRecorder = void Function(
  String nodeId,
  String? nodeAddress,
  ProtocolType protocol,
);

/// Восстановление после провала стартового зонда реального трафика (`204`).
///
/// Вынесено в отдельный координатор (SRP, изоляция фич), чтобы:
/// 1) до перехода в «Подключено» автоматически перебрать альтернативные каналы
///    и резервные каскады узла через Zero-Drop reload;
/// 2) если ни один канал не пропускает трафик — закрыть мёртвый нативный TUN,
///    не ломая обычный интернет пользователя и оставляя UI в статусе `error`.
class TunnelStartupRecovery {
  /// Создаёт координатор стартового восстановления.
  TunnelStartupRecovery({
    required VpnConnectionService service,
    required FailoverOrchestrator failover,
    StartupFailureRecorder? onFailureRecorded,
    bool Function()? killSwitchEnabled,
  })  : _service = service,
        _failover = failover,
        _onFailureRecorded = onFailureRecorded,
        _killSwitchEnabled = killSwitchEnabled ?? (() => false);

  final VpnConnectionService _service;
  final FailoverOrchestrator _failover;
  final StartupFailureRecorder? _onFailureRecorded;
  final bool Function() _killSwitchEnabled;
  bool _inProgress = false;

  /// Запускает перебор запасных каналов или останавливает мёртвый туннель.
  Future<void> handleVerificationFailure() async {
    if (_inProgress) return;
    final node = _service.currentNode;
    if (node == null || _service.currentState != ConnectionState.error) return;
    // Живой failover уже сам перебирает каналы: его неудачная попытка не
    // должна запускать параллельное восстановление и обрывать перебор
    // (иначе первая же ошибка верификации закрывала бы туннель вместо
    // перехода на следующий канал).
    if (_failover.isFailoverInProgress) return;

    _inProgress = true;
    _onFailureRecorded?.call(node.id, node.address, node.protocol);
    try {
      if (_failover.currentNode == null) {
        await _failover.start(
          node,
          node.protocol,
          availableProtocols: _service.availableProtocols,
          availableCandidates: _service.availableChannels,
          canaryTcpPort: _service.canaryTcpPort,
          startHealthTimer: false,
        );
      }
      final recovered = await _failover.recoverFromTrafficFailure();
      if (recovered && _service.currentState == ConnectionState.connected) {
        _failover.enablePeriodicMonitoring();
        return;
      }
      if (_failover.isFailoverInProgress) return;
      if (_service.currentState == ConnectionState.error) {
        await _finalizeRecoveryError();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TunnelStartupRecovery] failed: ${e.runtimeType}');
      }
      if (!_failover.isFailoverInProgress &&
          _service.currentState == ConnectionState.error) {
        await _finalizeRecoveryError();
      }
    } finally {
      _inProgress = false;
    }
  }

  Future<void> _finalizeRecoveryError() async {
    await _failover.stop();
    if (_killSwitchEnabled()) {
      await _service.engageKillSwitch();
    } else {
      await _service.abortDeadTunnel();
    }
  }
}
