import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/diagnostics_constants.dart';
import '../../../core/platform/vpn_channel_factory.dart';
import '../../../core/platform/vpn_method_channel.dart';
import '../../diagnostics/services/real_delay_probe.dart';
import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../models/connection_metrics.dart';
import '../models/connection_state.dart';
import '../models/local_rule_set_ref.dart';
import '../models/server_node.dart';
import 'cascade_relay_resolver.dart';
import 'connection_native_events.dart';
import 'latency_sampler.dart';
import 'mock_tunnel_session.dart';
import 'tunnel_channel_info.dart';
import 'tunnel_config_composer.dart';
import 'tunnel_live_switcher.dart';
import 'tunnel_notification_bridge.dart';
import 'tunnel_operation_queue.dart';

/// Провайдер текущих правил раздельного туннелирования.
typedef SplitRulesProvider = List<SplitRule> Function();

/// Провайдер текущих кэшированных `.srs`-наборов правил.
typedef RuleSetsProvider = List<LocalRuleSetRef> Function();

/// Провайдер полного 3-слойного снимка маршрутизации (режим, Split-DNS, пакеты).
typedef RoutingSnapshotProvider = RoutingSnapshot Function();

/// Режим работы VPN-сервиса (`real` — Platform Channel + sing-box, `mock` — UI-мок).
enum VpnServiceMode { real, mock }

/// Сервис управления VPN-подключением с очередью сериализации (AGENTS.md, #8).
class VpnConnectionService {
  final VpnServiceMode mode;
  final VpnMethodChannel? _channel;
  final TunnelConfigComposer _config;
  final TunnelOperationQueue _operations = TunnelOperationQueue();

  /// Мост к системному уведомлению: узел и протокол в шторке Android.
  late final TunnelNotificationBridge _notification;

  ConnectionState _currentState = ConnectionState.disconnected;
  ConnectionMetrics _currentMetrics = const ConnectionMetrics.empty();
  ServerNode? _currentNode;
  List<ServerNode> _protocolCandidates = const <ServerNode>[];
  final CascadeRelayResolver _relayResolver = CascadeRelayResolver();
  static const TunnelLiveSwitcher _liveSwitcher = TunnelLiveSwitcher();
  int? _currentTunMtu;

  final _stateController = StreamController<ConnectionState>.broadcast();
  final _coreErrorController = StreamController<String>.broadcast();

  /// Изменились ли правила, пока туннель устанавливался.
  bool _pendingRulesReload = false;

  DateTime? _connectionStartTime;
  ConnectionNativeEvents? _nativeEvents;

  final MockTunnelSession _mock = MockTunnelSession();

  /// Фоновый замер задержки (нативные слои ping не отдают).
  late final LatencySampler _latencySampler;

  /// Последний замер задержки через туннель, мс.
  int? _measuredLatency;

