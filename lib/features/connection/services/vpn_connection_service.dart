import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/platform/vpn_channel_factory.dart';
import '../../../core/platform/vpn_method_channel.dart';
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
import 'tunnel_notification_bridge.dart';
import 'tunnel_operation_queue.dart';
import 'tunnel_platform_bridge.dart';
import 'tunnel_rules_sync.dart';
import 'tunnel_session_memory.dart';
import 'tunnel_status_coordinator.dart';
import 'tunnel_switch_coordinator.dart';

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
  final bool Function() _killSwitchEnabled;
  int? _currentTunMtu;
  Future<void> _initialSyncFuture = Future<void>.value();
  ConnectionNativeEvents? _nativeEvents;
  late final TunnelPlatformBridge _platformBridge;
  final MockTunnelSession _mock = MockTunnelSession();

  /// Создаёт сервис.
  VpnConnectionService({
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
  })  : _channel = channel ??
            (mode == VpnServiceMode.real ? defaultVpnChannel() : null),
        _killSwitchEnabled = killSwitchEnabled ?? (() => false),
        _config = TunnelConfigComposer(
          splitRulesProvider: splitRulesProvider,
          ruleSetsProvider: ruleSetsProvider,
          routingSnapshotProvider: routingSnapshotProvider,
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
    _nativeEvents = _platformBridge.attachNativeEvents(
      onInitialSync: (run) => _initialSyncFuture = run(),
    );
    _notification.watchTrafficVerification(_status.stateStream);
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

  /// Поддерживается ли системный post-crash Kill Switch на текущей платформе/канале.
  bool get isKillSwitchSupported => _platformBridge.isKillSwitchSupported;

  /// Детальная доступность Kill Switch (отличает отсутствие службы от сбоя связи).
  KillSwitchAvailability get killSwitchAvailability =>
      _platformBridge.killSwitchAvailability;

  /// Получить текущие метрики (длительность всегда синхронизируется с живой сессией).
  ConnectionMetrics get currentMetrics => _status.currentMetrics;
  void _adoptNodeAndCandidates(ServerNode? node, List<ServerNode> candidates) {
    _currentNode = node;
    _protocolCandidates = candidates;
  }

  /// Получить текущий узел подключения.
  ServerNode? get currentNode => _currentNode;

  /// Узел, для которого собираются правила (при живой смене — целевой).
  ServerNode? get routingNode => _config.syncTarget ?? _currentNode;

  /// Текущий входной каскадный узел (если используется мульти-каскад).
  ServerNode? get currentRelayNode => _relayResolver.currentRelayNode;

  /// Все кандидаты протоколов текущей сессии (для паузы/возврата сессии).
  List<ServerNode> get protocolCandidates => _protocolCandidates;

  /// Все кандидаты каскадных релеев текущей сессии.
  List<ServerNode> get relayCandidates => _relayResolver.relayCandidates;

  /// Список доступных и поддерживаемых ядром протоколов для текущего узла.
  List<ProtocolType> get availableProtocols =>
      TunnelChannelInfo.available(_protocolCandidates);

  /// Кандидаты каналов (протокол + транспорт), которые умеет собрать ядро.
  List<ServerNode> get availableChannels =>
      TunnelChannelInfo.availableCandidates(_protocolCandidates);

  /// Порт первого доступного TCP-канала текущего узла (для canary-проверки).
  int? get canaryTcpPort =>
      TunnelChannelInfo.canaryTcpPort(_protocolCandidates);

  /// Текущий размер MTU для TUN-интерфейса.
  int? get currentTunMtu => _currentTunMtu;

  /// Задаёт размер MTU для TUN-интерфейса.
  void setTunMtu(int? mtu) => _currentTunMtu = mtu;

  /// Применяет сетевую подсказку провайдера; `true` — если она изменилась.
  bool setNetworkHint(NetworkHintRule? hint) {
    final previous = _config.networkHint;
    if (previous == hint) return false;
    _config.networkHint = hint;
    _config.stealthLevel = 0;
    return true;
  }

  /// Эскалирует стелс текущего TLS-канала: фрагментация → смена отпечатка.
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

  /// Активен ли «Умный выбор сервера» для текущей сессии.
  bool get isSmartSession => _status.isSmartSession;

  /// Причина выбора сервера от провайдера для текущей умной сессии.
  String? get smartReason => _status.smartReason;

  /// Пересинхронизирует состояние с нативным сервисом (например, после фона).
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
  }) =>
      _operations.run(() async {
        if (_status.current.isTransitioning || _status.current.isActive) {
          throw StateError('Подключение уже активно или в процессе');
        }
        _status.resetStartForNewConnection();
        _config.stealthLevel = 0;
        final decoratedNode = _config.decorateNode(node);
        _protocolCandidates = fallbackNodes.isNotEmpty
            ? fallbackNodes.map(_config.decorateNode).toList(growable: false)
            : <ServerNode>[decoratedNode];
        _relayResolver.reset(relayCandidates);
        _currentNode = decoratedNode;
        _status.setSmartSession(isSmart: isSmart, reason: smartReason);
        _config.sync();
        _status.set(ConnectionState.connecting);
        _status.resetMetrics();
        unawaited(_notification.push(decoratedNode));
        if (mode == VpnServiceMode.mock) {
          await _mock.connect((m) {
            if (_status.current == ConnectionState.connected) {
              _status.setMetrics(m);
            }
          });
          _status.completeMockConnected();
        } else {
          await _connectReal(decoratedNode);
        }
      });

  Future<void> _connectReal(ServerNode node) async {
    final killSwitch = _killSwitchEnabled();
    final channel = _channel!;
    try {
      _currentNode = await _relayResolver.connectCandidates(
        channel: channel,
        node: node,
        protocolCandidates: _protocolCandidates,
        splitRules: _config.splitRules,
        ruleSets: _config.ruleSets,
        routing: _config.routing,
        tunMtu: _currentTunMtu,
        killSwitchEnabled: killSwitch,
      );
      _config.markNodeApplied(
        _currentNode,
        relayNode: _relayResolver.currentRelayNode,
        tunMtu: _currentTunMtu,
      );
      unawaited(_notification.push(_currentNode));
    } catch (e) {
      if (killSwitch &&
          !TunnelPlatformBridge.isPreTunnelError(e) &&
          channel.supportsPostCrashKillSwitch &&
          await channel.enterKillSwitchHold()) {
        _status.engageKillSwitch();
      } else {
        _resetTunnelState(clearCandidates: false);
        _status.set(ConnectionState.error);
      }
      rethrow;
    }
  }

  void _completeDisconnect() {
    _status.set(ConnectionState.disconnected);
    _resetTunnelState();
  }

  Future<void> disconnect() => _operations.run(() async {
        if (_status.current == ConnectionState.disconnected) return;
        _status.set(ConnectionState.disconnecting);
        _config.resetApplied();
        if (mode == VpnServiceMode.mock) {
          await _mock.disconnect();
          _completeDisconnect();
        } else {
          try {
            await _channel!.disconnect();
            _completeDisconnect();
          } on VpnChannelException catch (e) {
            if (e.code == 'NOT_CONNECTED') {
              _completeDisconnect();
              return;
            }
            _status.set(ConnectionState.error);
            rethrow;
          } catch (e) {
            _status.set(ConnectionState.error);
            rethrow;
          }
        }
      });

  void _resetTunnelState({bool clearCandidates = true}) {
    _config.resetApplied();
    _status.resetMetrics();
    _currentNode = null;
    _status.setSmartSession(isSmart: false);
    if (clearCandidates) _protocolCandidates = const <ServerNode>[];
    _relayResolver.clear();
  }

  Future<bool> switchToBackupRelay() =>
      _operations.run(_switchCoordinator.switchToBackupRelay);

  Future<void> switchNode(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) =>
      _operations.run(
        () => _switchCoordinator.switchNode(
          node,
          fallbackNodes: fallbackNodes,
          relayCandidates: relayCandidates,
          isSmart: isSmart,
          smartReason: smartReason,
        ),
      );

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

  Future<void> engageKillSwitch() =>
      _operations.run(_platformBridge.engageKillSwitch);

  Future<void> suspendNativeKillSwitch(bool enabled) =>
      _operations.run(() => _platformBridge.suspendKillSwitch(enabled));

  Future<void> setKillSwitchEnabled(bool enabled) =>
      _operations.run(() => _platformBridge.setKillSwitchEnabled(enabled));

  Future<void> abortDeadTunnel() =>
      _operations.run(_platformBridge.abortDeadTunnel);

  Future<void> handleChannelsExhausted() => _operations.run(
        () => _platformBridge.handleChannelsExhausted(_killSwitchEnabled()),
      );

  void clearError() {
    if (_status.current != ConnectionState.error || _status.isKillSwitchHold) {
      return;
    }
    _resetTunnelState();
    _status.set(ConnectionState.disconnected);
  }

  void updateLatencyInterval(Duration interval) =>
      _status.updateLatencyInterval(interval);

  Future<void> applyStrictIsolation({required bool enabled}) => _operations.run(
        () => _rulesSync.applyStrictIsolation(
          effectiveKillSwitch: _killSwitchEnabled(),
          enabled: enabled,
        ),
      );

  Future<void> applySplitRules({bool forceReload = false}) => _operations.run(
        () => _rulesSync.applyIfChanged(
          killSwitchEnabled: _killSwitchEnabled(),
          forceReload: forceReload,
        ),
      );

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

  Future<bool> isUnderlyingCaptivePortal() =>
      _platformBridge.isUnderlyingCaptivePortal();

  Future<List<String>> getCoreLogs() => _platformBridge.getCoreLogs();

  Future<void> shutdownForQuit(Duration timeout) =>
      _platformBridge.shutdownForQuit(
        isBusy: _operations.isBusy,
        disconnect: disconnect,
        timeout: timeout,
      );

  void dispose() {
    _notification.dispose();
    _status.dispose();
    _nativeEvents?.dispose();
    _mock.dispose();
  }
}
