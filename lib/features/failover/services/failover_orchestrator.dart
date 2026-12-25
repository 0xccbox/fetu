import 'dart:async';
import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/failover/models/failover_event.dart';
import 'package:fetu/features/failover/models/failover_strategy.dart';
import 'package:fetu/features/failover/models/protocol_health.dart';
import 'package:fetu/features/failover/services/failover_channel_selector.dart';
import 'package:fetu/features/failover/services/failover_dead_end.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:flutter/foundation.dart';
export 'package:fetu/features/failover/services/failover_channel_selector.dart'
    show ChannelSwitchHandler, ProtocolSwitchHandler;
part 'failover_orchestrator_force.dart';
part 'failover_orchestrator_network_stability.dart';
part 'failover_orchestrator_refresh.dart';

/// Колбэк переключения входного каскада на резервный (DI из композиционного корня).
typedef RelayBackupSwitchHandler = Future<bool> Function();

/// Колбэк эскалации «все каналы узла мертвы» (DI из композиционного корня).
typedef ChannelsDeadEndHandler = Future<void> Function();

/// Колбэк усиления стелса текущего TLS-канала перед сменой протокола.
typedef StealthEscalationHandler = Future<bool> Function();

/// Оркестратор автоматического failover между протоколами и каскадами.
class FailoverOrchestrator with ChangeNotifier {
  /// Создаёт оркестратор.
  FailoverOrchestrator({
    ProtocolHealthMonitor? healthMonitor,
    FailoverStrategy? strategy,
    ProtocolSwitchHandler? onSwitchProtocol,
    RelayBackupSwitchHandler? onSwitchBackupRelay,
    @visibleForTesting Duration? deadEndWindow,
    @visibleForTesting Duration? networkHandoverGrace,
  })  : _healthMonitor = healthMonitor ?? ProtocolHealthMonitor(),
        _strategy = strategy ?? FailoverStrategy.defaultStrategy,
        _onSwitchProtocol = onSwitchProtocol,
        _onSwitchBackupRelay = onSwitchBackupRelay,
        _deadEndWindow =
            deadEndWindow ?? FailoverConstants.deadEndConfirmationWindow,
        _networkHandoverGrace = networkHandoverGrace ??
            FailoverConstants.networkHandoverGracePeriod;
  final ProtocolHealthMonitor _healthMonitor;
  final FailoverStrategy _strategy;
  final Duration _deadEndWindow;
  final Duration _networkHandoverGrace;
  ProtocolSwitchHandler? _onSwitchProtocol;
  ChannelSwitchHandler? _onSwitchChannel;
  RelayBackupSwitchHandler? _onSwitchBackupRelay;
  ChannelsDeadEndHandler? _onDeadEnd;
  StealthEscalationHandler? _onEscalateStealth;
  Future<bool> Function(Future<bool> Function())? _batchRunner;
  bool get _hasActiveSession =>
      !_disposed && _currentNode != null && _currentProtocol != null;

  /// Эскалация «тихой смерти сервера» (окно подтверждения + канарейка).
  late final FailoverDeadEndWatcher _deadEnd = FailoverDeadEndWatcher(
    window: _deadEndWindow,
    isSessionActive: () => _hasActiveSession,
    isNetworkUnavailable: () => _networkUnavailable || _isNetworkStabilizing,
    healthStillFailed: () => _healthMonitor.currentHealth.requiresFailover,
    probeNodeBypass: () => _healthMonitor.checkNodeBypassTcp(_currentNode!),
    probeReferenceConnectivity: _healthMonitor.probeReferenceConnectivity,
    onEscalate: () async {
      CoreEventLog.instance.record(
        'failover',
        CoreLogLevel.error,
        'channels_exhausted node=${_currentNode?.id}',
      );
      await _onDeadEnd?.call();
    },
  );
  StreamSubscription<ProtocolHealth>? _healthSubscription;
  ServerNode? _currentNode;
  ProtocolType? _currentProtocol;
  String? _currentChannelKey;
  List<ProtocolType>? _availableProtocols;
  List<ServerNode>? _availableCandidates;
  final Set<ProtocolType> _failedProtocols = <ProtocolType>{};
  final Set<String> _failedChannelKeys = <String>{};
  bool _isFailoverInProgress = false;
  bool _canWrapAfterRelaySwitch = false;
  bool _networkUnavailable = false;
  bool _strictSameExitOnly = false;
  bool _disposed = false;
  int _startGeneration = 0;
  Timer? _graceTimer;
  DateTime? _handoverGraceUntil;

