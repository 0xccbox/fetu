import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/constants/protocol_constants.dart';
import '../../../core/platform/vpn_channel_factory.dart';
import '../../../core/platform/vpn_method_channel.dart';
import '../../../core/transports/transport_module_controller.dart';
import '../../../core/transports/transport_module_runtime.dart';
import '../../subscription/models/subscription_network_hints.dart';
import '../models/connection_metrics.dart';
import '../models/connection_state.dart';
import '../models/server_node.dart';
import '../models/stealth_profile.dart';
import 'cascade_relay_resolver.dart';
import 'connection_native_events.dart';
import 'latency_sampler.dart';
import 'mock_tunnel_session.dart';
import 'tunnel_channel_info.dart';
import 'tunnel_config_composer.dart';
import 'tunnel_connectivity_verifier.dart';
import 'tunnel_live_switcher.dart';
import 'tunnel_module_coordinator.dart';
import 'tunnel_notification_bridge.dart';
import 'tunnel_operation_queue.dart';
import 'tunnel_platform_bridge.dart';
import 'tunnel_probe_switch_runner.dart';
import 'tunnel_rules_sync.dart';
import 'tunnel_session_memory.dart';
import 'tunnel_status_coordinator.dart';
import 'tunnel_switch_coordinator.dart';

part 'vpn_connection_service_guard.dart';
part 'vpn_connection_service_ops.dart';

/// Режим работы VPN-сервиса (`real` — Platform Channel и ядро туннеля, `mock` — UI-мок).
enum VpnServiceMode { real, mock }

/// Сервис VPN: очередь операций (AGENTS.md, #8), узлы и состояние туннеля.
class VpnConnectionService {
  final VpnServiceMode mode;
  final VpnMethodChannel? _channel;
  final TunnelConfigComposer _config;
  final TunnelOperationQueue _operations = TunnelOperationQueue();
  late final TunnelNotificationBridge _notification;
  late final TunnelStatusCoordinator _status;
  ServerNode? _currentNode;
  List<ServerNode> _protocolCandidates = const <ServerNode>[];
  final CascadeRelayResolver _relayResolver = CascadeRelayResolver();
  static const TunnelLiveSwitcher _liveSwitcher = TunnelLiveSwitcher();
  late final TunnelRulesSync _rulesSync;
  late final TunnelSwitchCoordinator _switchCoordinator;
  late final TunnelProbeSwitchRunner _probeSwitchRunner;
  final bool Function() _killSwitchEnabled;
  final Duration _connectPreflightTimeout;
  int _connectGeneration = 0;
  int _activeConnectAttemptId = 0;
  Completer<void>? _activeConnectAbort;
  Future<void>? _pendingAbortDisconnect;
  bool _killSwitchHoldPending = false;
  bool _disposed = false;
  int? _currentTunMtu;
  Future<void> _initialSyncFuture = Future<void>.value();
  ConnectionNativeEvents? _nativeEvents;
  late final TunnelPlatformBridge _platformBridge;
  final MockTunnelSession _mock = MockTunnelSession();
  final Future<NetworkHintRule?> Function()? _networkHintResolver;
  StreamSubscription<TransportModuleStatus>? _moduleStatusSub;

