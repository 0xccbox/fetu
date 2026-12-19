import 'dart:async';

import 'package:fetu/core/constants/strict_isolation_constants.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/exit_network_identity.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/environment_readiness_checker.dart';
import 'package:fetu/features/connection/services/exit_ip_probe.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/models/failover_event.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/strict_isolation_settings.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter/foundation.dart';

/// Резолвер метаданных подписки для активного [ServerNode] (тип IP и страна).
typedef StrictSubscriptionNodeResolver = SubscriptionNode? Function(
  ServerNode? node,
);

/// Координатор режима «Строгая изоляция» (Lockdown, Вариант 1).
///
/// Управляет:
/// - применением строгой политики (Global, remote-dns, Kill Switch, сброс сокетов);
/// - закреплением выходного IP/страны (IP Pinning) с удержанием Kill Switch при
///   неожиданной смене выхода (failover, смена NAT, тихая ротация узла);
/// - обновлением индикатора готовности окружения (часовой пояс, язык, тип IP).
class StrictIsolationCoordinator extends ChangeNotifier {
  /// Создаёт координатор строгой изоляции.
  StrictIsolationCoordinator({
    required SettingsController settings,
    required VpnConnectionService vpnService,
    required ConnectionController connection,
    required FailoverOrchestrator failover,
    ExitIpProbe? exitProbe,
    StrictSubscriptionNodeResolver? subscriptionNodeResolver,
    Duration? recheckInterval,
  })  : _settings = settings,
        _vpnService = vpnService,
        _connection = connection,
        _failover = failover,
        _exitProbe = exitProbe ?? ExitIpProbe(),
        _subscriptionNodeResolver = subscriptionNodeResolver,
        _recheckInterval =
            recheckInterval ?? StrictIsolationConstants.exitRecheckInterval;

  final SettingsController _settings;
  final VpnConnectionService _vpnService;
  final ConnectionController _connection;
  final FailoverOrchestrator _failover;
  final ExitIpProbe _exitProbe;
  final StrictSubscriptionNodeResolver? _subscriptionNodeResolver;
  final Duration _recheckInterval;

  StreamSubscription<ConnectionState>? _stateSub;
  StreamSubscription<FailoverEvent>? _failoverSub;
  StreamSubscription<ServerNode>? _nodeSub;
  Timer? _recheckTimer;

  ExitNetworkIdentity? _pinnedExit;
  ExitNetworkIdentity? _lastExit;
  ExitIpMismatch? _ipMismatch;
  EnvironmentReadiness? _readiness;
  String? _pinnedNodeId;
  bool _isCheckingExit = false;
  bool _isHandlingMismatchAction = false;
  int _probeGeneration = 0;
  int _settingsGeneration = 0;
  StrictIsolationSettings? _lastAppliedSettings;
  bool _disposed = false;

  ServerNode? _heldNode;
  List<ServerNode> _heldCandidates = const <ServerNode>[];
  List<ServerNode> _heldRelays = const <ServerNode>[];
  bool _heldIsSmart = false;
  String? _heldSmartReason;

  /// Активен ли режим строгой изоляции.
  bool get isEnabled => _settings.strictIsolationEnabled;

  /// Закрывать ли локальную сеть в строгом режиме.
  bool get blockLan => _settings.strictIsolationSettings.blockLan;

  /// Проверять и закреплять ли выходной IP/страну.
  bool get pinExitIp => _settings.strictIsolationSettings.pinExitIp;

  /// Закреплённый выходной адрес и страна (null — ещё не определён).
  ExitNetworkIdentity? get pinnedExit => _pinnedExit;

  /// Последний определённый выходной адрес через туннель.
  ExitNetworkIdentity? get lastExit => _lastExit;

  /// Идентификатор узла, к которому привязан текущий якорь IP.
  String? get pinnedNodeId => _pinnedNodeId;

  /// Неожиданное изменение выходного адреса, удерживающее Kill Switch.
  ExitIpMismatch? get ipMismatch => _ipMismatch;

  /// Актуальная сводка готовности окружения.
  EnvironmentReadiness get readiness => _readiness ?? _evaluateReadiness();

  /// Активен ли сейчас VPN-туннель (для UI без кросс-импорта контроллера).
  bool get isTunnelConnected => _vpnService.currentState.isActive;

