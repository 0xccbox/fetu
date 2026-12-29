/// Наблюдатель за сменой сети с защитой от флаппинга и умным хэндовером.
///
/// Отслеживает события Wi-Fi ↔ Сотовая связь, выдерживает паузу стабилизации (debounce),
/// предотвращает перегрузку туннеля (flap guard) и определяет оптимальные параметры
/// (протокол, MTU, интервал замеров) для нового физического интерфейса.
library;

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../../core/platform/physical_network_change.dart';
import '../../connection/models/server_node.dart';
import '../../servers/services/network_probe_service.dart';
import '../../servers/services/network_profile_memory.dart';

part 'network_change_watcher_physical.dart';

/// Колбэк выполнения сетевого хэндовера на активном туннеле.
typedef NetworkHandoverHandler = Future<void> Function(
  NetworkSnapshot newNetwork, {
  ProtocolType? targetProtocol,
  int? suggestedMtu,
});

/// Наблюдатель за состоянием сети и координатор хэндовера.
class NetworkChangeWatcher {
  /// Создаёт наблюдатель сети.
  NetworkChangeWatcher({
    Stream<List<ConnectivityResult>>? connectivityStream,
    NetworkProbeService? probeService,
    NetworkProfileMemory? networkMemory,
    NetworkHandoverHandler? onHandover,
    VoidCallback? onNetworkLost,
    VoidCallback? onNetworkRestored,
    ValueChanged<NetworkSnapshot>? onCaptiveDetected,
    VoidCallback? onCaptiveCleared,
    ValueChanged<NetworkSnapshot>? onUntrustedWifiCandidate,
    Duration debounceDuration = const Duration(milliseconds: 2500),
    int maxHandoverPerMinute = 3,
    Stream<PhysicalNetworkChange>? physicalNetworkStream,
    bool enableCellularAutoTcp = false,
    Future<bool> Function()? physicalCaptiveCheck,
    Future<PhysicalNetworkChange?> Function()? physicalStateProvider,
  })  : _connectivityStream =
            connectivityStream ?? Connectivity().onConnectivityChanged,
        _physicalNetworkStream = physicalNetworkStream,
        _physicalCaptiveCheck = physicalCaptiveCheck,
        _physicalStateProvider = physicalStateProvider,
        _probeService = probeService ?? NetworkProbeService(),
        _networkMemory = networkMemory,
        _onHandover = onHandover,
        _onNetworkLost = onNetworkLost,
        _onNetworkRestored = onNetworkRestored,
        _onCaptiveDetected = onCaptiveDetected,
        _onCaptiveCleared = onCaptiveCleared,
        _onUntrustedWifiCandidate = onUntrustedWifiCandidate,
        _debounceDuration = debounceDuration,
        _maxHandoverPerMinute = maxHandoverPerMinute,
        _enableCellularAutoTcp = enableCellularAutoTcp;

  final Stream<List<ConnectivityResult>> _connectivityStream;
  final Stream<PhysicalNetworkChange>? _physicalNetworkStream;
  final Future<bool> Function()? _physicalCaptiveCheck;
  final Future<PhysicalNetworkChange?> Function()? _physicalStateProvider;
  final NetworkProbeService _probeService;
  final NetworkProfileMemory? _networkMemory;
  NetworkHandoverHandler? _onHandover;
  VoidCallback? _onNetworkLost;
  VoidCallback? _onNetworkRestored;
  ValueChanged<NetworkSnapshot>? _onCaptiveDetected;
  VoidCallback? _onCaptiveCleared;
  ValueChanged<NetworkSnapshot>? _onUntrustedWifiCandidate;
  final Duration _debounceDuration;
  final int _maxHandoverPerMinute;
  final bool _enableCellularAutoTcp;

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  StreamSubscription<PhysicalNetworkChange>? _physicalSubscription;
  Timer? _debounceTimer;
  NetworkSnapshot? _lastSnapshot;
  final List<DateTime> _recentHandoverTimestamps = <DateTime>[];

  bool _isTunnelConnected = false;
  bool _captiveMonitorActive = false;
  bool _watchWhenDisconnected = false;
  bool _wasNetworkLost = false;
  bool _nativeMonitorActive = false;
  bool _isKillSwitchSession = false;
  String? _lastPhysicalKey;
  String? _keyBeforeLoss;
  ProtocolType? _currentProtocol;
  ServerNode? _currentNode;
  List<ProtocolType> _availableProtocols = const <ProtocolType>[];
  List<ServerNode> _availableCandidates = const <ServerNode>[];
  int _generation = 0;

  /// Последний зафиксированный снимок сети.
  NetworkSnapshot? get lastSnapshot => _lastSnapshot;

  /// Активен ли мониторинг.
  bool get isWatching => _subscription != null;

  /// Жив ли сейчас нативный монитор физических сетей (`NOT_VPN`).
  bool get hasPhysicalEventSource => _nativeMonitorActive;

  /// Задаёт обработчик сетевого хэндовера.
  void bindHandoverHandler(NetworkHandoverHandler handler) {
    _onHandover = handler;
  }

