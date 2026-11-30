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
import 'mock_traffic_tracker.dart';
import 'singbox_config_generator.dart';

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
  final SplitRulesProvider? _splitRulesProvider;
  final RuleSetsProvider? _ruleSetsProvider;
  final RoutingSnapshotProvider? _routingSnapshotProvider;

  ConnectionState _currentState = ConnectionState.disconnected;
  ConnectionMetrics _currentMetrics = const ConnectionMetrics.empty();
  ServerNode? _currentNode;
  List<ServerNode> _protocolCandidates = const <ServerNode>[];
  final CascadeRelayResolver _relayResolver = CascadeRelayResolver();
  List<SplitRule> _currentSplitRules = const <SplitRule>[];
  List<LocalRuleSetRef> _currentRuleSets = const <LocalRuleSetRef>[];
  RoutingSnapshot? _currentRouting;
  int? _currentTunMtu;

  final _stateController = StreamController<ConnectionState>.broadcast();
  final _coreErrorController = StreamController<String>.broadcast();

  /// Хвост очереди операций туннеля (мьютекс сериализации).
  Future<void>? _lastOperation;

  /// Изменились ли правила, пока туннель устанавливался.
  bool _pendingRulesReload = false;

  DateTime? _connectionStartTime;
  ConnectionNativeEvents? _nativeEvents;

  final MockTrafficTracker _mockTracker = MockTrafficTracker();

  /// Фоновый замер задержки (нативные слои ping не отдают).
  late final LatencySampler _latencySampler;

  /// Последний замер задержки через туннель, мс.
  int? _measuredLatency;

  /// Создает сервис.
  ///
  /// [mode] — режим работы (real/mock); [splitRulesProvider] —
  /// провайдер правил Split Tunneling для генерации конфигурации;
  /// [channel] — переопределение канала (только для тестов).
  VpnConnectionService({
    this.mode = VpnServiceMode.real,
    SplitRulesProvider? splitRulesProvider,
    RuleSetsProvider? ruleSetsProvider,
    RoutingSnapshotProvider? routingSnapshotProvider,
    @visibleForTesting VpnMethodChannel? channel,
    @visibleForTesting LatencyProbe? latencyProbe,
    @visibleForTesting Duration? latencyFirstDelay,
    @visibleForTesting Duration? latencyInterval,
  })  : _channel = channel ??
            (mode == VpnServiceMode.real ? defaultVpnChannel() : null),
        _splitRulesProvider = splitRulesProvider,
        _ruleSetsProvider = ruleSetsProvider,
        _routingSnapshotProvider = routingSnapshotProvider {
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

  /// Получить текущее состояние подключения.
  ConnectionState get currentState => _currentState;

  /// Получить текущие метрики.
  ConnectionMetrics get currentMetrics => _currentMetrics;

  /// Получить текущий узел подключения.
  ServerNode? get currentNode => _currentNode;

  /// Текущий входной каскадный узел (если используется мульти-каскад).
  ServerNode? get currentRelayNode => _relayResolver.currentRelayNode;

  /// Список доступных и поддерживаемых ядром протоколов для текущего узла.
  List<ProtocolType> get availableProtocols => [
        for (final node in _protocolCandidates)
          if (SingBoxConfigGenerator.canGenerate(node)) node.protocol,
      ];

  /// Порт первого доступного TCP-канала текущего узла (для canary-проверки).
  int? get canaryTcpPort {
    for (final node in _protocolCandidates) {
      if (node.protocol.isTcp && SingBoxConfigGenerator.canGenerate(node)) {
        final port = node.config['port'] ?? node.config['server_port'];
        if (port is int && port > 0) return port;
      }
    }
    return null;
  }

  /// Текущий размер MTU для TUN-интерфейса.
  int? get currentTunMtu => _currentTunMtu;

  /// Задаёт размер MTU для TUN-интерфейса.
  void setTunMtu(int? mtu) => _currentTunMtu = mtu;

  /// Подписаться на события из нативного слоя.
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

  /// Сериализует операции над туннелем (AGENTS.md, правило 8).
  ///
  /// Каждая операция выполняется только после завершения предыдущей;
  /// ошибка одной операции не блокирует очередь.
  Future<void> _serialized(Future<void> Function() action) async {
    final previous = _lastOperation;
    final operation = Completer<void>();
    _lastOperation = operation.future;

    // Хвост очереди завершается в finally и никогда не падает,
    // но защищаемся от будущих изменений контракта очереди.
    await previous?.catchError((Object _) {});
    try {
      await action();
    } finally {
      operation.complete();
    }
  }

  /// Применяет отложенные правила сразу после установления туннеля.
  void _flushPendingRulesReload() {
    if (!_pendingRulesReload) return;
    _pendingRulesReload = false;
    unawaited(applySplitRules().then((_) {}, onError: (_) {}));
  }

  /// Проверить доступность VPN на устройстве.
  Future<bool> isVpnAvailable() async {
    if (mode == VpnServiceMode.mock) return true;
    return await _channel!.isVpnAvailable();
  }

  /// Запросить разрешение VPN у пользователя.
  Future<bool> requestVpnPermission() async {
    if (mode == VpnServiceMode.mock) return true;
    return await _channel!.requestVpnPermission();
  }

  /// Подключиться к VPN с указанным узлом, fallback-протоколами и каскадами.
  Future<void> connect(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
  }) =>
      _serialized(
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
    _syncRulesAndRuleSets();
    _setState(ConnectionState.connecting);
    _currentMetrics = const ConnectionMetrics.empty();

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
        splitRules: _currentSplitRules,
        ruleSets: _currentRuleSets,
        routing: _currentRouting,
        tunMtu: _currentTunMtu,
      );
      _currentNode = await _relayResolver.connectWithRelayFallback(
        channel: _channel!,
        plan: plan,
        splitRules: _currentSplitRules,
        ruleSets: _currentRuleSets,
        routing: _currentRouting,
        tunMtu: _currentTunMtu,
      );
    } catch (e) {
      _setState(ConnectionState.error);
      _currentMetrics = const ConnectionMetrics.empty();
      _currentNode = null;
      _relayResolver.clear();
      rethrow;
    }
  }

  /// Мок-подключение для разработки UI.
  Future<void> _connectMock() async {
    try {
      await Future.delayed(const Duration(seconds: 2));
      _setState(ConnectionState.connected);
      _connectionStartTime = DateTime.now();
      _mockTracker.start((m) {
        if (_currentState == ConnectionState.connected) _currentMetrics = m;
      });
      _flushPendingRulesReload();
    } catch (e) {
      _setState(ConnectionState.error);
      _currentMetrics = const ConnectionMetrics.empty();
      _currentNode = null;
      rethrow;
    }
  }

  /// Отключиться от VPN.
  Future<void> disconnect() => _serialized(_disconnectGuarded);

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

  /// Мок-отключение.
  Future<void> _disconnectMock() async {
    try {
      await Future.delayed(const Duration(seconds: 1));
      _setState(ConnectionState.disconnected);
      _currentMetrics = const ConnectionMetrics.empty();
      _currentNode = null;
      _protocolCandidates = const <ServerNode>[];
      _relayResolver.clear();
      _connectionStartTime = null;
      _mockTracker.stop();
    } catch (e) {
      _setState(ConnectionState.error);
      rethrow;
    }
  }

  /// Есть ли доступный резервный входной каскадный узел.
  bool get hasBackupRelay => _relayResolver.hasBackupRelay;

  /// Переключает активный туннель на резервный каскадный узел без разрыва сессии.
  Future<bool> switchToBackupRelay() {
    final completer = Completer<bool>();
    _serialized(() async {
      try {
        completer.complete(await _switchToBackupRelayGuarded());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<bool> _switchToBackupRelayGuarded() async {
    if (!_canReloadTunnel || _currentNode == null) return false;
    _syncRulesAndRuleSets();
    final switched = await _relayResolver.switchToBackupRelay(
      channel: _channel,
      isMock: mode == VpnServiceMode.mock,
      exitNode: _currentNode!,
      splitRules: _currentSplitRules,
      ruleSets: _currentRuleSets,
      routing: _currentRouting,
      tunMtu: _currentTunMtu,
    );
    if (switched && _currentState == ConnectionState.error) {
      _setState(ConnectionState.connected);
    }
    return switched;
  }

  /// Переключает активный туннель на протокол [protocol] через Zero-Drop Live Reload.
  Future<void> switchProtocol(ProtocolType protocol) =>
      _serialized(() => _switchProtocolGuarded(protocol));

  Future<void> _switchProtocolGuarded(ProtocolType protocol) async {
    if (!_canReloadTunnel) return;
    final current = _currentNode;
    if (current == null) return;

    final target = _protocolCandidates.firstWhere(
      (c) => c.protocol == protocol,
      orElse: () => current.copyWith(protocol: protocol),
    );

    if (mode != VpnServiceMode.mock) {
      final channel = _channel;
      if (channel == null) return;
      await channel.reloadConfig(_generateConfig(target));
    }
    _currentNode = target;
    if (_currentState == ConnectionState.error) {
      _setState(ConnectionState.connected);
    }
  }

  bool get _canReloadTunnel =>
      _currentState == ConnectionState.connected ||
      _currentState == ConnectionState.error;

  void _syncRulesAndRuleSets() {
    _currentRouting = _routingSnapshotProvider?.call();
    _currentSplitRules = _currentRouting == null
        ? (_splitRulesProvider?.call() ?? const <SplitRule>[])
        : const <SplitRule>[];
    _currentRuleSets = _ruleSetsProvider?.call() ?? const <LocalRuleSetRef>[];
  }

  String _generateConfig(ServerNode target) {
    _syncRulesAndRuleSets();
    return SingBoxConfigGenerator.generate(
      target,
      splitRules: _currentSplitRules,
      ruleSets: _currentRuleSets,
      routing: _currentRouting,
      relayNode: _relayResolver.currentRelayNode,
      tunMtu: _currentTunMtu,
    );
  }

  /// Выполняет сетевой хэндовер без разрыва соединения (Zero-Drop Live Reload).
  Future<void> handoverNetwork({
    ProtocolType? targetProtocol,
    int? suggestedMtu,
    Duration? latencyInterval,
  }) async {
    if (latencyInterval != null) {
      _latencySampler.updateInterval(latencyInterval);
    }
    final mtuChanged = suggestedMtu != null && suggestedMtu != _currentTunMtu;
    if (suggestedMtu != null) _currentTunMtu = suggestedMtu;

    if (targetProtocol != null && targetProtocol != _currentNode?.protocol) {
      await switchProtocol(targetProtocol);
    } else if (mtuChanged && _canReloadTunnel) {
      await applySplitRules();
    }
  }

  /// Применяет новые правила раздельного туннелирования без разрыва (Zero-Drop).
  Future<void> applySplitRules() => _serialized(_applySplitRulesGuarded);

  Future<void> _applySplitRulesGuarded() async {
    if (_currentState != ConnectionState.connected) {
      if (_currentState.isTransitioning) _pendingRulesReload = true;
      return;
    }
    if (mode == VpnServiceMode.mock) return;
    final node = _currentNode;
    final channel = _channel;
    if (node == null || channel == null) return;
    await channel.reloadConfig(_generateConfig(node));
  }

  /// Освободить ресурсы.
  void dispose() {
    _latencySampler.stop();
    _nativeEvents?.dispose();
    _stateController.close();
    _coreErrorController.close();
    _mockTracker.stop();
  }
}