  /// Удерживает ли сейчас Kill Switch блокировку сети после сбоя.
  bool get isKillSwitchHold => _vpnService.isKillSwitchActive;

  /// Поддерживается ли системный post-crash Kill Switch на текущей платформе.
  bool get isKillSwitchSupported => _vpnService.isKillSwitchSupported;

  /// Статус доступности системного Kill Switch и причина при отказе.
  KillSwitchAvailability get killSwitchAvailability =>
      _vpnService.killSwitchAvailability;

  /// Активен ли Kill Switch с учётом строгой изоляции и платформы.
  bool get effectiveKillSwitchEnabled => _settings.effectiveKillSwitchEnabled;

  /// Идёт ли сейчас проверка внешнего IP через туннель.
  bool get isCheckingExit => _isCheckingExit;

  /// Запускает наблюдение за состоянием туннеля и событиями failover.
  void start() {
    _failover.setStrictSameExitOnly(isEnabled);
    if (_stateSub == null) _settings.addListener(_safeNotify);
    _stateSub ??= _vpnService.stateStream.listen(_handleTunnelState);
    _failoverSub ??= _failover.failoverEvents.listen(_handleFailover);
    _nodeSub ??= _connection.nodeChanges.listen(_handleNodeChange);
    _rebuildReadiness();
    unawaited(_syncInitialReadiness());
    if (_vpnService.currentState == ConnectionState.connected) {
      _captureActiveSelection();
      if (isEnabled) {
        _startRecheckTimer();
        unawaited(verifyExitIp());
      }
    }
  }

  /// Включает или выключает строгую изоляцию с сохранением в настройках.
  Future<void> setEnabled(bool enabled) =>
      _settings.setStrictIsolationEnabled(enabled);

  /// Переключает блокировку локальной сети внутри строгой изоляции.
  Future<void> setBlockLan(bool enabled) =>
      _settings.setStrictIsolationSettings(
        _settings.strictIsolationSettings.copyWith(blockLan: enabled),
      );

  /// Переключает закрепление выходного IP/страны внутри строгой изоляции.
  Future<void> setPinExitIp(bool enabled) =>
      _settings.setStrictIsolationSettings(
        _settings.strictIsolationSettings.copyWith(pinExitIp: enabled),
      );

  /// Применяет изменившуюся политику к активному туннелю и failover.
  Future<void> applySettings(StrictIsolationSettings settings) async {
    if (_disposed) return;
    final prev = _lastAppliedSettings;
    final needsTunnelReload = prev == null ||
        prev.enabled != settings.enabled ||
        (settings.enabled && prev.blockLan != settings.blockLan);
    final gen = ++_settingsGeneration;

    if (needsTunnelReload) {
      await _vpnService.applyStrictIsolation(enabled: settings.enabled);
    }
    if (_disposed || gen != _settingsGeneration) return;
    _lastAppliedSettings = settings;
    _failover.setStrictSameExitOnly(isEnabled);

    if (!settings.enabled) {
      _stopRecheckTimer();
      _probeGeneration++;
      // Фоновая проверка IP больше не нужна — гасим и её индикатор.
      _isCheckingExit = false;
      _pinnedExit = null;
      _pinnedNodeId = null;
      _ipMismatch = null;
      _clearHeldSession();
    } else if (!settings.pinExitIp) {
      _pinnedExit = null;
      _ipMismatch = null;
    }

    if (isEnabled && _vpnService.currentState == ConnectionState.connected) {
      _captureActiveSelection();
      _startRecheckTimer();
      // Проверка IP идёт фоном: подтверждение включения не должно её ждать.
      unawaited(verifyExitIp());
    } else {
      _rebuildReadiness();
    }
  }

  /// Обновляет сводку готовности и перепроверяет выход при обновлении подписки.
  void onSubscriptionUpdated() => _refreshAndReverifyIfConnected();

  /// Сообщает, что пользователь сам выбрал другой сервер — сбрасывает старый якорь IP.
  void onUserSelectedNode(String? nodeId) {
    if (nodeId == null) return;
    final switchedNode = nodeId != _pinnedNodeId;
    if (switchedNode) {
      _probeGeneration++;
      _pinnedExit = null;
      _lastExit = null;
      _ipMismatch = null;
      _pinnedNodeId = nodeId;
      _rebuildReadiness();
    }
    if (isEnabled && _vpnService.currentState == ConnectionState.connected) {
      unawaited(verifyExitIp());
    }
  }