  /// Привязывает колбэки потери/восстановления сети и Captive Portal.
  void bindLifecycleCallbacks({
    VoidCallback? onNetworkLost,
    VoidCallback? onNetworkRestored,
    ValueChanged<NetworkSnapshot>? onCaptiveDetected,
    VoidCallback? onCaptiveCleared,
    ValueChanged<NetworkSnapshot>? onUntrustedWifiCandidate,
  }) {
    _onNetworkLost = onNetworkLost;
    _onNetworkRestored = onNetworkRestored;
    _onCaptiveDetected = onCaptiveDetected;
    _onCaptiveCleared = onCaptiveCleared;
    _onUntrustedWifiCandidate = onUntrustedWifiCandidate;
  }

  /// Включает/отключает фоновое отслеживание выхода с Captive Portal,
  /// даже когда VPN временно поставлен на паузу.
  void setCaptiveMonitorActive(bool active) {
    _captiveMonitorActive = active;
    if (!active && !_isTunnelConnected && !_watchWhenDisconnected) {
      _generation++;
      _debounceTimer?.cancel();
      _debounceTimer = null;
    }
  }

  /// Включает/отключает наблюдение за сменой Wi-Fi при выключенном туннеле
  /// (для автоподключения в недоверенных сетях).
  void setWatchWhenDisconnected(bool enabled) {
    _watchWhenDisconnected = enabled;
    if (!enabled && !_isTunnelConnected && !_captiveMonitorActive) {
      _generation++;
      _debounceTimer?.cancel();
      _debounceTimer = null;
    }
  }

  /// Запускает отслеживание изменений сети (без блокировки старта).
  void start() {
    stop();
    _subscription = _connectivityStream.listen(_onConnectivityChanged);
    _startPhysicalSubscription();
    unawaited(_seedSnapshot());
  }

  Future<void> _seedSnapshot() async {
    final gen = _generation;
    try {
      final snapshot = await _probeService.probeCurrentNetwork();
      if (gen != _generation || _lastSnapshot != null) return;
      _lastSnapshot = snapshot;
    } catch (_) {}
  }

  /// Останавливает отслеживание.
  void stop() {
    _generation++;
    _subscription?.cancel();
    _subscription = null;
    _physicalSubscription?.cancel();
    _physicalSubscription = null;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _wasNetworkLost = false;
    _lastPhysicalKey = null;
    _keyBeforeLoss = null;
    _nativeMonitorActive = false;
    _isKillSwitchSession = false;
  }

  /// Обновляет текущее состояние туннеля для принятия решений о хэндовере.
  void updateTunnelState({
    required bool isConnected,
    ProtocolType? currentProtocol,
    ServerNode? currentNode,
    List<ProtocolType> availableProtocols = const <ProtocolType>[],
    List<ServerNode> availableCandidates = const <ServerNode>[],
    bool isKillSwitchSession = false,
  }) {
    final becameConnected = isConnected && !_isTunnelConnected;
    final becameDisconnected = !isConnected && _isTunnelConnected;
    _isKillSwitchSession = isKillSwitchSession;
    _isTunnelConnected = isConnected;
    _currentProtocol = currentProtocol;
    _currentNode = currentNode;
    _availableProtocols = availableProtocols;
    _availableCandidates = availableCandidates;
    if (becameConnected && _lastSnapshot == null) {
      unawaited(_seedSnapshot());
    } else if (becameDisconnected) {
      // Туннель исчез, пока шёл зонд сети: результат уже не должен вызывать
      // хэндовер или колбэки потери для завершившейся сессии.
      _generation++;
      _debounceTimer?.cancel();
      _debounceTimer = null;
      _wasNetworkLost = false;
    }
  }

  void _onConnectivityChanged(List<ConnectivityResult> results) {
    // Физический источник моста имеет приоритет только при реально работающем
    // мониторе (`NOT_VPN` регистрируется при поднятом ядре) или на активной сессии.
    if (hasPhysicalEventSource &&
        (_isTunnelConnected || _isKillSwitchSession)) {
      // На Android с живым мостом `connectivity_plus` смотрит на дефолтную сеть
      // (VPN) и присылает ложные `vpn`/`none` при переключении сетей — её сигналы
      // потери и таймеры не используем.
      return;
    }
    final nonNone = results.where((r) => r != ConnectivityResult.none);
    final isVpnOnly =
        nonNone.isNotEmpty && nonNone.every((r) => r == ConnectivityResult.vpn);
    if (isVpnOnly && (_isTunnelConnected || _isKillSwitchSession)) {
      // На Windows/Linux `connectivity_plus` может присылать только свой
      // адаптер `vpn` без физического NIC: это не новая сеть `net:other`
      // и не повод менять MTU 1500 → 1420 с перезапуском `sing-box.exe`.
      return;
    }
    final lostNow =
        results.isEmpty || results.every((r) => r == ConnectivityResult.none);
    if (_isTunnelConnected && lostNow && !_wasNetworkLost) {
      _wasNetworkLost = true;
      _onNetworkLost?.call();
    } else if (_isTunnelConnected && !lostNow && _wasNetworkLost) {
      _wasNetworkLost = false;
      _onNetworkRestored?.call();
    }
    if (!_isTunnelConnected &&
        !_captiveMonitorActive &&
        !_watchWhenDisconnected) {
      _generation++;
      _debounceTimer?.cancel();
      _debounceTimer = null;
      return;
    }
    // Новое событие сети отменяет и незавершённый зонд предыдущего: его
    // устаревший результат не должен перетереть свежий снимок и вызвать
    // лишний хэндовер при флаппинге Wi-Fi ↔ сотовая.
    _generation++;
    _debounceTimer?.cancel();
    // Пауза дебаунса: при выходе из дома Wi-Fi кратковременно мигает
    _debounceTimer = Timer(_debounceDuration, _processNetworkChange);
  }

