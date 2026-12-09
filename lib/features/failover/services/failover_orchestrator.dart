import 'dart:async';

import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/failover/models/failover_event.dart';
import 'package:fetu/features/failover/models/failover_strategy.dart';
import 'package:fetu/features/failover/models/protocol_health.dart';
import 'package:fetu/features/failover/services/failover_dead_end.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:flutter/foundation.dart';

/// Колбэк переключения протокола на активном туннеле (DI из композиционного корня).
typedef ProtocolSwitchHandler = Future<void> Function(ProtocolType target);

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
  RelayBackupSwitchHandler? _onSwitchBackupRelay;
  ChannelsDeadEndHandler? _onDeadEnd;

  /// Эскалация «тихой смерти сервера» (окно подтверждения + канарейка).
  late final FailoverDeadEndWatcher _deadEnd = FailoverDeadEndWatcher(
    window: _deadEndWindow,
    isSessionActive: () =>
        !_disposed && _currentNode != null && _currentProtocol != null,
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
  List<ProtocolType>? _availableProtocols;
  int? _canaryTcpPort;
  final Set<ProtocolType> _failedProtocols = <ProtocolType>{};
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

  /// Стратегия failover.
  FailoverStrategy get strategy => _strategy;

  /// Идёт ли процесс failover.
  bool get isFailoverInProgress => _isFailoverInProgress;

  /// Задаёт обработчик переключения протокола (удобно при отложенной связке в DI).
  void bindSwitchHandler(ProtocolSwitchHandler handler) {
    _onSwitchProtocol = handler;
  }

  /// Задаёт обработчик переключения на резервный каскадный узел.
  void bindRelaySwitchHandler(RelayBackupSwitchHandler handler) {
    _onSwitchBackupRelay = handler;
  }

  /// Задаёт обработчик эскалации при смерти всех каналов узла.
  void bindDeadEndHandler(ChannelsDeadEndHandler handler) {
    _onDeadEnd = handler;
  }

  /// Запускает мониторинг и автоматический failover.
  Future<void> start(
    ServerNode initialNode,
    ProtocolType protocol, {
    List<ProtocolType>? availableProtocols,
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
    _availableProtocols = availableProtocols;
    _canaryTcpPort = canaryTcpPort;
    _failedProtocols.clear();
    _canWrapAfterRelaySwitch = false;
    _networkUnavailable = false;
    _deadEnd.reset();

    _healthSubscription = _healthMonitor.healthStream.listen(_onHealthChanged);
    if (startHealthTimer) {
      _healthMonitor.startMonitoring(
        initialNode,
        canaryTcpPort: canaryTcpPort,
      );
    } else {
      _healthMonitor.reset();
    }
  }

  /// Включает периодические проверки здоровья, если сессия была поднята без таймера.
  void enablePeriodicMonitoring() {
    if (_disposed) return;
    final node = _currentNode;
    if (node == null || _currentProtocol == null) return;
    _healthMonitor.startMonitoring(node, canaryTcpPort: _canaryTcpPort);
  }

  /// Выполняет немедленный failover после провала стартового зонда трафика.
  Future<bool> recoverFromTrafficFailure() async {
    if (_disposed || _currentProtocol == null || _currentNode == null) {
      return false;
    }
    return _performFailover(
      reason: FailoverReason.timeout,
      health: ProtocolHealth.failed,
    );
  }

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

  Future<void> _stopInternal() async {
    if (_currentProtocol != null && kDebugMode) {
      debugPrint('[FailoverOrchestrator] Остановка мониторинга');
    }

    await _healthSubscription?.cancel();
    _healthSubscription = null;
    _healthMonitor.stopMonitoring();

    _currentNode = null;
    _currentProtocol = null;
    _availableProtocols = null;
    _canaryTcpPort = null;
    _failedProtocols.clear();
    _isFailoverInProgress = false;
    _canWrapAfterRelaySwitch = false;
    _networkUnavailable = false;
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

  ProtocolType? _selectNextProtocol(
    ProtocolType fromProtocol, {
    required bool forceTcp,
  }) {
    final available = _availableProtocols;
    if (available != null && available.isEmpty) {
      return null;
    }
    // Порядок сервиса учитывает выбор пользователя и приоритет провайдера
    // (например, [AnyTLS, Hysteria2]), а не только глобальную стратегию.
    final ordered = available ?? _strategy.protocolOrder;

    final startIndex = ordered.indexOf(fromProtocol);
    for (var i = startIndex + 1; i < ordered.length; i++) {
      final candidate = ordered[i];
      if (_failedProtocols.contains(candidate)) continue;
      if (forceTcp && _strategy.isUdpProtocol(candidate)) continue;
      return candidate;
    }
    if (_canWrapAfterRelaySwitch && startIndex > 0) {
      for (var i = 0; i < startIndex; i++) {
        final candidate = ordered[i];
        if (_failedProtocols.contains(candidate)) continue;
        if (forceTcp && _strategy.isUdpProtocol(candidate)) continue;
        return candidate;
      }
    }
    return null;
  }

  Future<bool> _performFailover({
    required FailoverReason reason,
    required ProtocolHealth health,
    bool forceTcp = false,
  }) async {
    if (_disposed || _isFailoverInProgress) return false;
    _isFailoverInProgress = true;
    _safeNotify();

    try {
      final fromProtocol = _currentProtocol!;
      _failedProtocols.add(fromProtocol);
      while (true) {
        final toProtocol =
            _selectNextProtocol(fromProtocol, forceTcp: forceTcp);

        if (toProtocol == null || toProtocol == fromProtocol) {
          final relayHandler = _onSwitchBackupRelay;
          if (!_strictSameExitOnly &&
              relayHandler != null &&
              await relayHandler()) {
            if (_disposed || _currentNode == null || _currentProtocol == null) {
              return false;
            }
            _failedProtocols.clear();
            _canWrapAfterRelaySwitch = true;
            _healthMonitor.reset();
            if (kDebugMode) {
              debugPrint(
                '[FailoverOrchestrator] Выполнен переход на резервный каскад',
              );
            }
            final event = FailoverEvent(
              timestamp: DateTime.now(),
              fromProtocol: fromProtocol,
              toProtocol: _currentProtocol ?? fromProtocol,
              reason: reason,
              health: health,
              serverNodeId: _currentNode?.id,
              errorDetails: 'cascade_relay_failover',
            );
            if (!_failoverEventsController.isClosed) {
              _failoverEventsController.add(event);
            }
            _deadEnd.cancel();
            return true;
          }
          if (kDebugMode) {
            debugPrint(
              '[FailoverOrchestrator] Нет доступных протоколов для failover',
            );
          }
          // «Тихая смерть»: эскалация после окна подтверждения (dead-end).
          if (_onDeadEnd != null) _deadEnd.schedule();
          return false;
        }

        if (kDebugMode) {
          debugPrint(
            '[FailoverOrchestrator] Failover: ${fromProtocol.displayName} → ${toProtocol.displayName}',
          );
        }

        try {
          if (_onSwitchProtocol != null) {
            await _onSwitchProtocol!(toProtocol);
          }
        } catch (e) {
          if (_disposed) return false;
          if (kDebugMode) {
            debugPrint(
              '[FailoverOrchestrator] Ошибка переключения: ${e.runtimeType}',
            );
          }
          _failedProtocols.add(toProtocol);
          continue;
        }
        if (_disposed || _currentNode == null || _currentProtocol == null) {
          return false;
        }

        _currentProtocol = toProtocol;
        _canWrapAfterRelaySwitch = false;
        _healthMonitor.reset();

        final event = FailoverEvent(
          timestamp: DateTime.now(),
          fromProtocol: fromProtocol,
          toProtocol: toProtocol,
          reason: reason,
          health: health,
          serverNodeId: _currentNode?.id,
        );
        if (!_failoverEventsController.isClosed) {
          _failoverEventsController.add(event);
        }
        _deadEnd.cancel();
        return true;
      }
    } finally {
      _isFailoverInProgress = false;
      _safeNotify();
    }
  }

  /// Адаптирует протокол при смене сети (например, Wi-Fi -> Cellular, где UDP глушится).
  Future<void> handleNetworkChange({
    ProtocolType? preferredProtocol,
    bool forceTcp = false,
  }) async {
    if (_disposed || _currentProtocol == null || _currentNode == null) return;
    if (_isFailoverInProgress) return;

    if (preferredProtocol != null &&
        preferredProtocol != _currentProtocol &&
        (_availableProtocols?.contains(preferredProtocol) ?? true)) {
      await _switchToProtocolDirectly(
        preferredProtocol,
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
    required FailoverReason reason,
    required ProtocolHealth health,
  }) async {
    if (_disposed || _isFailoverInProgress) return;
    _isFailoverInProgress = true;
    _safeNotify();
    try {
      if (_onSwitchProtocol != null) {
        await _onSwitchProtocol!(target);
      }
      if (_disposed || _currentProtocol == null) return;
      final from = _currentProtocol!;
      _currentProtocol = target;
      _healthMonitor.reset();
      final event = FailoverEvent(
        timestamp: DateTime.now(),
        fromProtocol: from,
        toProtocol: target,
        reason: reason,
        health: health,
        serverNodeId: _currentNode?.id,
      );
      if (!_failoverEventsController.isClosed) {
        _failoverEventsController.add(event);
      }
      _deadEnd.cancel();
    } catch (_) {
      // При сбое сохраняем текущий протокол
    } finally {
      _isFailoverInProgress = false;
      _safeNotify();
    }
  }

  /// Принудительный переход на следующий протокол (по запросу пользователя).
  Future<void> forceFailover() async {
    if (_disposed || _currentProtocol == null || _currentNode == null) return;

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
    _currentNode = null;
    _currentProtocol = null;
    _availableProtocols = null;
    _healthSubscription?.cancel();
    _healthSubscription = null;
    _healthMonitor.dispose();
    _failoverEventsController.close();
    super.dispose();
  }
}