  VpnConnectionService({
    Future<NetworkHintRule?> Function()? networkHintResolver,
    this.mode = VpnServiceMode.real,
    SplitRulesProvider? splitRulesProvider,
    RuleSetsProvider? ruleSetsProvider,
    RoutingSnapshotProvider? routingSnapshotProvider,
    NotificationSessionProvider? notificationSession,
    @visibleForTesting VpnMethodChannel? channel,
    @visibleForTesting LatencyProbe? latencyProbe,
    @visibleForTesting Duration? latencyFirstDelay,
    @visibleForTesting Duration? latencyInterval,
    TunnelConnectivityVerifier? connectivityVerifier,
    TunnelSessionMemory? sessionMemory,
    bool Function()? killSwitchEnabled,
    Duration connectPreflightTimeout =
        ProtocolConstants.connectPreflightTimeout,
    Duration connectWatchdogTimeout = ProtocolConstants.connectWatchdogTimeout,
    TransportModuleController? moduleController,
  })  : _channel = channel ??
            (mode == VpnServiceMode.real ? defaultVpnChannel() : null),
        _killSwitchEnabled = killSwitchEnabled ?? (() => false),
        _connectPreflightTimeout = connectPreflightTimeout,
        _networkHintResolver = networkHintResolver,
        _config = TunnelConfigComposer(
          splitRulesProvider: splitRulesProvider,
          ruleSetsProvider: ruleSetsProvider,
          routingSnapshotProvider: routingSnapshotProvider,
          moduleCoordinator: moduleController == null
              ? null
              : TunnelModuleCoordinator(controller: moduleController),
        ) {
    _notification = TunnelNotificationBridge(
      channel: _channel,
      provider: notificationSession,
    );
    _status = TunnelStatusCoordinator(
      connectivityVerifier: connectivityVerifier,
      sessionMemory: sessionMemory,
      latencyProbe: latencyProbe,
      latencyFirstDelay: latencyFirstDelay,
      latencyInterval: latencyInterval,
      snapshotProvider: _sessionSnapshot,
      sessionRestorer: _adoptRestoredSession,
      onRulesFlush: applySplitRules,
      onConnectTimeout: _handleConnectWatchdogTimeout,
      connectWatchdogTimeout: connectWatchdogTimeout,
    );
    _platformBridge = TunnelPlatformBridge(
      channel: _channel,
      isMock: mode == VpnServiceMode.mock,
      status: _status,
      resetAppliedConfig: _config.resetApplied,
      clearMetricsAndRelays: () {
        _status.resetMetrics();
        _relayResolver.clear();
      },
      resetTunnelState: _resetTunnelState,
    );
    _rulesSync = TunnelRulesSync(
      liveSwitcher: _liveSwitcher,
      config: _config,
      status: _status,
      notification: _notification,
      relayResolver: _relayResolver,
      channel: _channel,
      isMock: mode == VpnServiceMode.mock,
      currentNode: () => _currentNode,
      tunMtu: () => _currentTunMtu,
      adoptNode: _adoptNodeAndCandidates,
      setNativeKillSwitch: _platformBridge.setKillSwitchEnabled,
    );
    _switchCoordinator = TunnelSwitchCoordinator(
      liveSwitcher: _liveSwitcher,
      config: _config,
      status: _status,
      notification: _notification,
      relayResolver: _relayResolver,
      channel: _channel,
      isMock: mode == VpnServiceMode.mock,
      currentNode: () => _currentNode,
      protocolCandidates: () => _protocolCandidates,
      tunMtu: () => _currentTunMtu,
      killSwitchEnabled: _killSwitchEnabled,
      engageKillSwitch: _platformBridge.engageKillSwitch,
      updateSelection: _adoptNodeAndCandidates,
    );
    _probeSwitchRunner = TunnelProbeSwitchRunner(
      config: _config,
      status: _status,
      notification: _notification,
      relayResolver: _relayResolver,
      channel: _channel,
      isMock: mode == VpnServiceMode.mock,
      currentNode: () => _currentNode,
      currentRelay: () => _relayResolver.currentRelayNode,
      candidates: () => _protocolCandidates,
      tunMtu: () => _currentTunMtu,
      killSwitchEnabled: _killSwitchEnabled,
      updateSelection: _adoptNodeAndCandidates,
      enqueue: _operations.run,
    );
    _nativeEvents = _platformBridge.attachNativeEvents(
      onInitialSync: (run) => _initialSyncFuture = run(),
    );
    _notification.watchTrafficVerification(_status.stateStream);
    final moduleCoordinator = _config.moduleCoordinator;
    if (moduleCoordinator != null) {
      _moduleStatusSub = moduleCoordinator.controller.statuses.listen(
        _handleModuleStatus,
      );
    }
  }

  /// Гарантирует завершение первичной синхронизации с нативным/системным ядром.
  Future<void> ensureInitialStateSynced() => _initialSyncFuture;

  /// Работает ли сервис напрямую с локальным процессом `sing-box` на Windows.
  bool get usesStandaloneCore => _platformBridge.usesStandaloneCore;

  /// Есть ли активная или переходная сессия (включая живой локальный процесс).
  bool get hasActiveSession =>
      _status.current != ConnectionState.disconnected ||
      _operations.isBusy ||
      _platformBridge.hasLiveNativeProcess;

  /// Поток изменений состояния подключения.
  Stream<ConnectionState> get stateStream => _status.stateStream;

  /// Поток ошибок ядра (для детекции DPI/сбоев в failover).
  Stream<String> get coreErrorStream => _status.coreErrorStream;
  ConnectionState get currentState => _status.current;

  /// Активна ли сейчас блокировка Kill Switch на состоянии `error`.
  bool get isKillSwitchActive => _status.isKillSwitchHold;
  bool get isKillSwitchSupported => _platformBridge.isKillSwitchSupported;