  Future<void> _processNetworkChange() async {
    if (!_isTunnelConnected &&
        !_captiveMonitorActive &&
        !_watchWhenDisconnected) {
      return;
    }
    final gen = _generation;
    final NetworkSnapshot snapshot;
    try {
      snapshot = await _probeService.probeCurrentNetwork(checkCaptive: true);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[NetworkChangeWatcher] probe failed: ${error.runtimeType}');
      }
      return;
    }
    if (gen != _generation) return;
    if (!_isTunnelConnected &&
        !_captiveMonitorActive &&
        !_watchWhenDisconnected) {
      return;
    }
    final previous = _lastSnapshot;
    _lastSnapshot = snapshot;

    if (snapshot.kind == NetworkKind.none) {
      if (!_wasNetworkLost) {
        _wasNetworkLost = true;
        if (_isTunnelConnected) {
          _onNetworkLost?.call();
        }
      }
      return;
    }

    final recoveredFromLoss =
        _wasNetworkLost || previous?.kind == NetworkKind.none;
    if (recoveredFromLoss) {
      _wasNetworkLost = false;
      if (_isTunnelConnected) {
        _onNetworkRestored?.call();
      }
    }

    if (_isTunnelConnected || _captiveMonitorActive) {
      if (snapshot.isCaptivePortal) {
        _onCaptiveDetected?.call(snapshot);
      } else if (previous?.isCaptivePortal == true) {
        _onCaptiveCleared?.call();
      }
    }

    if (!recoveredFromLoss &&
        previous != null &&
        previous.fingerprint == snapshot.fingerprint) {
      return; // Физическая сеть не изменилась
    }

    if (!_isTunnelConnected) {
      if (_watchWhenDisconnected &&
          snapshot.kind == NetworkKind.wifi &&
          !snapshot.isCaptivePortal) {
        _onUntrustedWifiCandidate?.call(snapshot);
      }
      return;
    }

    return _dispatchHandover(snapshot, generation: gen);
  }

  Future<void> _dispatchHandover(
    NetworkSnapshot snapshot, {
    required int generation,
  }) async {
    ProtocolType? targetProtocol;
    final currentProtocol = _currentProtocol;
    final autoProtocols = [
      for (final protocol in _availableProtocols)
        if (protocol.isAutoSelectable) protocol,
    ];
    final autoCandidates = [
      for (final node in _availableCandidates)
        if (node.isAutoSelectable) node,
    ];
    final memory = _networkMemory;
    if (currentProtocol != null && !currentProtocol.isAutoSelectable) {
      // Ручной модуль не подменяем сетевым хэндовером.
      targetProtocol = null;
    } else if (memory != null && autoProtocols.isNotEmpty) {
      targetProtocol = await memory.selectBestProtocol(
        autoProtocols,
        channelNodes: autoCandidates,
        fingerprint: snapshot.fingerprint,
        snapshot: snapshot,
      );
      if (generation != _generation || !_isTunnelConnected) return;
    } else if (_enableCellularAutoTcp &&
        snapshot.kind.isCellular &&
        (_currentNode?.isUdpOnly ?? false)) {
      targetProtocol = _tcpProtocols.firstOrNull;
    }

    if (generation != _generation || !_isTunnelConnected) return;
    if (!_checkFlapGuard()) return;
    _recentHandoverTimestamps.add(DateTime.now());
    try {
      await _onHandover?.call(
        snapshot,
        targetProtocol:
            targetProtocol != _currentProtocol ? targetProtocol : null,
        suggestedMtu: snapshot.suggestedMtu,
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[NetworkChangeWatcher] handover failed: ${error.runtimeType}',
        );
      }
    }
  }

  Set<ProtocolType> get _tcpProtocols {
    final supported = <ProtocolType>{
      for (final node in _availableCandidates)
        if (node.supportsTcp && node.isAutoSelectable) node.protocol,
    };
    return {
      for (final protocol in _availableProtocols)
        if (protocol.isAutoSelectable && supported.contains(protocol)) protocol,
    };
  }

  bool _checkFlapGuard() {
    final now = DateTime.now();
    _recentHandoverTimestamps.removeWhere(
      (ts) => now.difference(ts).inSeconds > 60,
    );
    return _recentHandoverTimestamps.length < _maxHandoverPerMinute;
  }

  /// Освобождает ресурсы.
  void dispose() {
    stop();
  }
}
