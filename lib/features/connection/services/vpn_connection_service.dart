import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/diagnostics_constants.dart';
import '../../../core/platform/vpn_channel_factory.dart';
import '../../../core/platform/vpn_method_channel.dart';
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
import 'tunnel_connectivity_verifier.dart';
import 'tunnel_live_switcher.dart';
import 'tunnel_notification_bridge.dart';
import 'tunnel_operation_queue.dart';
import 'tunnel_session_memory.dart';
import 'tunnel_status_coordinator.dart';

/// Провайдер текущих правил раздельного туннелирования.
typedef SplitRulesProvider = List<SplitRule> Function();

/// Провайдер текущих кэшированных `.srs`-наборов правил.
typedef RuleSetsProvider = List<LocalRuleSetRef> Function();

/// Провайдер полного 3-слойного снимка маршрутизации (режим, Split-DNS, пакеты).
typedef RoutingSnapshotProvider = RoutingSnapshot Function();

/// Режим работы VPN-сервиса (`real` — Platform Channel + sing-box, `mock` — UI-мок).
enum VpnServiceMode { real, mock }

/// Сервис управления VPN-подключением с очередью сериализации (AGENTS.md, #8).
///
/// Состояниями владеет [TunnelStatusCoordinator] (верификация трафика,
/// персистентность сессии, замер задержки); сервис — узлами и операциями.
class VpnConnectionService {
  final VpnServiceMode mode;
  final VpnMethodChannel? _channel;
  final TunnelConfigComposer _config;
  final TunnelOperationQueue _operations = TunnelOperationQueue();

  /// Мост к системному уведомлению: узел и протокол в шторке Android.
  late final TunnelNotificationBridge _notification;

  /// Координатор состояния: статусы, верификация трафика, сессия.
  late final TunnelStatusCoordinator _status;

  ConnectionMetrics _currentMetrics = const ConnectionMetrics.empty();
  ServerNode? _currentNode;
  List<ServerNode> _protocolCandidates = const <ServerNode>[];
  final CascadeRelayResolver _relayResolver = CascadeRelayResolver();
  static const TunnelLiveSwitcher _liveSwitcher = TunnelLiveSwitcher();
  int? _currentTunMtu;

  ConnectionNativeEvents? _nativeEvents;

  final MockTunnelSession _mock = MockTunnelSession();