  /// Детальная доступность Kill Switch (отличает отсутствие службы от сбоя связи).
  KillSwitchAvailability get killSwitchAvailability =>
      _platformBridge.killSwitchAvailability;

  ConnectionMetrics get currentMetrics => _status.currentMetrics;

  ServerNode? get currentNode => _currentNode;

  ServerNode? get routingNode => _config.syncTarget ?? _currentNode;

  ServerNode? get currentRelayNode => _relayResolver.currentRelayNode;

  List<ServerNode> get protocolCandidates => _protocolCandidates;

  List<ServerNode> get relayCandidates => _relayResolver.relayCandidates;

  List<ProtocolType> get availableProtocols =>
      TunnelChannelInfo.available(_protocolCandidates);

  List<ServerNode> get availableChannels =>
      TunnelChannelInfo.availableCandidates(_decoratedCandidates);

  int? get canaryTcpPort =>
      TunnelChannelInfo.canaryTcpPort(_decoratedCandidates);

  List<ServerNode> get _decoratedCandidates =>
      [for (final node in _protocolCandidates) _config.decorateNode(node)];

  int? get currentTunMtu => _currentTunMtu;

  void setTunMtu(int? mtu) => _currentTunMtu = mtu;

  bool setNetworkHint(NetworkHintRule? hint) {
    final previous = _config.networkHint;
    if (previous == hint) return false;
    _config.networkHint = hint;
    _config.stealthLevel = 0;
    return true;
  }

  Future<void> _refreshNetworkHint() => refreshNetworkHintBounded();

  Future<bool> escalateStealth() => _operations.run(() async {
        final current = _currentNode;
        if (current == null ||
            !StealthProfile.supports(current.protocol) ||
            _config.stealthLevel >= StealthProfile.maxLevel) {
          return false;
        }
        _config.stealthLevel++;
        try {
          final reloaded = await _rulesSync.escalateStealth();
          if (!reloaded) _config.stealthLevel--;
          return reloaded;
        } catch (_) {
          _config.stealthLevel--;
          return false;
        }
      });

  bool get isSmartSession => _status.isSmartSession;

  String? get smartReason => _status.smartReason;

  Future<bool> syncWithNativeState() =>
      _channel == null || mode == VpnServiceMode.mock || _operations.isBusy
          ? Future<bool>.value(false)
          : _operations.run(() => _status.syncWithNativeState(_channel));

  TunnelSessionRecord? _sessionSnapshot() => TunnelSessionRecord.capture(
        node: _currentNode,
        candidates: _protocolCandidates,
        relay: _relayResolver.currentRelayNode,
        relayCandidates: _relayResolver.relayCandidates,
        isSmart: _status.isSmartSession,
        smartReason: _status.smartReason,
        connectedAt: _status.connectionStart,
      );

  void refreshNotification() {
    if (_status.current.isActive) unawaited(_notification.push(_currentNode));
  }

  void _adoptRestoredSession(TunnelSessionRecord record) {
    _currentNode = record.node;
    _protocolCandidates = List.unmodifiable(record.candidates);
    _relayResolver.reset(record.relayCandidates);
    _relayResolver.setCurrent(record.relay);
  }

  Future<void> connect(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) {
    // Штамп снимается при вызове, до очереди: отмена или сторож увеличивают
    // поколение, и попытка, ждавшая очереди, уже не стартует.
    final requested = _connectGeneration;
    return _operations.run(() async {
      if (requested != _connectGeneration || _disposed) return;
      final pendingDisconnect = _pendingAbortDisconnect;
      if (pendingDisconnect != null) {
        await pendingDisconnect;
        if (requested != _connectGeneration || _disposed) return;
      }
      if (_status.current.isTransitioning || _status.current.isActive) {
        throw StateError('Подключение уже активно или в процессе');
      }
      _status.resetStartForNewConnection();
      _currentNode = node;
      await _refreshNetworkHint();
      if (requested != _connectGeneration) return;
      _config.stealthLevel = 0;
      _protocolCandidates = fallbackNodes.isNotEmpty
          ? List.unmodifiable(fallbackNodes)
          : <ServerNode>[node];
      _relayResolver.reset(relayCandidates);
      _currentNode = node;
      _status.setSmartSession(isSmart: isSmart, reason: smartReason);
      _config.sync();
      final moduleBudget = _config.maxModuleStartupBudget([
        ..._protocolCandidates,
        ...relayCandidates,
      ]);
      _status.setConnectWatchdogTimeout(
        moduleBudget == null
            ? null
            : ProtocolConstants.connectWatchdogTimeout + moduleBudget,
      );
      _status.set(ConnectionState.connecting);
      _status.resetMetrics();
      unawaited(_notification.push(node));
      if (mode == VpnServiceMode.mock) {
        await _mock.connect((m) {
          if (_status.current == ConnectionState.connected) {
            _status.setMetrics(m);
          }
        });
        if (requested != _connectGeneration) {
          await _mock.disconnect();
          return;
        }
        _status.completeMockConnected();
      } else {
        await _connectReal(node, requested);
      }
    });
  }

