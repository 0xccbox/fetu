import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/platform/vpn_method_channel.dart';
import '../models/connection_error.dart';
import '../models/connection_metrics.dart';
import '../models/connection_state.dart';
import '../models/server_node.dart';
import '../services/singbox_config_generator.dart';
import '../services/tunnel_live_switcher.dart';
import '../services/vpn_connection_service.dart';

/// Контроллер управления VPN-подключением для UI.
///
/// Оркестрирует работу VpnConnectionService и уведомляет UI об изменениях.
/// Подписывается на обновления метрик и пробрасывает их в виджеты.
class ConnectionController extends ChangeNotifier {
  final VpnConnectionService _service;
  final Future<bool> Function()? _handleLockedDisconnect;
  Timer? _metricsPollingTimer;
  StreamSubscription<ConnectionState>? _stateSubscription;
  StreamSubscription<String>? _coreErrorSubscription;
  String? _errorMessage;
  ConnectionError? _errorCode;
  ConnectionError? _pendingCoreErrorCode;
  bool _starting = false;
  bool _preparing = false;
  bool _switching = false;
  String? _switchingNodeId;
  ({
    ServerNode node,
    Object? origin,
    bool isSmart,
    String? smartReason
  })? _lastConnectedSelection;
  final _nodeChangeController = StreamController<ServerNode>.broadcast();

  /// Создаёт контроллер для сервиса подключения.
  ConnectionController(
    this._service, {
    Future<bool> Function()? handleLockedDisconnect,
  }) : _handleLockedDisconnect = handleLockedDisconnect {
    _stateSubscription = _service.stateStream.listen(_handleServiceState);
    _coreErrorSubscription = _service.coreErrorStream.listen(_handleCoreError);
    if (_service.currentState == ConnectionState.error) {
      _errorCode = _service.isKillSwitchActive
          ? ConnectionError.killSwitchActive
          : ConnectionError.connectFailed;
    }
    _startPollingMetrics();
  }

  /// Текущее состояние подключения
  ConnectionState get state => _service.currentState;

  /// Активен ли нативный hold-режим Kill Switch.
  bool get isKillSwitchActive => _service.isKillSwitchActive;

  /// Дожидается первичной синхронизации состояния с нативным/системным ядром.
  Future<void> ensureInitialStateSynced() =>
      _service.ensureInitialStateSynced();

  /// Текущие метрики подключения
  ConnectionMetrics get metrics => _service.currentMetrics;

  /// Текущий узел подключения
  ServerNode? get currentNode => _service.currentNode;

  /// Текущий входной каскадный узел (если используется мульти-каскад).
  ServerNode? get currentRelayNode => _service.currentRelayNode;

  /// Подключен ли текущий узел через умный выбор сервера.
  bool get isCurrentNodeSmart {
    final node = currentNode;
    if (node == null) return false;
    final selection = _lastConnectedSelection;
    if (selection != null) {
      // Failover может заменить объект узла, сохранив id и адрес.
      final sameNode = identical(node, selection.node) ||
          (node.id == selection.node.id &&
              node.address == selection.node.address);
      if (sameNode) return selection.isSmart;
    }
    return _service.isSmartSession;
  }

  /// Причина выбора сервера в активном умном режиме (если сохранена).
  String? get currentSmartReason {
    if (!isCurrentNodeSmart) return null;
    final selection = _lastConnectedSelection;
    final node = currentNode;
    if (selection != null && node != null) {
      final sameNode = identical(node, selection.node) ||
          (node.id == selection.node.id &&
              node.address == selection.node.address);
      if (sameNode && selection.smartReason != null) {
        return selection.smartReason;
      }
    }
    return _service.smartReason;
  }

  /// Пересинхронизирует состояние туннеля с нативным сервисом после фона.
  Future<void> syncWithNativeState() async {
    if (await _service.syncWithNativeState()) {
      notifyListeners();
    }
  }

  /// Строка подписки, из которой запущен текущий узел, если известна.
  Object? get currentNodeOrigin {
    final selection = _lastConnectedSelection;
    final node = currentNode;
    if (selection == null || node == null) return null;
    // Failover может заменить объект узла, сохранив id и адрес.
    final sameNode = identical(node, selection.node) ||
        (node.id == selection.node.id &&
            node.address == selection.node.address);
    return sameNode ? selection.origin : null;
  }

  /// Сообщение об ошибке (debug-текст, не для UI)
  String? get errorMessage => _errorMessage;

  /// Код ошибки последней операции (для локализации в UI).
  ConnectionError? get errorCode => _errorCode;

  /// Сбрасывает ошибку последнего подключения (кроме активного Kill Switch).
  void clearError() {
    if (_errorCode == ConnectionError.killSwitchActive ||
        _service.isKillSwitchActive) {
      return;
    }
    _service.clearError();
    if (_errorCode != null || _errorMessage != null) {
      _errorCode = null;
      _errorMessage = null;
      _pendingCoreErrorCode = null;
      notifyListeners();
    }
  }

  /// Идёт подбор маршрута до вызова нативного `connect()`.
  bool get isPreparing => _preparing;