  /// Ручная или плановая проверка реального внешнего IP и страны через туннель.
  Future<void> verifyExitIp() async {
    if (_disposed ||
        _connection.isSwitching ||
        _ipMismatch != null ||
        _vpnService.currentState != ConnectionState.connected) {
      return;
    }
    final gen = ++_probeGeneration;
    final startNodeId = _vpnService.currentNode?.id;
    _isCheckingExit = true;
    _safeNotify();

    ExitNetworkIdentity? exit;
    try {
      exit = await _exitProbe.probe();
    } finally {
      if (!_disposed && gen == _probeGeneration) {
        _isCheckingExit = false;
      }
    }
    if (_disposed ||
        gen != _probeGeneration ||
        _connection.isSwitching ||
        _ipMismatch != null ||
        _vpnService.currentNode?.id != startNodeId ||
        _vpnService.currentState != ConnectionState.connected) {
      _safeNotify();
      return;
    }

    if (exit == null) {
      _rebuildReadiness();
      return;
    }

    _lastExit = exit;
    final activeNode = _vpnService.currentNode;
    if (activeNode != null && _pinnedNodeId == null) {
      _pinnedNodeId = activeNode.id;
    }

    if (isEnabled && pinExitIp) {
      final previous = _pinnedExit;
      if (previous == null) {
        _pinnedExit = exit;
        _log('exit_pinned country=${exit.countryCode}');
      } else if (!previous.matches(exit)) {
        await _engageIpMismatchHold(previous: previous, current: exit);
        return;
      }
    }

    _rebuildReadiness();
  }

  /// Подтверждает новый выходной IP/страну и переподключает сохранённый узел.
  Future<void> confirmNewExitAndReconnect() async {
    if (_isHandlingMismatchAction) return;
    final mismatch = _ipMismatch;
    final node = _heldNode ?? _vpnService.currentNode;
    if (mismatch == null || node == null) return;
    _isHandlingMismatchAction = true;

    final candidates =
        _heldCandidates.isNotEmpty ? _heldCandidates : <ServerNode>[node];
    final relays = _heldRelays;
    final isSmart = _heldIsSmart;
    final reason = _heldSmartReason;

    _ipMismatch = null;
    _pinnedExit = null;
    _lastExit = null;
    _pinnedNodeId = node.id;
    _log('exit_confirmed country=${mismatch.current.countryCode}');
    _rebuildReadiness();

    try {
      await _connection.connect(
        node,
        fallbackNodes: candidates,
        relayCandidates: relays,
        isSmart: isSmart,
        smartReason: reason,
      );
    } catch (_) {
      // Переподключение не удалось — обычная ошибка покажется через ConnectionController.
    } finally {
      _isHandlingMismatchAction = false;
    }
  }

  /// Отменяет удержание после смены IP и открывает сеть через disconnect.
  Future<void> dismissMismatchAndDisconnect() async {
    if (_isHandlingMismatchAction) return;
    _isHandlingMismatchAction = true;
    try {
      _ipMismatch = null;
      _pinnedExit = null;
      _pinnedNodeId = null;
      _clearHeldSession();
      _rebuildReadiness();
      await _connection.disconnect();
    } finally {
      _isHandlingMismatchAction = false;
    }
  }

  /// Обновляет готовность и перепроверяет выход при возврате приложения из фона.
  void onAppResumed() => _refreshAndReverifyIfConnected();

  void _refreshAndReverifyIfConnected() {
    if (_disposed) return;
    _rebuildReadiness();
    if (isEnabled &&
        !_connection.isSwitching &&
        _ipMismatch == null &&
        _vpnService.currentState == ConnectionState.connected) {
      unawaited(verifyExitIp());
    }
  }