  /// Создает сервис.
  ///
  /// [mode] — режим работы (real/mock); [splitRulesProvider] — правила
  /// Split Tunneling; [channel] — переопределение канала (только для тестов).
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
  })  : _channel = channel ??
            (mode == VpnServiceMode.real ? defaultVpnChannel() : null),
        _config = TunnelConfigComposer(
          splitRulesProvider: splitRulesProvider,
          ruleSetsProvider: ruleSetsProvider,
          routingSnapshotProvider: routingSnapshotProvider,
        ) {
    _notification = TunnelNotificationBridge(
      channel: _channel,
      provider: notificationSession,
    );
    _latencySampler = LatencySampler(
      probe: latencyProbe ?? RealDelayProbe().probe,
      onSample: (ms) => _measuredLatency = ms,
      firstDelay:
          latencyFirstDelay ?? DiagnosticsConstants.latencyFirstProbeDelay,
      interval: latencyInterval ?? DiagnosticsConstants.latencySampleInterval,
    );
    if (_channel != null) {
      _subscribeToNativeEvents();
      unawaited(_syncInitialState());
    }
  }

  /// Поток изменений состояния подключения.
  Stream<ConnectionState> get stateStream => _stateController.stream;

  /// Поток ошибок ядра (для детекции DPI/сбоев в failover).
  Stream<String> get coreErrorStream => _coreErrorController.stream;
  ConnectionState get currentState => _currentState;

  /// Получить текущие метрики.
  ConnectionMetrics get currentMetrics => _currentMetrics;

  /// Получить текущий узел подключения.
  ServerNode? get currentNode => _currentNode;

  /// Текущий входной каскадный узел (если используется мульти-каскад).
  ServerNode? get currentRelayNode => _relayResolver.currentRelayNode;

  /// Список доступных и поддерживаемых ядром протоколов для текущего узла.
  List<ProtocolType> get availableProtocols =>
      TunnelChannelInfo.available(_protocolCandidates);

  /// Порт первого доступного TCP-канала текущего узла (для canary-проверки).
  int? get canaryTcpPort =>
      TunnelChannelInfo.canaryTcpPort(_protocolCandidates);

  /// Текущий размер MTU для TUN-интерфейса.
  int? get currentTunMtu => _currentTunMtu;

  /// Задаёт размер MTU для TUN-интерфейса.
  void setTunMtu(int? mtu) => _currentTunMtu = mtu;

  void _subscribeToNativeEvents() {
    final channel = _channel;
    if (channel == null) return;
    _nativeEvents = ConnectionNativeEvents(
      channel: channel,
      connectionDuration: () => _connectionStartTime == null
          ? 0
          : DateTime.now().difference(_connectionStartTime!).inSeconds,
      measuredLatency: () => _measuredLatency,
      onState: _handleNativeState,
      onMetrics: (metrics) => _currentMetrics = metrics,
      onError: _handleNativeError,
    );
  }

  void _handleNativeState(ConnectionState nextState) {
    _setState(nextState);
    if (nextState == ConnectionState.connected) {
      _connectionStartTime = DateTime.now();
      _latencySampler.start();
      _flushPendingRulesReload();
    } else if (nextState == ConnectionState.disconnected ||
        nextState == ConnectionState.error) {
      _latencySampler.stop();
      _measuredLatency = null;
      if (nextState == ConnectionState.disconnected) {
        _connectionStartTime = null;
        _currentMetrics = const ConnectionMetrics.empty();
        _relayResolver.clear();
        _pendingRulesReload = false;
      }
    }
  }

  void _handleNativeError(String error) {
    if (kDebugMode) debugPrint('[VpnConnectionService] Native error received');
    _coreErrorController.add(error);
    _setState(ConnectionState.error);
  }

  void _setState(ConnectionState next) {
    if (_currentState == next) return;
    _currentState = next;
    if (!_stateController.isClosed) _stateController.add(next);
  }

  Future<void> _syncInitialState() async {
    final channel = _channel;
    if (channel == null) return;
    try {
      final status = await channel.getStatus();
      _setState(ConnectionNativeEvents.mapNativeStatus(status));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[VpnConnectionService] Initial state sync skipped');
      }
    }
  }

  void _flushPendingRulesReload() {
    if (!_pendingRulesReload) return;
    _pendingRulesReload = false;
    unawaited(applySplitRules().then((_) {}, onError: (_) {}));
  }

  /// Подключиться к VPN с указанным узлом, fallback-протоколами и каскадами.
  Future<void> connect(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
  }) =>
      _operations.run(
        () => _connectGuarded(
          node,
          fallbackNodes: fallbackNodes,
          relayCandidates: relayCandidates,
        ),
      );

  Future<void> _connectGuarded(
    ServerNode node, {
    required List<ServerNode> fallbackNodes,
    required List<ServerNode> relayCandidates,
  }) async {
    if (_currentState.isTransitioning || _currentState.isActive) {
      throw StateError('Подключение уже активно или в процессе');
    }

    _protocolCandidates = fallbackNodes.isNotEmpty
        ? List.unmodifiable(fallbackNodes)
        : <ServerNode>[node];
    _relayResolver.reset(relayCandidates);
    _currentNode = node;
    _config.sync();
    _setState(ConnectionState.connecting);
    _currentMetrics = const ConnectionMetrics.empty();
    // Данные уведомления — до старта сервиса, чтобы имя узла было верным.
    unawaited(_notification.push(node));

    if (mode == VpnServiceMode.mock) {
      await _connectMock();
    } else {
      await _connectReal(node);
    }
  }

  /// Реальное подключение через Platform Channel (с пропуском неподдерживаемых конфигов).
  Future<void> _connectReal(ServerNode node) async {
    try {
      final candidates = [
        node,
        for (final c in _protocolCandidates)
          if (c.protocol != node.protocol) c,
      ];
      final plan = _relayResolver.buildInitialPlan(
        exitCandidates: candidates,
        splitRules: _config.splitRules,
        ruleSets: _config.ruleSets,
        routing: _config.routing,
        tunMtu: _currentTunMtu,
      );
      _currentNode = await _relayResolver.connectWithRelayFallback(
        channel: _channel!,
        plan: plan,
        splitRules: _config.splitRules,
        ruleSets: _config.ruleSets,
        routing: _config.routing,
        tunMtu: _currentTunMtu,
      );
      // Failover мог заменить узел на резервный — синхронизируем уведомление.
      unawaited(_notification.push(_currentNode));
    } catch (e) {
      _setState(ConnectionState.error);
      _currentMetrics = const ConnectionMetrics.empty();
      _currentNode = null;
      _relayResolver.clear();
      rethrow;
    }
  }

  Future<void> _connectMock() async {
    await _mock.connect((metrics) {
      if (_currentState == ConnectionState.connected) _currentMetrics = metrics;
    });
    _setState(ConnectionState.connected);
    _connectionStartTime = DateTime.now();
    _flushPendingRulesReload();
  }

  /// Отключиться от VPN.
  Future<void> disconnect() => _operations.run(_disconnectGuarded);

  Future<void> _disconnectGuarded() async {
    if (_currentState == ConnectionState.disconnected) return;
    _setState(ConnectionState.disconnecting);
    if (mode == VpnServiceMode.mock) {
      await _disconnectMock();
    } else {
      await _disconnectReal();
    }
  }

  /// Реальное отключение через Platform Channel.
  Future<void> _disconnectReal() async {
    try {
      await _channel!.disconnect();
    } catch (e) {
      _setState(ConnectionState.error);
      rethrow;
    }
  }

  Future<void> _disconnectMock() async {
    await _mock.disconnect();
    _setState(ConnectionState.disconnected);
    _currentMetrics = const ConnectionMetrics.empty();
    _currentNode = null;
    _protocolCandidates = const <ServerNode>[];
    _relayResolver.clear();
    _connectionStartTime = null;
  }

  /// Переключает активный туннель на резервный каскадный узел без разрыва сессии.
  Future<bool> switchToBackupRelay() =>
      _operations.run(_switchToBackupRelayGuarded);

  Future<bool> _switchToBackupRelayGuarded() async {
    final node = _currentNode;
    if (!_canReloadTunnel || node == null) return false;
    _config.sync();
    final switched = await _liveSwitcher.switchBackupRelay(
      channel: _channel,
      isMock: mode == VpnServiceMode.mock,
      exitNode: node,
      relayResolver: _relayResolver,
      splitRules: _config.splitRules,
      ruleSets: _config.ruleSets,
      routing: _config.routing,
      tunMtu: _currentTunMtu,
    );
    if (switched && _currentState == ConnectionState.error) {
      _setState(ConnectionState.connected);
    }
    return switched;
  }

  /// Переключает туннель на другой узел без `disconnect()`.
  Future<void> switchNode(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
  }) =>
      _operations.run(
        () => _switchNodeGuarded(
          node,
          fallbackNodes: fallbackNodes,
          relayCandidates: relayCandidates,
        ),
      );

  Future<void> _switchNodeGuarded(
    ServerNode node, {
    required List<ServerNode> fallbackNodes,
    required List<ServerNode> relayCandidates,
  }) async {
    if (!_canReloadTunnel) return;
    final previousNode = _currentNode;
    final previousCandidates = _protocolCandidates;
    final previousRelays = _relayResolver.relayCandidates;
    final previousRelay = _relayResolver.currentRelayNode;

    final candidates = TunnelLiveSwitcher.mergeCandidates(node, fallbackNodes);
    _protocolCandidates = candidates;
    _relayResolver.reset(relayCandidates);
    _config.sync();

    try {
      final result = await _liveSwitcher.switchNode(
        channel: _channel,
        isMock: mode == VpnServiceMode.mock,
        target: node,
        candidates: candidates,
        relayResolver: _relayResolver,
        splitRules: _config.splitRules,
        ruleSets: _config.ruleSets,
        routing: _config.routing,
        tunMtu: _currentTunMtu,
        previousNode: previousNode,
        previousRelays: previousRelays,
        previousRelay: previousRelay,
      );
      _adoptLiveSwitch(result);
    } on LiveSwitchFailure catch (failure) {
      _restoreLiveSwitch(failure, previousNode, previousCandidates);
      rethrow;
    }
  }

  /// Переключает протокол активного узла; null — автоматический порядок.
  ///
  /// [candidates] — актуальный упорядоченный список каналов узла (например,
  /// после пересчёта «Авто»); без него берётся список текущего подключения.
  Future<void> switchProtocol(
    ProtocolType? protocol, {
    List<ServerNode>? candidates,
  }) =>
      _operations.run(() => _switchProtocolGuarded(protocol, candidates));

  Future<void> _switchProtocolGuarded(
    ProtocolType? protocol,
    List<ServerNode>? candidates,
  ) async {
    if (!_canReloadTunnel) return;
    final current = _currentNode;
    if (current == null) return;
    final previousCandidates = _protocolCandidates;
    _config.sync();

    try {
      final result = await _liveSwitcher.switchProtocol(
        channel: _channel,
        isMock: mode == VpnServiceMode.mock,
        protocol: protocol,
        current: current,
        candidates: (candidates != null && candidates.isNotEmpty)
            ? candidates
            : previousCandidates,
        currentRelay: _relayResolver.currentRelayNode,
        splitRules: _config.splitRules,
        ruleSets: _config.ruleSets,
        routing: _config.routing,
        tunMtu: _currentTunMtu,
        forceReload: _currentState == ConnectionState.error,
      );
      _adoptLiveSwitch(result);
    } on LiveSwitchFailure catch (failure) {
      _restoreLiveSwitch(failure, current, previousCandidates);
      rethrow;
    }
  }

  void _adoptLiveSwitch(LiveSwitchResult result) {
    _currentNode = result.node;
    _protocolCandidates = result.candidates;
    // Узел и протокол могли измениться — обновляем подпись уведомления.
    unawaited(_notification.push(result.node));
    if (_currentState == ConnectionState.error) {
      _setState(ConnectionState.connected);
    }
  }

  void _restoreLiveSwitch(
    LiveSwitchFailure failure,
    ServerNode? node,
    List<ServerNode> candidates,
  ) {
    _currentNode = node;
    _protocolCandidates = candidates;
    if (!failure.rolledBack) _setState(ConnectionState.error);
  }

  bool get _canReloadTunnel =>
      _currentState.isActive || _currentState == ConnectionState.error;

  /// Обновляет интервал фоновых замеров задержки.
  void updateLatencyInterval(Duration interval) =>
      _latencySampler.updateInterval(interval);

  /// Применяет новые правила раздельного туннелирования без разрыва (Zero-Drop).
  Future<void> applySplitRules() => _operations.run(_applySplitRulesGuarded);

  Future<void> _applySplitRulesGuarded() async {
    if (_currentState != ConnectionState.connected) {
      if (_currentState.isTransitioning) _pendingRulesReload = true;
      return;
    }
    if (mode == VpnServiceMode.mock) return;
    final node = _currentNode;
    final channel = _channel;
    if (node == null || channel == null) return;
    _config.sync();
    await channel.reloadConfig(
      _config.generate(
        node,
        relayNode: _relayResolver.currentRelayNode,
        tunMtu: _currentTunMtu,
      ),
    );
  }

  /// Освободить ресурсы.
  void dispose() {
    _latencySampler.stop();
    _nativeEvents?.dispose();
    _stateController.close();
    _coreErrorController.close();
    _mock.dispose();
  }
}