  /// Идёт ли сейчас окно устаканивания сети после перехода/восстановления пути.
  bool get isNetworkStabilizing => _isNetworkStabilizing;
  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }

  final _failoverEventsController = StreamController<FailoverEvent>.broadcast();

  /// Stream событий failover (для UI-уведомлений).
  Stream<FailoverEvent> get failoverEvents => _failoverEventsController.stream;

  /// Текущий узел подключения.
  ServerNode? get currentNode => _currentNode;

  /// Ограничен ли failover только текущим выходным узлом (строгая изоляция).
  bool get strictSameExitOnly => _strictSameExitOnly;

  /// Включает или выключает ограничение failover одним выходным узлом.
  void setStrictSameExitOnly(bool enabled) {
    _strictSameExitOnly = enabled;
  }

  /// Текущий протокол.
  ProtocolType? get currentProtocol => _currentProtocol;

  /// Текущий канал (протокол + транспорт).
  String? get currentChannelKey => _currentChannelKey;

  /// Стратегия failover.
  FailoverStrategy get strategy => _strategy;

  /// Идёт ли процесс failover.
  bool get isFailoverInProgress => _isFailoverInProgress;

  /// Привязывает обёртку статуса для цикла перебора (DI композиционного корня).
  void bindBatchRunner(Future<bool> Function(Future<bool> Function()) runner) =>
      _batchRunner = runner;

  Future<void> start(
    ServerNode initialNode,
    ProtocolType protocol, {
    List<ProtocolType>? availableProtocols,
    List<ServerNode>? availableCandidates,
    int? canaryTcpPort,
    bool startHealthTimer = true,
  }) async {
    if (_disposed) return;
    // «connected» приходит и после живого reloadConfig. Если сессия уже активна
    // на том же узле — не пересоздаём монитор здоровья и не обнуляем пробник.
    if (startHealthTimer &&
        _hasActiveSession &&
        !_networkUnavailable &&
        _currentNode?.id == initialNode.id &&
        _currentProtocol == protocol &&
        !_isFailoverInProgress) {
      _availableProtocols = availableProtocols;
      _availableCandidates = availableCandidates;
      _healthMonitor.updateMonitoredNode(initialNode);
      return;
    }
    final gen = ++_startGeneration;
    await _stopInternal();
    if (_disposed || gen != _startGeneration) return;
    if (kDebugMode) {
      debugPrint(
        '[FailoverOrchestrator] Запуск мониторинга для ${protocol.displayName}',
      );
    }

    _currentNode = initialNode;
    _currentProtocol = protocol;
    _currentChannelKey =
        initialNode.protocol == protocol ? initialNode.candidateKey : null;
    _availableProtocols = availableProtocols;
    _availableCandidates = availableCandidates;
    _deadEnd.reset();

    _healthSubscription = _healthMonitor.healthStream.listen(_onHealthChanged);
    _prepareInitialHealthSession(
      monitor: _healthMonitor,
      initialNode: initialNode,
      availableCandidates: availableCandidates,
      canaryTcpPort: canaryTcpPort,
      startTimer: startHealthTimer,
    );
  }

  void enablePeriodicMonitoring() {
    if (!_hasActiveSession) return;
    _healthMonitor.activateTimer(_currentNode!);
  }

  Future<bool> recoverFromTrafficFailure() async {
    if (!_hasActiveSession || _isNetworkStabilizing) return false;
    return _performFailover(
      reason: FailoverReason.timeout,
      health: ProtocolHealth.failed,
    );
  }

  void onNetworkLost() {
    _networkUnavailable = true;
    _healthMonitor.pauseMonitoring();
  }

  Future<void> stop() async {
    if (_disposed) return;
    _startGeneration++;
    await _stopInternal();
  }

  void _clearSessionState() {
    _endNetworkGracePeriod();
    _currentNode = null;
    _currentProtocol = null;
    _currentChannelKey = null;
    _availableProtocols = null;
    _availableCandidates = null;
    _isFailoverInProgress = false;
    _failedProtocols.clear();
    _failedChannelKeys.clear();
    _canWrapAfterRelaySwitch = false;
    _networkUnavailable = false;
  }

  Future<void> _stopInternal() async {
    if (_currentProtocol != null && kDebugMode) {
      debugPrint('[FailoverOrchestrator] Остановка мониторинга');
    }

    await _healthSubscription?.cancel();
    _healthSubscription = null;
    _healthMonitor.stopMonitoring();
    _clearSessionState();
    _deadEnd.cancel();
    _safeNotify();
  }

  Future<void> _onHealthChanged(ProtocolHealth health) async {
    if (_disposed ||
        _networkUnavailable ||
        _isNetworkStabilizing ||
        _currentProtocol == null ||
        _currentNode == null) {
      return;
    }
    if (_isFailoverInProgress) return;
    final gen = _startGeneration;

    if (kDebugMode) {
      debugPrint('[FailoverOrchestrator] Здоровье протокола: $health');
    }

    if (!health.requiresFailover && !health.requiresTcpFallback) {
      _deadEnd.cancel();
    }

    if (health.requiresFailover) {
      if (health == ProtocolHealth.blocked && _onEscalateStealth != null) {
        final escalated = await _runFailoverGuard<bool>(
          false,
          () => _onEscalateStealth!(),
        );
        if (!_isSessionCurrent(gen)) return;
        if (escalated) {
          _healthMonitor.reset();
          return;
        }
      }
      await _performFailover(
        reason: health == ProtocolHealth.blocked
            ? FailoverReason.blocked
            : FailoverReason.timeout,
        health: health,
      );
    } else if (health.requiresTcpFallback && _currentProtocol!.isUdp) {
      if (_strategy.enableCanaryCheck) {
        final canaryOk = await _healthMonitor.checkCanaryTcp(_currentNode!);
        if (!_isSessionCurrent(gen)) return;
        if (canaryOk) {
          await _performFailover(
            reason: FailoverReason.packetLoss,
            health: health,
            forceTcp: true,
          );
        }
      }
    }
  }

  void _emitFailoverEvent({
    required ProtocolType from,
    required ProtocolType to,
    required FailoverReason reason,
    required ProtocolHealth health,
    String? errorDetails,
  }) =>
      FailoverChannelSelector.emitEvent(
        _failoverEventsController,
        from: from,
        to: to,
        reason: reason,
        health: health,
        serverNodeId: _currentNode?.id,
        errorDetails: errorDetails,
      );

  void _applyChannelSwitch({
    required ProtocolType from,
    required ProtocolType to,
    required String channelKey,
    required FailoverReason reason,
    required ProtocolHealth health,
    bool resetWrap = false,
  }) {
    _currentProtocol = to;
    _currentChannelKey = channelKey;
    final next = FailoverChannelSelector.findCandidate(
      _availableCandidates,
      channelKey,
      fallbackProtocol: to,
    );
    if (next != null) {
      final doorChanged =
          next.entryId != null && next.entryId != _currentNode?.entryId;
      _currentNode = next;
      _healthMonitor.updateMonitoredNode(next);
      if (doorChanged) {
        _healthMonitor.updateCanaryTarget(
          FailoverChannelSelector.resolveCanaryTarget(
            _availableCandidates,
            entryId: next.entryId,
          ),
        );
      }
    }
    if (resetWrap) _canWrapAfterRelaySwitch = false;
    _healthMonitor.reset();
    _emitFailoverEvent(from: from, to: to, reason: reason, health: health);
    _deadEnd.cancel();
  }

  Future<T> _runFailoverGuard<T>(
    T fallback,
    Future<T> Function() action,
  ) async {
    if (_disposed || _isFailoverInProgress) return fallback;
    final gen = _startGeneration;
    _isFailoverInProgress = true;
    _safeNotify();
    try {
      return await action();
    } finally {
      if (gen == _startGeneration) {
        _isFailoverInProgress = false;
        _safeNotify();
      }
    }
  }

  Future<bool> _performFailover({
    required FailoverReason reason,
    required ProtocolHealth health,
    bool forceTcp = false,
  }) {
    Future<bool> body() async {
      if (!_hasActiveSession || _networkUnavailable) return false;
      if (_isNetworkStabilizing) return false;
      final gen = _startGeneration;
      final fromProtocol = _currentProtocol!;
      final switched = await FailoverChannelSelector.switchFirstAlive(
        fromProtocol: fromProtocol,
        currentChannelKey: _currentChannelKey,
        availableCandidates: _availableCandidates,
        availableProtocols: _availableProtocols,
        failedChannelKeys: _failedChannelKeys,
        failedProtocols: _failedProtocols,
        strategy: _strategy,
        canWrapAfterRelaySwitch: _canWrapAfterRelaySwitch,
        forceTcp: forceTcp,
        isAborted: () => !_isSessionCurrent(gen) || _networkUnavailable,
        onSwitchProtocol: _onSwitchProtocol,
        onSwitchChannel: _onSwitchChannel,
        onApplied: (toProtocol, toChannelKey) => _applyChannelSwitch(
          from: fromProtocol,
          to: toProtocol,
          channelKey: toChannelKey,
          reason: reason,
          health: health,
          resetWrap: true,
        ),
      );
      if (!_isSessionCurrent(gen) || _networkUnavailable) return false;
      if (switched) return true;
      final relaySwitched = await FailoverChannelSelector.trySwitchBackupRelay(
        strictSameExitOnly: _strictSameExitOnly,
        relayHandler: _onSwitchBackupRelay,
        isAborted: () => !_isSessionCurrent(gen) || _networkUnavailable,
        onSuccess: () {
          _failedProtocols.clear();
          _failedChannelKeys.clear();
          _canWrapAfterRelaySwitch = true;
          _healthMonitor.reset();
          _emitFailoverEvent(
            from: fromProtocol,
            to: _currentProtocol ?? fromProtocol,
            reason: reason,
            health: health,
            errorDetails: 'cascade_relay_failover',
          );
          _deadEnd.cancel();
        },
      );
      if (relaySwitched) return true;
      if (!_isSessionCurrent(gen) || _networkUnavailable) return false;
      if (kDebugMode) {
        debugPrint(
          '[FailoverOrchestrator] Нет доступных протоколов для failover',
        );
      }
      if (_onDeadEnd != null) _deadEnd.schedule();
      return false;
    }

    final runner = _batchRunner;
    return _runFailoverGuard(false, () => runner?.call(body) ?? body());
  }

  Future<void> handleNetworkChange({
    ProtocolType? preferredProtocol,
    String? preferredChannelKey,
    bool forceTcp = false,
  }) async {
    if (!_hasActiveSession || _isFailoverInProgress) return;
    final target = FailoverChannelSelector.resolveNetworkTarget(
      currentProtocol: _currentProtocol!,
      currentChannelKey: _currentChannelKey,
      availableCandidates: _availableCandidates,
      availableProtocols: _availableProtocols,
      preferredProtocol: preferredProtocol,
      preferredChannelKey: preferredChannelKey,
      currentEntryId: _currentNode?.entryId,
    );
    if (target != null) {
      final gen = _startGeneration;
      Future<bool> action() async {
        try {
          final key = await FailoverChannelSelector.switchDirectly(
            target: target.protocol,
            channelKey: target.channelKey,
            availableCandidates: _availableCandidates,
            onSwitchProtocol: _onSwitchProtocol,
            onSwitchChannel: _onSwitchChannel,
          );
          if (!_isSessionCurrent(gen) || key == null || _networkUnavailable) {
            return false;
          }
          _applyChannelSwitch(
            from: _currentProtocol!,
            to: target.protocol,
            channelKey: key,
            reason: FailoverReason.networkChange,
            health: ProtocolHealth.healthy,
          );
          return true;
        } catch (_) {
          return false;
        }
      }

      final switcher = _batchRunner;
      if (switcher != null) {
        await switcher(action);
      } else {
        await _runFailoverGuard<bool>(false, action);
      }
    } else if (forceTcp && _strategy.isUdpProtocol(_currentProtocol!)) {
      await _performFailover(
        reason: FailoverReason.networkChange,
        health: ProtocolHealth.degraded,
        forceTcp: true,
      );
    }
  }

  Future<void> forceFailover() async {
    if (!_hasActiveSession) return;
    await _performFailover(
      reason: FailoverReason.manual,
      health: ProtocolHealth.healthy,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _graceTimer?.cancel();
    _graceTimer = null;
    _startGeneration++;
    _deadEnd.dispose();
    _clearSessionState();
    _healthSubscription?.cancel();
    _healthSubscription = null;
    _healthMonitor.dispose();
    _failoverEventsController.close();
    super.dispose();
  }
}
