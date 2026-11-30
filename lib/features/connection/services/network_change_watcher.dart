/// Наблюдатель за сменой сети с защитой от флаппинга и умным хэндовером.
///
/// Отслеживает события Wi-Fi ↔ Сотовая связь, выдерживает паузу стабилизации (debounce),
/// предотвращает перегрузку туннеля (flap guard) и определяет оптимальные параметры
/// (протокол, MTU, интервал замеров) для нового физического интерфейса.
library;

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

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
    Duration debounceDuration = const Duration(milliseconds: 2500),
    int maxHandoverPerMinute = 3,
  })  : _connectivityStream =
            connectivityStream ?? Connectivity().onConnectivityChanged,
        _probeService = probeService ?? NetworkProbeService(),
        _networkMemory = networkMemory,
        _onHandover = onHandover,
        _debounceDuration = debounceDuration,
        _maxHandoverPerMinute = maxHandoverPerMinute;

  final Stream<List<ConnectivityResult>> _connectivityStream;
  final NetworkProbeService _probeService;
  final NetworkProfileMemory? _networkMemory;
  NetworkHandoverHandler? _onHandover;
  final Duration _debounceDuration;
  final int _maxHandoverPerMinute;

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _debounceTimer;
  NetworkSnapshot? _lastSnapshot;
  final List<DateTime> _recentHandoverTimestamps = <DateTime>[];

  bool _isTunnelConnected = false;
  ProtocolType? _currentProtocol;
  List<ProtocolType> _availableProtocols = const <ProtocolType>[];

  /// Последний зафиксированный снимок сети.
  NetworkSnapshot? get lastSnapshot => _lastSnapshot;

  /// Активен ли мониторинг.
  bool get isWatching => _subscription != null;

  /// Задаёт обработчик сетевого хэндовера.
  void bindHandoverHandler(NetworkHandoverHandler handler) {
    _onHandover = handler;
  }

  /// Запускает отслеживание изменений сети.
  void start() {
    stop();
    _subscription = _connectivityStream.listen(_onConnectivityChanged);
  }

  /// Останавливает отслеживание.
  void stop() {
    _subscription?.cancel();
    _subscription = null;
    _debounceTimer?.cancel();
    _debounceTimer = null;
  }

  /// Обновляет текущее состояние туннеля для принятия решений о хэндовере.
  void updateTunnelState({
    required bool isConnected,
    ProtocolType? currentProtocol,
    List<ProtocolType> availableProtocols = const <ProtocolType>[],
  }) {
    _isTunnelConnected = isConnected;
    _currentProtocol = currentProtocol;
    _availableProtocols = availableProtocols;
  }

  void _onConnectivityChanged(List<ConnectivityResult> results) {
    _debounceTimer?.cancel();
    // Пауза дебаунса: при выходе из дома Wi-Fi кратковременно мигает
    _debounceTimer = Timer(_debounceDuration, _processNetworkChange);
  }

  Future<void> _processNetworkChange() async {
    final snapshot = await _probeService.probeCurrentNetwork();
    final previous = _lastSnapshot;
    _lastSnapshot = snapshot;

    if (previous != null && previous.fingerprint == snapshot.fingerprint) {
      return; // Физическая сеть не изменилась
    }

    if (!_isTunnelConnected || snapshot.kind == NetworkKind.none) {
      return; // Туннель не активен или нет связи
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
      );
    } else if (snapshot.kind.isCellular &&
        _currentProtocol != null &&
        _currentProtocol!.isUdp) {
      // На сотовой связи при отсутствии статистики переключаемся с UDP на проверенный TCP-стелс
      final firstTcp = _availableProtocols.where((p) => p.isTcp).firstOrNull;
      if (firstTcp != null) {
        targetProtocol = firstTcp;
      }
    }

    _recentHandoverTimestamps.add(DateTime.now());
    await _onHandover?.call(
      snapshot,
      targetProtocol:
          targetProtocol != _currentProtocol ? targetProtocol : null,
      suggestedMtu: snapshot.suggestedMtu,
    );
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