  /// Есть ли активная или переходная сессия на уровне сервиса.
  bool get hasActiveSession => _service.hasActiveSession;

  /// Обновляет флаг подготовки маршрута до запуска туннеля (мгновенный отклик UI).
  void setPreparing(bool value) {
    if (_preparing == value) return;
    _preparing = value;
    notifyListeners();
  }

  /// Идёт ли live-переключение узла или протокола.
  bool get isSwitching => _switching;

  /// Узел, который сейчас переключается (для индикатора в списке).
  String? get switchingNodeId => _switchingNodeId;

  /// Успешные live-переключения узла (для перезапуска failover в DI).
  Stream<ServerNode> get nodeChanges => _nodeChangeController.stream;

  void _handleCoreError(String message) {
    final code = ConnectionError.fromNativeCode(message);
    if (code != null) {
      _pendingCoreErrorCode = code;
      if (state == ConnectionState.error && _errorCode != code) {
        _errorCode = code;
        notifyListeners();
      }
    }
  }

  void _handleServiceState(ConnectionState nextState) {
    switch (nextState) {
      case ConnectionState.connecting:
      case ConnectionState.connected:
        _preparing = false;
        _errorMessage = null;
        _errorCode = null;
        _pendingCoreErrorCode = null;
        _startPollingMetrics();
      case ConnectionState.error:
        // Асинхронный сбой ядра или верификации приходит через stateStream/errorStream
        // уже после возврата connect(): без этого UI остаётся в «Не защищено».
        _errorCode ??= _pendingCoreErrorCode ?? ConnectionError.connectFailed;
        _errorMessage ??= 'Не удалось подключиться';
        _pendingCoreErrorCode = null;
        _lastConnectedSelection = null;
        _stopPollingMetrics();
      case ConnectionState.disconnected:
        _errorCode = null;
        _errorMessage = null;
        _pendingCoreErrorCode = null;
        _lastConnectedSelection = null;
        _stopPollingMetrics();
      case ConnectionState.disconnecting:
        break;
    }
    notifyListeners();
  }

  static ConnectionError _errorCodeFor(Object error) => switch (error) {
        LiveSwitchFailure() => error.cause is DnsConfigGenerationException
            ? ConnectionError.dnsUnsupported
            : ConnectionError.switchFailed,
        DnsConfigGenerationException() => ConnectionError.dnsUnsupported,
        VpnChannelException() => ConnectionError.fromNativeCode(error.code) ??
            ConnectionError.connectFailed,
        _ => ConnectionError.connectFailed,
      };

  void _recordFailure(String message, Object error, String debugTag) {
    _errorMessage = message;
    _errorCode = _errorCodeFor(error);
    // Правило 16: в логи не попадают адреса/URL — только тип ошибки.
    if (kDebugMode) {
      debugPrint('[ConnectionController] $debugTag: ${error.runtimeType}');
    }
  }

  /// Подключиться к явно указанному серверу; [origin] — источник для UI.
  Future<void> connect(
    ServerNode node, {
    Object? origin,
    bool isSmart = false,
    String? smartReason,
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
  }) async {
    _errorMessage = null;
    _errorCode = null;
    final previousSelection = _lastConnectedSelection;
    _lastConnectedSelection = (
      node: node,
      origin: origin,
      isSmart: isSmart,
      smartReason: smartReason,
    );
    notifyListeners();

    try {
      await _service.connect(
        node,
        fallbackNodes: fallbackNodes,
        relayCandidates: relayCandidates,
        isSmart: isSmart,
        smartReason: smartReason,
      );
      _lastConnectedSelection = (
        node: _service.currentNode ?? node,
        origin: origin,
        isSmart: isSmart,
        smartReason: smartReason,
      );
      notifyListeners();
    } catch (e) {
      _lastConnectedSelection = previousSelection;
      _recordFailure('Не удалось подключиться', e, 'connect failed');
      notifyListeners();
      rethrow;
    }
  }

  /// Отключиться от VPN
  Future<void> disconnect() async {
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();

    try {
      await _service.disconnect();
      notifyListeners();
    } catch (e) {
      _recordFailure('Не удалось отключиться', e, 'disconnect failed');
      _errorCode = ConnectionError.disconnectFailed;
      notifyListeners();
      rethrow;
    }
  }

  /// Запускает операцию переключения (узла или протокола) с общей обработкой
  /// индикации, ошибок и сброса промежуточного состояния.
  Future<bool> _runSwitch(
    String nodeId,
    String failureLabel,
    String debugTag,
    Future<bool> Function() action,
  ) async {
    _switching = true;
    _switchingNodeId = nodeId;
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();
    try {
      return await action();
    } catch (error) {
      _recordFailure(failureLabel, error, debugTag);
      return false;
    } finally {
      _switching = false;
      _switchingNodeId = null;
      notifyListeners();
    }
  }

