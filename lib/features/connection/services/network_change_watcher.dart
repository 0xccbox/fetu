/// Наблюдатель за сменой сети с защитой от флаппинга и умным хэндовером.
///
/// Отслеживает события Wi-Fi ↔ Сотовая связь, выдерживает паузу стабилизации (debounce),
/// предотвращает перегрузку туннеля (flap guard) и определяет оптимальные параметры
/// (протокол, MTU, интервал замеров) для нового физического интерфейса.
library;

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../connection/models/server_node.dart';
import '../../servers/services/network_probe_service.dart';
import '../../servers/services/network_profile_memory.dart';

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
  })  : _connectivityStream =
            connectivityStream ?? Connectivity().onConnectivityChanged,
        _probeService = probeService ?? NetworkProbeService(),
        _networkMemory = networkMemory,
        _onHandover = onHandover,
        _onNetworkLost = onNetworkLost,
        _onNetworkRestored = onNetworkRestored,
        _onCaptiveDetected = onCaptiveDetected,
        _onCaptiveCleared = onCaptiveCleared,
        _onUntrustedWifiCandidate = onUntrustedWifiCandidate,
        _debounceDuration = debounceDuration,
        _maxHandoverPerMinute = maxHandoverPerMinute;

  final Stream<List<ConnectivityResult>> _connectivityStream;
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

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _debounceTimer;
  NetworkSnapshot? _lastSnapshot;
  final List<DateTime> _recentHandoverTimestamps = <DateTime>[];

  bool _isTunnelConnected = false;
  bool _captiveMonitorActive = false;
  bool _watchWhenDisconnected = false;
  bool _wasNetworkLost = false;
  ProtocolType? _currentProtocol;
  List<ProtocolType> _availableProtocols = const <ProtocolType>[];
  int _generation = 0;

  /// Последний зафиксированный снимок сети.
  NetworkSnapshot? get lastSnapshot => _lastSnapshot;

  /// Активен ли мониторинг.
  bool get isWatching => _subscription != null;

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
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _wasNetworkLost = false;
  }

  /// Обновляет текущее состояние туннеля для принятия решений о хэндовере.
  void updateTunnelState({
    required bool isConnected,
    ProtocolType? currentProtocol,
    List<ProtocolType> availableProtocols = const <ProtocolType>[],
  }) {
    final becameConnected = isConnected && !_isTunnelConnected;
    final becameDisconnected = !isConnected && _isTunnelConnected;
    _isTunnelConnected = isConnected;
    _currentProtocol = currentProtocol;
    _availableProtocols = availableProtocols;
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
    final lostNow =
        results.isEmpty || results.every((r) => r == ConnectivityResult.none);
    if (_isTunnelConnected && lostNow && !_wasNetworkLost) {
      _wasNetworkLost = true;
      _onNetworkLost?.call();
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

    if (!_checkFlapGuard()) {
      return; // Превышен лимит переключений в минуту (защита от флаппинга)
    }

    ProtocolType? targetProtocol;
    final memory = _networkMemory;
    if (memory != null && _availableProtocols.isNotEmpty) {
      targetProtocol = await memory.selectBestProtocol(
        _availableProtocols,
        fingerprint: snapshot.fingerprint,
        snapshot: snapshot,
      );
      if (gen != _generation || !_isTunnelConnected) return;
    } else if (snapshot.kind.isCellular &&
        _currentProtocol != null &&
        _currentProtocol!.isUdp) {
      // На сотовой связи при отсутствии статистики переключаемся с UDP на проверенный TCP-стелс
      final firstTcp = _availableProtocols.where((p) => p.isTcp).firstOrNull;
      if (firstTcp != null) {
        targetProtocol = firstTcp;
      }
    }

    if (gen != _generation || !_isTunnelConnected) return;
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