  Future<void> disconnect() => _operations.run(() async {
        if (_status.current == ConnectionState.disconnected) return;
        _status.set(ConnectionState.disconnecting);
        _config.resetApplied();
        if (mode == VpnServiceMode.mock) {
          await _mock.disconnect();
          _completeDisconnect();
          await _config.stopAllModules();
        } else {
          try {
            await _channel!.disconnect();
            _completeDisconnect();
            await _config.stopAllModules();
          } on VpnChannelException catch (e) {
            if (e.code == 'NOT_CONNECTED') {
              _completeDisconnect();
              await _config.stopAllModules();
              return;
            }
            _status.set(ConnectionState.error);
            await _config.stopAllModules();
            rethrow;
          } catch (e) {
            _status.set(ConnectionState.error);
            await _config.stopAllModules();
            rethrow;
          }
        }
      });

  Future<bool> switchToBackupRelay() =>
      _operations.run(_switchCoordinator.switchToBackupRelay);

  Future<void> switchProtocol(
    ProtocolType? protocol, {
    String? channelKey,
    List<ServerNode>? candidates,
  }) =>
      _operations.run(
        () => _switchCoordinator.switchProtocol(
          protocol,
          channelKey: channelKey,
          candidates: candidates,
        ),
      );

  Future<void> switchChannel(String channelKey) =>
      _operations.run(() => _switchCoordinator.switchChannel(channelKey));

  Future<void> switchForFailover(
    ProtocolType? protocol, [
    String? channelKey,
  ]) =>
      _probeSwitchRunner.runQueued(protocol, channelKey);

  /// Прогоняет один цикл перебора failover под статусным «конвертом» верификации.
  Future<bool> runFailoverBatch(Future<bool> Function() body) =>
      _probeSwitchRunner.runBatchQueued(body);

  void clearError() {
    if (_status.current != ConnectionState.error || _status.isKillSwitchHold) {
      return;
    }
    _resetTunnelState();
    _status.set(ConnectionState.disconnected);
  }

  void updateLatencyInterval(Duration interval) =>
      _status.updateLatencyInterval(interval);

  Future<void> syncSubscriptionUpdate({
    ServerNode? updatedNode,
    List<ServerNode> updatedCandidates = const <ServerNode>[],
    List<ServerNode> updatedRelays = const <ServerNode>[],
  }) =>
      _operations.run(
        () => _rulesSync.syncSubscription(
          updatedNode: updatedNode,
          updatedCandidates: updatedCandidates,
          updatedRelays: updatedRelays,
          killSwitchEnabled: _killSwitchEnabled(),
        ),
      );

  Future<void> notifySystemSuspend() => _platformBridge.notifySystemSuspend();

  Future<void> notifySystemResume() => _platformBridge.notifySystemResume();

  Future<bool?> probeTcpBypass({
    required String host,
    required int port,
    int timeoutMs = 2000,
  }) =>
      _platformBridge.probeTcpBypass(
        host: host,
        port: port,
        timeoutMs: timeoutMs,
      );

  Future<void> switchNode(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) =>
      _operations.run(() async {
        await _refreshNetworkHint();
        return _switchCoordinator.switchNode(
          node,
          fallbackNodes: fallbackNodes,
          relayCandidates: relayCandidates,
          isSmart: isSmart,
          smartReason: smartReason,
        );
      });

  Future<void> shutdownForQuit(Duration timeout) =>
      _platformBridge.shutdownForQuit(
        isBusy: _operations.isBusy,
        disconnect: disconnect,
        timeout: timeout,
      );

  Future<bool> isUnderlyingCaptivePortal() =>
      _platformBridge.isUnderlyingCaptivePortal();

  Future<List<String>> getCoreLogs() => _platformBridge.getCoreLogs();

  void dispose() {
    _disposed = true;
    _connectGeneration++;
    _abortActiveConnect();
    unawaited(_moduleStatusSub?.cancel());
    _moduleStatusSub = null;
    unawaited(_config.stopAllModules());
    _notification.dispose();
    _status.dispose();
    _nativeEvents?.dispose();
    _mock.dispose();
  }
}
