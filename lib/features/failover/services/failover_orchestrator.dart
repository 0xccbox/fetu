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
part 'failover_orchestrator_refresh.dart';

/// Колбэк переключения входного каскада на резервный (DI из композиционного корня).
typedef RelayBackupSwitchHandler = Future<bool> Function();

/// Колбэк эскалации «все каналы узла мертвы» (DI из композиционного корня).
typedef ChannelsDeadEndHandler = Future<void> Function();

/// Оркестратор автоматического failover между протоколами и каскадами.
class FailoverOrchestrator with ChangeNotifier {
  /// Создаёт оркестратор.
  FailoverOrchestrator({
    ProtocolHealthMonitor? healthMonitor,
    FailoverStrategy? strategy,
    ProtocolSwitchHandler? onSwitchProtocol,
    RelayBackupSwitchHandler? onSwitchBackupRelay,
    @visibleForTesting Duration? deadEndWindow,
  })  : _healthMonitor = healthMonitor ?? ProtocolHealthMonitor(),
        _strategy = strategy ?? FailoverStrategy.defaultStrategy,
        _onSwitchProtocol = onSwitchProtocol,
        _onSwitchBackupRelay = onSwitchBackupRelay,
        _deadEndWindow =
            deadEndWindow ?? FailoverConstants.deadEndConfirmationWindow;

  final ProtocolHealthMonitor _healthMonitor;
  final FailoverStrategy _strategy;
  final Duration _deadEndWindow;
  ProtocolSwitchHandler? _onSwitchProtocol;
  ChannelSwitchHandler? _onSwitchChannel;
  RelayBackupSwitchHandler? _onSwitchBackupRelay;
  ChannelsDeadEndHandler? _onDeadEnd;

  bool get _hasActiveSession =>
      !_disposed && _currentNode != null && _currentProtocol != null;