  void _handleTunnelState(ConnectionState state) {
    if (_disposed) return;
    _settings.refreshCapabilities();
    if (state == ConnectionState.connected) {
      final node = _vpnService.currentNode;
      if (node != null) {
        if (_pinnedNodeId != null && _pinnedNodeId != node.id) {
          _pinnedExit = null;
          _lastExit = null;
        }
        _pinnedNodeId = node.id;
      }
      _ipMismatch = null;
      _captureActiveSelection();
      _rebuildReadiness();
      if (isEnabled) {
        _startRecheckTimer();
        unawaited(verifyExitIp());
      }
      return;
    }

    _stopRecheckTimer();
    _probeGeneration++;
    _isCheckingExit = false;

    if (state == ConnectionState.connecting &&
        _pinnedNodeId != null &&
        _vpnService.currentNode?.id != _pinnedNodeId) {
      _ipMismatch = null;
    }
    if (state == ConnectionState.disconnected) {
      _pinnedExit = null;
      _lastExit = null;
      _pinnedNodeId = null;
      _ipMismatch = null;
      _clearHeldSession();
    }
    _rebuildReadiness();
  }

  void _handleNodeChange(ServerNode node) {
    if (_disposed) return;
    onUserSelectedNode(node.id);
  }

  void _handleFailover(FailoverEvent _) {
    if (_disposed ||
        !isEnabled ||
        _vpnService.currentState != ConnectionState.connected) {
      return;
    }
    final gen = _probeGeneration;
    Future<void>.delayed(StrictIsolationConstants.exitPostSwitchVerifyDelay,
        () {
      if (!_disposed && gen == _probeGeneration) unawaited(verifyExitIp());
    });
  }

  Future<void> _engageIpMismatchHold({
    required ExitNetworkIdentity previous,
    required ExitNetworkIdentity current,
  }) async {
    _stopRecheckTimer();
    _captureActiveSelection();
    _ipMismatch = ExitIpMismatch(
      previous: previous,
      current: current,
      detectedAt: DateTime.now(),
    );
    _log(
      'exit_changed ${previous.countryCode}->${current.countryCode}',
      CoreLogLevel.warn,
    );
    _rebuildReadiness();
    await _failover.stop();
    await _vpnService.engageKillSwitch();
  }

  void _captureActiveSelection() {
    final node = _vpnService.currentNode;
    if (node == null) return;
    _heldNode = node;
    _heldCandidates = List.unmodifiable(_vpnService.protocolCandidates);
    _heldRelays = List.unmodifiable(_vpnService.relayCandidates);
    _heldIsSmart = _vpnService.isSmartSession;
    _heldSmartReason = _vpnService.smartReason;
  }

  void _clearHeldSession() {
    _heldNode = null;
    _heldCandidates = const <ServerNode>[];
    _heldRelays = const <ServerNode>[];
    _heldIsSmart = false;
    _heldSmartReason = null;
  }

  void _startRecheckTimer() {
    _recheckTimer?.cancel();
    _recheckTimer = Timer.periodic(_recheckInterval, (_) {
      if (_disposed ||
          !isEnabled ||
          _vpnService.currentState != ConnectionState.connected ||
          _isCheckingExit) {
        return;
      }
      unawaited(verifyExitIp());
    });
  }

  void _stopRecheckTimer() {
    _recheckTimer?.cancel();
    _recheckTimer = null;
  }

  EnvironmentReadiness _evaluateReadiness() {
    final node = _vpnService.currentNode ?? _heldNode;
    final subNode = _subscriptionNodeResolver?.call(node);
    return EnvironmentReadinessChecker.evaluate(
      settings: _settings.strictIsolationSettings,
      serverCountryCode: node?.countryCode,
      exitIdentity: _lastExit ?? _pinnedExit,
      isPinned: isEnabled && pinExitIp && _pinnedExit != null,
      subscriptionNode: subNode,
      killSwitchSupported: isKillSwitchSupported,
    );
  }

  Future<void> _syncInitialReadiness() async {
    await _vpnService.ensureInitialStateSynced();
    if (_disposed) return;
    _settings.refreshCapabilities();
    _rebuildReadiness();
  }

  void _rebuildReadiness() {
    _readiness = _evaluateReadiness();
    _safeNotify();
  }

  void _log(String message, [CoreLogLevel level = CoreLogLevel.info]) =>
      CoreEventLog.instance.record('strict_isolation', level, message);

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _settings.removeListener(_safeNotify);
    _stopRecheckTimer();
    unawaited(_stateSub?.cancel());
    unawaited(_failoverSub?.cancel());
    unawaited(_nodeSub?.cancel());
    super.dispose();
  }
}