  /// Переключает активный туннель на [node] без ручного отключения.
  ///
  /// Returns: true, если новое подключение применилось.
  Future<bool> switchNode(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    Object? origin,
    bool isSmart = false,
    String? smartReason,
  }) async {
    if (!state.isActive || _switching) return false;
    return _runSwitch(
      node.id,
      'Не удалось переключить сервер',
      'switch node failed',
      () async {
        await _service.switchNode(
          node,
          fallbackNodes: fallbackNodes,
          relayCandidates: relayCandidates,
          isSmart: isSmart,
          smartReason: smartReason,
        );
        final active = _service.currentNode;
        if (active == null ||
            !_service.currentState.isActive ||
            active.id != node.id ||
            active.address != node.address) {
          return false;
        }
        _lastConnectedSelection = (
          node: active,
          origin: origin,
          isSmart: isSmart,
          smartReason: smartReason,
        );
        _emitNodeChange(active);
        return true;
      },
    );
  }

  /// Переключает протокол активного узла; null — автоматический порядок.
  ///
  /// [candidates] — актуальный упорядоченный список каналов узла.
  ///
  /// Returns: true, если протокол применился.
  Future<bool> switchProtocol(
    ProtocolType? protocol, {
    List<ServerNode>? candidates,
  }) async {
    final node = _service.currentNode;
    if (!state.isActive || _switching || node == null) return false;
    return _runSwitch(
      node.id,
      'Не удалось переключить протокол',
      'switch protocol failed',
      () async {
        await _service.switchProtocol(protocol, candidates: candidates);
        final active = _service.currentNode;
        if (active == null || !_service.currentState.isActive) return false;
        _lastConnectedSelection = (
          node: active,
          origin: _lastConnectedSelection?.origin,
          isSmart: _lastConnectedSelection?.isSmart ?? _service.isSmartSession,
          smartReason:
              _lastConnectedSelection?.smartReason ?? _service.smartReason,
        );
        _emitNodeChange(active);
        return true;
      },
    );
  }

  void _emitNodeChange(ServerNode node) {
    if (!_nodeChangeController.isClosed) _nodeChangeController.add(node);
  }

  /// Выполняет ручное отключение, учитывая блокировку на уровне Android.
  Future<bool> disconnectFromUser() async {
    if (await _handleLockedDisconnect?.call() ?? false) return false;
    try {
      await disconnect();
      return true;
    } catch (_) {
      return false; // Ошибка уже доступна интерфейсу через errorCode.
    }
  }

  /// Переключает VPN из UI, передавая [origin] при новом подключении.
  Future<void> toggle({
    ServerNode Function()? resolveNode,
    List<ServerNode> Function()? resolveCandidates,
    List<ServerNode> Function()? resolveRelays,
    Object? origin,
    bool isSmart = false,
    String? smartReason,
  }) async {
    if (state.isTransitioning || _switching) return;
    if (state.isActive) {
      await disconnectFromUser();
    } else if (resolveNode != null) {
      await connectFromSelection(
        resolveNode,
        resolveCandidates: resolveCandidates,
        resolveRelays: resolveRelays,
        origin: origin,
        isSmart: isSmart,
        smartReason: smartReason,
      );
    } else {
      _errorMessage = null;
      _errorCode = ConnectionError.nodeMissing;
      notifyListeners();
    }
  }

  /// Подключает выбранный узел; [origin] используется только для индикации.
  Future<void> connectFromSelection(
    ServerNode Function() resolveNode, {
    List<ServerNode> Function()? resolveCandidates,
    List<ServerNode> Function()? resolveRelays,
    Object? origin,
    bool isSmart = false,
    String? smartReason,
  }) async {
    if (state.isActive || state.isTransitioning || _starting) return;
    _starting = true;
    try {
      final ServerNode node;
      final List<ServerNode> candidates;
      final List<ServerNode> relays;
      try {
        node = resolveNode();
        candidates = resolveCandidates?.call() ?? const <ServerNode>[];
        relays = resolveRelays?.call() ?? const <ServerNode>[];
      } catch (e) {
        _errorMessage = null;
        _errorCode = ConnectionError.connectFailed;
        if (kDebugMode) {
          debugPrint('[ConnectionController] invalid node: ${e.runtimeType}');
        }
        notifyListeners();
        return;
      }
      await connect(
        node,
        origin: origin,
        isSmart: isSmart,
        smartReason: smartReason,
        fallbackNodes: candidates,
        relayCandidates: relays,
      );
    } catch (_) {
      // connect уже выставил локализуемый код ошибки.
    } finally {
      _starting = false;
    }
  }

  /// Запустить polling метрик (только пока туннель активен, раз в секунду).
  void _startPollingMetrics() {
    if (_metricsPollingTimer != null) return;
    _metricsPollingTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (state.isActive) {
          notifyListeners();
        } else {
          _stopPollingMetrics();
        }
      },
    );
  }

  void _stopPollingMetrics() {
    _metricsPollingTimer?.cancel();
    _metricsPollingTimer = null;
  }

  @override
  void dispose() {
    _stateSubscription?.cancel();
    _coreErrorSubscription?.cancel();
    _metricsPollingTimer?.cancel();
    _nodeChangeController.close();
    _service.dispose();
    super.dispose();
  }
}