  /// Эскалация «тихой смерти сервера» (окно подтверждения + канарейка).
  late final FailoverDeadEndWatcher _deadEnd = FailoverDeadEndWatcher(
    window: _deadEndWindow,
    isSessionActive: () => _hasActiveSession,
    isNetworkUnavailable: () => _networkUnavailable,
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

  /// Задаёт обработчик переключения протокола (удобно при отложенной связке в DI).
  void bindSwitchHandler(ProtocolSwitchHandler handler) =>
      _onSwitchProtocol = handler;

  /// Задаёт обработчик переключения точного канала.
  void bindChannelSwitchHandler(ChannelSwitchHandler handler) =>
      _onSwitchChannel = handler;

  /// Задаёт обработчик переключения на резервный каскадный узел.
  void bindRelaySwitchHandler(RelayBackupSwitchHandler handler) =>
      _onSwitchBackupRelay = handler;

  /// Задаёт обработчик эскалации при смерти всех каналов узла.
  void bindDeadEndHandler(ChannelsDeadEndHandler handler) =>
      _onDeadEnd = handler;

  /// Запускает мониторинг и автоматический failover.
  Future<void> start(
    ServerNode initialNode,
    ProtocolType protocol, {
    List<ProtocolType>? availableProtocols,
    List<ServerNode>? availableCandidates,
    int? canaryTcpPort,
    bool startHealthTimer = true,
  }) async {
    if (_disposed) return;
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
    // Канал берём только если стартовый протокол совпадает с узлом: иначе
    // ключ канала относится к другому протоколу и ломает выбор резерва.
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

  /// Включает периодические проверки здоровья, если сессия была поднята без таймера.
  void enablePeriodicMonitoring() {
    if (!_hasActiveSession) return;
    _healthMonitor.activateTimer(_currentNode!);
  }

  /// Выполняет немедленный failover после провала стартового зонда трафика.
  Future<bool> recoverFromTrafficFailure() async => !_hasActiveSession
      ? false
      : _performFailover(
          reason: FailoverReason.timeout,
          health: ProtocolHealth.failed,
        );

  /// Ставит мониторинг на паузу при потере физической сети (лифт, метро, авиарежим),
  /// чтобы фоновые проверки не сожгли все доступные протоколы и каскады.
  void onNetworkLost() {
    _networkUnavailable = true;
    _healthMonitor.pauseMonitoring();
  }

  /// Возвращает мониторинг в строй при появлении физической сети и сбрасывает
  /// накопленный чёрный список отказавших протоколов.
  void onNetworkRestored() {
    if (_disposed) return;
    _networkUnavailable = false;
    _deadEnd.reset();
    if (_currentProtocol == null || _currentNode == null) return;
    _failedProtocols.clear();
    _failedChannelKeys.clear();
    _canWrapAfterRelaySwitch = false;
    _healthMonitor.resumeMonitoring();
    _safeNotify();
  }

  /// Передаёт сообщение об ошибке от ядра VPN для детекции DPI/сбоев.
  void reportCoreError(String message) {
    if (_disposed || _networkUnavailable) return;
    _healthMonitor.reportLogError(message);
  }

  /// Останавливает мониторинг.
  Future<void> stop() async {
    if (_disposed) return;
    _startGeneration++;
    await _stopInternal();
  }

  void _clearSessionState() {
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
        _currentProtocol == null ||
        _currentNode == null) {
      return;
    }
    if (_isFailoverInProgress) return;

    if (kDebugMode) {
      debugPrint('[FailoverOrchestrator] Здоровье протокола: $health');
    }

    if (!health.requiresFailover && !health.requiresTcpFallback) {
      // Канал жив — эскалация «все каналы мертвы» больше не актуальна.
      _deadEnd.cancel();
    }

    if (health.requiresFailover) {
      await _performFailover(
        reason: health == ProtocolHealth.blocked
            ? FailoverReason.blocked
            : FailoverReason.timeout,
        health: health,
      );
    } else if (health.requiresTcpFallback && _currentProtocol!.isUdp) {
      if (_strategy.enableCanaryCheck) {
        final canaryOk = await _healthMonitor.checkCanaryTcp(_currentNode!);
        if (_disposed) return;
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
    _isFailoverInProgress = true;
    _safeNotify();
    try {
      return await action();
    } finally {
      _isFailoverInProgress = false;
      _safeNotify();
    }
  }

  Future<bool> _performFailover({
    required FailoverReason reason,
    required ProtocolHealth health,
    bool forceTcp = false,
  }) =>
      _runFailoverGuard(false, () async {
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
          isAborted: () => !_hasActiveSession,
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
        if (!_hasActiveSession) return false;
        if (switched) return true;
        final relaySwitched =
            await FailoverChannelSelector.trySwitchBackupRelay(
          strictSameExitOnly: _strictSameExitOnly,
          relayHandler: _onSwitchBackupRelay,
          isAborted: () => !_hasActiveSession,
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
        if (kDebugMode) {
          debugPrint(
            '[FailoverOrchestrator] Нет доступных протоколов для failover',
          );
        }
        // «Тихая смерть»: эскалация после окна подтверждения (dead-end).
        if (_onDeadEnd != null) _deadEnd.schedule();
        return false;
      });

  /// Адаптирует протокол при смене сети (например, Wi-Fi -> Cellular, где UDP глушится).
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
      await _switchToProtocolDirectly(
        target.protocol,
        channelKey: target.channelKey,
        reason: FailoverReason.networkChange,
        health: ProtocolHealth.healthy,
      );
    } else if (forceTcp && _strategy.isUdpProtocol(_currentProtocol!)) {
      await _performFailover(
        reason: FailoverReason.networkChange,
        health: ProtocolHealth.degraded,
        forceTcp: true,
      );
    }
  }

  Future<void> _switchToProtocolDirectly(
    ProtocolType target, {
    String? channelKey,
    required FailoverReason reason,
    required ProtocolHealth health,
  }) =>
      _runFailoverGuard<void>(null, () async {
        try {
          final resolvedKey = await FailoverChannelSelector.switchDirectly(
            target: target,
            channelKey: channelKey,
            availableCandidates: _availableCandidates,
            onSwitchProtocol: _onSwitchProtocol,
            onSwitchChannel: _onSwitchChannel,
          );
          if (_disposed || _currentProtocol == null || resolvedKey == null) {
            return;
          }
          _applyChannelSwitch(
            from: _currentProtocol!,
            to: target,
            channelKey: resolvedKey,
            reason: reason,
            health: health,
          );
        } catch (_) {
          // При сбое сохраняем текущий протокол
        }
      });

  /// Принудительный переход на следующий протокол (по запросу пользователя).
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