  /// Создает сервис.
  ///
  /// [mode] — режим работы (real/mock); [splitRulesProvider] — правила
  /// Split Tunneling; [channel] — переопределение канала (только для тестов);
  /// [connectivityVerifier] — зонд реального трафика после connect;
  /// [sessionMemory] — восстановление узла после рестарта приложения.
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
    if (_channel != null) {
      _subscribeToNativeEvents();
      unawaited(_status.syncInitialState(_channel));
    }
  }

  /// Поток изменений состояния подключения.
  Stream<ConnectionState> get stateStream => _status.stateStream;

  /// Поток ошибок ядра (для детекции DPI/сбоев в failover).
  Stream<String> get coreErrorStream => _status.coreErrorStream;
  ConnectionState get currentState => _status.current;

  /// Получить текущие метрики.
  ConnectionMetrics get currentMetrics => _currentMetrics;

  /// Получить текущий узел подключения.
  ServerNode? get currentNode => _currentNode;

  /// Узел, для которого собираются правила (при живой смене — целевой).
  ServerNode? get routingNode => _config.syncTarget ?? _currentNode;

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
      connectionDuration: () => _status.connectionDurationSeconds,
      measuredLatency: () => _status.measuredLatency,
      onState: _status.handleNativeState,
      onMetrics: (metrics) => _currentMetrics = metrics,
      onError: _status.handleNativeError,
    );
  }

  /// Снимок сессии для сохранения (правило 6: восстановление после рестарта).
  TunnelSessionRecord? _sessionSnapshot() {
    final node = _currentNode;
    if (node == null) return null;
    return TunnelSessionRecord(
      node: node,
      candidates: _protocolCandidates.isEmpty
          ? <ServerNode>[node]
          : _protocolCandidates,
      relay: _relayResolver.currentRelayNode,
      relayCandidates: _relayResolver.relayCandidates,
    );
  }

  /// Повторно отправляет данные текущего узла в шторку (смена режима «Авто»).
  void refreshNotification() {
    if (_status.current.isActive) unawaited(_notification.push(_currentNode));
  }

  /// Применяет восстановленную сессию: узел, кандидаты, каскад.
  void _adoptRestoredSession(TunnelSessionRecord record) {
    _currentNode = record.node;
    _protocolCandidates = List.unmodifiable(record.candidates);
    _relayResolver.reset(record.relayCandidates);
    _relayResolver.setCurrent(record.relay);
  }

  /// Подключиться к VPN с указанным узлом, fallback-протоколами и каскадами.
  Future<void> connect(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
  }) =>
      _operations.run(() async {
        if (_status.current.isTransitioning || _status.current.isActive) {
          throw StateError('Подключение уже активно или в процессе');
        }
        _protocolCandidates = fallbackNodes.isNotEmpty
            ? List.unmodifiable(fallbackNodes)
            : <ServerNode>[node];
        _relayResolver.reset(relayCandidates);
        _currentNode = node;
        _config.sync();
        _status.set(ConnectionState.connecting);
        _currentMetrics = const ConnectionMetrics.empty();
        // Данные уведомления — до старта сервиса, чтобы имя узла было верным.
        unawaited(_notification.push(node));
        if (mode == VpnServiceMode.mock) {
          await _mock.connect((m) {
            if (_status.current == ConnectionState.connected) {
              _currentMetrics = m;
            }
          });
          _status.completeMockConnected();
        } else {
          await _connectReal(node);
        }
      });

  /// Реальное подключение через Platform Channel (с пропуском неподдерживаемых конфигов).
  Future<void> _connectReal(ServerNode node) async {
    try {
      _currentNode = await _relayResolver.connectCandidates(
        channel: _channel!,
        node: node,
        protocolCandidates: _protocolCandidates,
        splitRules: _config.splitRules,
        ruleSets: _config.ruleSets,
        routing: _config.routing,
        tunMtu: _currentTunMtu,
      );
      _markApplied();
      // Failover мог заменить узел на резервный — синхронизируем уведомление.
      unawaited(_notification.push(_currentNode));
    } catch (e) {
      _resetTunnelState(clearCandidates: false);
      _status.set(ConnectionState.error);
      rethrow;
    }
  }

  /// Отключиться от VPN.
  Future<void> disconnect() => _operations.run(() async {
        if (_status.current == ConnectionState.disconnected) return;
        _status.set(ConnectionState.disconnecting);
        _config.resetApplied();
        if (mode == VpnServiceMode.mock) {
          await _mock.disconnect();
          _status.set(ConnectionState.disconnected);
          _resetTunnelState();
        } else {
          try {
            await _channel!.disconnect();
          } on VpnChannelException catch (e) {
            if (e.code == 'NOT_CONNECTED') {
              _status.set(ConnectionState.disconnected);
              _resetTunnelState();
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
    _currentMetrics = const ConnectionMetrics.empty();
    _currentNode = null;
    if (clearCandidates) _protocolCandidates = const <ServerNode>[];
    _relayResolver.clear();
  }

  /// Переключает активный туннель на резервный каскадный узел без разрыва сессии.
  Future<bool> switchToBackupRelay() =>
      _operations.run(_switchToBackupRelayGuarded);

  Future<bool> _switchToBackupRelayGuarded() async {
    final node = _currentNode;
    if (!_canReloadTunnel || node == null) return false;
    final recovering = _status.current == ConnectionState.error;
    if (recovering) _status.beginRecovery();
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
    if (!switched) {
      if (recovering) _status.cancelRecovery();
      return false;
    }
    _markApplied();
    return _status.finishRecoveryIfNeeded(verifyTraffic: true);
  }

  /// Переключает туннель на другой узел без `disconnect()`.
  Future<void> switchNode(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
  }) =>
      _operations.run(() async {
        if (!_canReloadTunnel) return;
        final previousNode = _currentNode;
        final previousCandidates = _protocolCandidates;
        final previousRelays = _relayResolver.relayCandidates;
        final previousRelay = _relayResolver.currentRelayNode;
        final candidates =
            TunnelLiveSwitcher.mergeCandidates(node, fallbackNodes);
        _protocolCandidates = candidates;
        _relayResolver.reset(relayCandidates);
        final recovering = _status.current == ConnectionState.error;
        if (recovering) _status.beginRecovery();
        _config.sync(target: node);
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
          await _adoptLiveSwitch(result);
        } on LiveSwitchFailure catch (failure) {
          _restoreLiveSwitch(
            failure,
            previousNode,
            previousCandidates,
            recovering: recovering,
          );
          rethrow;
        }
      });

  /// Переключает протокол активного узла; null — автоматический порядок.
  ///
  /// [candidates] — актуальный упорядоченный список каналов узла (например,
  /// после пересчёта «Авто»); без него берётся список текущего подключения.
  Future<void> switchProtocol(
    ProtocolType? protocol, {
    List<ServerNode>? candidates,
  }) =>
      _operations.run(() async {
        if (!_canReloadTunnel) return;
        final current = _currentNode;
        if (current == null) return;
        final previousCandidates = _protocolCandidates;
        final recovering = _status.current == ConnectionState.error;
        if (recovering) _status.beginRecovery();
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
            forceReload: recovering,
          );
          await _adoptLiveSwitch(result);
        } on LiveSwitchFailure catch (failure) {
          _restoreLiveSwitch(
            failure,
            current,
            previousCandidates,
            recovering: recovering,
          );
          rethrow;
        }
      });

  Future<void> _adoptLiveSwitch(LiveSwitchResult result) async {
    _currentNode = result.node;
    _protocolCandidates = result.candidates;
    _markApplied();
    // Узел и протокол могли измениться — обновляем подпись уведомления.
    unawaited(_notification.push(result.node));
    final ok = await _status.finishRecoveryIfNeeded(verifyTraffic: true);
    if (!ok) {
      throw StateError(DiagnosticsConstants.trafficVerificationFailedError);
    }
  }

  /// Останавливает мёртвый нативный TUN, сохраняя честный статус error в UI.
  Future<void> abortDeadTunnel() => _operations.run(() async {
        if (_status.current != ConnectionState.error) return;
        _config.resetApplied();
        _currentMetrics = const ConnectionMetrics.empty();
        _relayResolver.clear();
        final channel = _channel;
        if (mode != VpnServiceMode.mock && channel != null) {
          await _status.disconnectPreservingError(channel.disconnect);
        }
      });

  void _restoreLiveSwitch(
    LiveSwitchFailure failure,
    ServerNode? node,
    List<ServerNode> candidates, {
    bool recovering = false,
  }) {
    _currentNode = node;
    _protocolCandidates = candidates;
    if (recovering || !failure.rolledBack) _status.cancelRecovery();
  }

  bool get _canReloadTunnel =>
      _status.current.isActive || _status.current == ConnectionState.error;

  /// Обновляет интервал фоновых замеров задержки.
  void updateLatencyInterval(Duration interval) =>
      _status.updateLatencyInterval(interval);

  void _markApplied() => _config.markNodeApplied(
        _currentNode,
        relayNode: _relayResolver.currentRelayNode,
        tunMtu: _currentTunMtu,
      );

  /// Применяет новые правила раздельного туннелирования без разрыва (Zero-Drop).
  Future<void> applySplitRules() => _operations.run(_applySplitRulesGuarded);

  /// Синхронизирует активный туннель с обновлённой подпиской без лишнего reload.
  Future<void> syncSubscriptionUpdate({
    ServerNode? updatedNode,
    List<ServerNode> updatedCandidates = const <ServerNode>[],
    List<ServerNode> updatedRelays = const <ServerNode>[],
  }) =>
      _operations.run(
        () => updatedNode == null
            ? _applySplitRulesGuarded()
            : _runIfConnected(() async {
                final result = await _liveSwitcher.syncUpdatedNode(
                  channel: _channel,
                  isMock: mode == VpnServiceMode.mock,
                  updatedNode: updatedNode,
                  updatedCandidates: updatedCandidates,
                  updatedRelays: updatedRelays,
                  currentNode: _currentNode,
                  currentRelay: _relayResolver.currentRelayNode,
                  config: _config,
                  tunMtu: _currentTunMtu,
                );
                _currentNode = result.node;
                _protocolCandidates = result.candidates;
                _relayResolver.reset(updatedRelays);
                _relayResolver.setCurrent(result.relay);
                if (result.reloaded) unawaited(_notification.push(result.node));
              }),
      );

  Future<void> _runIfConnected(Future<void> Function() action) async {
    if (_status.current != ConnectionState.connected) {
      if (_status.current.isTransitioning) _status.deferRulesFlush();
      return;
    }
    await action();
  }

  Future<void> _applySplitRulesGuarded() => _runIfConnected(
        () => _liveSwitcher.applyRulesIfChanged(
          channel: _channel,
          isMock: mode == VpnServiceMode.mock,
          node: _currentNode,
          relayNode: _relayResolver.currentRelayNode,
          config: _config,
          tunMtu: _currentTunMtu,
        ),
      );

  /// Освободить ресурсы.
  void dispose() {
    _status.dispose();
    _nativeEvents?.dispose();
    _mock.dispose();
  }
}
