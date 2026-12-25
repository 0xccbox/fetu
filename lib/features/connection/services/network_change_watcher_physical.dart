part of 'network_change_watcher.dart';

extension NetworkChangeWatcherPhysical on NetworkChangeWatcher {
  void _startPhysicalSubscription() {
    final stream = _physicalNetworkStream;
    if (stream == null) return;
    _physicalSubscription = stream.listen(
      _onPhysicalNetworkChanged,
      onError: (_) {},
    );
    unawaited(_syncPhysicalMonitorState());
  }

  Future<void> _syncPhysicalMonitorState() async {
    final provider = _physicalStateProvider;
    if (provider == null) return;
    try {
      final snapshot = await provider();
      if (snapshot != null && snapshot.isMonitorState) {
        _nativeMonitorActive = snapshot.monitorActive == true;
      }
    } catch (_) {}
  }

  void _onPhysicalNetworkChanged(PhysicalNetworkChange event) {
    if (event.isMonitorState) {
      _nativeMonitorActive = event.monitorActive == true;
      return;
    }
    // Получили живое событие от моста — нативный источник точно жив.
    _nativeMonitorActive = true;
    // Потеря или возврат сети обрабатывается всегда, когда сервис держит туннель
    // (включая режим удержания Kill Switch при `error`).
    final sessionAlive = _isTunnelConnected || _isKillSwitchSession;
    if (event.action == PhysicalNetworkAction.lost) {
      _generation++;
      _debounceTimer?.cancel();
      _debounceTimer = null;
      _keyBeforeLoss ??= _lastPhysicalKey;
      if (sessionAlive && !_wasNetworkLost) {
        _wasNetworkLost = true;
        _onNetworkLost?.call();
      }
      _lastSnapshot = NetworkSnapshot.disconnected();
      return;
    }

    final isSamePhysicalNetwork =
        _lastPhysicalKey != null && _lastPhysicalKey == event.networkKey;
    _lastPhysicalKey = event.networkKey;
    if (event.action == PhysicalNetworkAction.initial) {
      // Первичный снимок текущей сети: запоминаем её ключ, чтобы возврат из
      // авиарежима на ту же сеть не считался сменой пути и не перезагружал правила.
      return;
    }
    final becameRestored = _wasNetworkLost;
    final beforeLoss = _keyBeforeLoss;
    _keyBeforeLoss = null;
    if (becameRestored) {
      _wasNetworkLost = false;
      if (sessionAlive) _onNetworkRestored?.call();
    }
    if (!_isTunnelConnected &&
        !_captiveMonitorActive &&
        !_watchWhenDisconnected) {
      return;
    }
    if (!becameRestored && isSamePhysicalNetwork) {
      // Повторное событие о той же самой физической сети: не запускаем лишний
      // хэндовер или перезагрузку правил.
      return;
    }
    if (becameRestored &&
        beforeLoss != null &&
        beforeLoss.isNotEmpty &&
        beforeLoss == event.networkKey) {
      // Вернулась та же физическая сеть (выход из авиарежима, Wi-Fi переподключился):
      // ядро уже сделало resetNetwork, монитор здоровья снят с паузы и проверил канал.
      return;
    }

    // Смена физического пути (например Wi-Fi → LTE): строим снимок из точного
    // нативного типа сети — без `connectivity_plus` (видит VPN) и без HTTP-зондов
    // внутри туннеля.
    _generation++;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(
      Duration(
        milliseconds:
            becameRestored ? 600 : (_debounceDuration.inMilliseconds ~/ 2),
      ),
      () => _processPhysicalEventSnapshot(event),
    );
  }

  Future<void> _processPhysicalEventSnapshot(
    PhysicalNetworkChange event,
  ) async {
    if (!_isTunnelConnected &&
        !_captiveMonitorActive &&
        !_watchWhenDisconnected) {
      return;
    }
    final gen = _generation;
    final kind = NetworkKind.fromName(event.kind);
    if (kind == NetworkKind.none) return;
    var captive = false;
    final captiveCheck = _physicalCaptiveCheck;
    if (captiveCheck != null) {
      try {
        captive =
            await captiveCheck().timeout(const Duration(milliseconds: 800));
      } catch (_) {}
    }
    if (gen != _generation) return;

    final previous = _lastSnapshot;
    final suggestedMtu = switch (kind) {
      NetworkKind.cellular => 1360,
      NetworkKind.ethernet => 1500,
      NetworkKind.other => 1420,
      NetworkKind.wifi => 1500,
      NetworkKind.none => 1500,
    };
    final snapshot = NetworkSnapshot(
      kind: kind,
      fingerprint: 'phys:${event.networkKey}',
      isMetered: kind.isCellular,
      isCaptivePortal: captive,
      suggestedMtu: suggestedMtu,
      timestamp: DateTime.now(),
    );
    _lastSnapshot = snapshot;

    if (_isTunnelConnected || _captiveMonitorActive) {
      if (captive) {
        _onCaptiveDetected?.call(snapshot);
      } else if (previous?.isCaptivePortal == true) {
        _onCaptiveCleared?.call();
      }
    }

    if (!_isTunnelConnected) {
      if (_watchWhenDisconnected && kind == NetworkKind.wifi && !captive) {
        _onUntrustedWifiCandidate?.call(snapshot);
      }
      return;
    }
    if (!_checkFlapGuard()) return;
    _recentHandoverTimestamps.add(DateTime.now());
    try {
      await _onHandover?.call(
        snapshot,
        targetProtocol: null,
        suggestedMtu: suggestedMtu,
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[NetworkChangeWatcher] physical handover failed: ${error.runtimeType}',
        );
      }
    }
  }
}
