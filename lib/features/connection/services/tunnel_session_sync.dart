/// Синхронизация состояния и времени сессии с нативным VPN-сервисом.
///
/// Восстанавливает активный узел, удержание Kill Switch и фактическое время
/// работы туннеля при холодном старте UI и при возврате из фона (AGENTS.md, #1).
library;

import 'package:flutter/foundation.dart';

import '../../../core/platform/vpn_method_channel.dart';
import '../models/connection_state.dart';
import 'connection_native_events.dart';
import 'tunnel_session_memory.dart';

/// Синхронизирует живой нативный туннель с [TunnelStatusCoordinator].
class TunnelSessionSync {
  /// Создаёт координатор синхронизации.
  TunnelSessionSync({
    required int Function() stateGeneration,
    required ConnectionState Function() currentState,
    required TunnelSessionRecord? Function() snapshotProvider,
    required Future<bool> Function() restoreSession,
    void Function(String?)? restoreCore,
    required void Function(ConnectionState next) setState,
    required void Function(ConnectionState next) handleNativeState,
    required void Function() engageKillSwitch,
    required void Function({bool startSampler}) startLatencySession,
    required void Function(NativeVpnMetrics metrics) applyNativeMetrics,
  })  : _stateGeneration = stateGeneration,
        _currentState = currentState,
        _snapshotProvider = snapshotProvider,
        _restoreSession = restoreSession,
        _restoreCore = restoreCore,
        _setState = setState,
        _handleNativeState = handleNativeState,
        _engageKillSwitch = engageKillSwitch,
        _startLatencySession = startLatencySession,
        _applyNativeMetrics = applyNativeMetrics;

  final int Function() _stateGeneration;
  final ConnectionState Function() _currentState;
  final TunnelSessionRecord? Function() _snapshotProvider;
  final Future<bool> Function() _restoreSession;
  final void Function(String?)? _restoreCore;
  final void Function(ConnectionState next) _setState;
  final void Function(ConnectionState next) _handleNativeState;
  final void Function() _engageKillSwitch;
  final void Function({bool startSampler}) _startLatencySession;
  final void Function(NativeVpnMetrics metrics) _applyNativeMetrics;

  /// Синхронизирует состояние при запуске приложения (холодный старт UI).
  Future<void> syncInitialState(VpnMethodChannel channel) async {
    final startGen = _stateGeneration();
    try {
      final status = await channel.getStatus();
      if (_stateGeneration() != startGen ||
          _currentState() != ConnectionState.disconnected ||
          !await _syncCore(channel, status, startGen)) {
        final current = _currentState();
        if (current == ConnectionState.connected ||
            current == ConnectionState.connecting) {
          await syncWithNativeState(channel);
        }
        return;
      }
      if (status == NativeVpnStatus.error) {
        await _tryRestoreKillSwitchHold(channel, startGen);
        return;
      }
      if (status == NativeVpnStatus.disconnected) return;
      final restored = (status == NativeVpnStatus.connected ||
              status == NativeVpnStatus.connecting) &&
          await _restoreSession();
      final metrics = status == NativeVpnStatus.connected
          ? await _fetchMetricsSafe(channel)
          : null;
      if (_stateGeneration() != startGen ||
          _currentState() != ConnectionState.disconnected) {
        return;
      }
      _setState(ConnectionNativeEvents.mapNativeStatus(status));
      if (status == NativeVpnStatus.connected) {
        if (metrics != null) _applyNativeMetrics(metrics);
        _startLatencySession(startSampler: restored);
      }
    } catch (_) {
      if (kDebugMode) debugPrint('[TunnelStatus] Initial state sync skipped');
    }
  }

  /// Повторно сверяет состояние с нативным сервисом (например, при возврате из фона).
  Future<bool> syncWithNativeState(VpnMethodChannel channel) async {
    final startGen = _stateGeneration();
    try {
      final status = await channel.getStatus();
      if (!await _syncCore(channel, status, startGen)) return false;
      final mapped = ConnectionNativeEvents.mapNativeStatus(status);
      if (mapped == _currentState()) {
        if ((mapped == ConnectionState.connected ||
                mapped == ConnectionState.connecting) &&
            _snapshotProvider() == null) {
          final restored = await _restoreSession();
          final metrics = mapped == ConnectionState.connected
              ? await _fetchMetricsSafe(channel)
              : null;
          if (_stateGeneration() == startGen &&
              mapped == ConnectionState.connected) {
            if (metrics != null) _applyNativeMetrics(metrics);
            _startLatencySession(startSampler: restored);
          }
          return restored;
        }
        if (mapped == ConnectionState.connected) {
          final metrics = await _fetchMetricsSafe(channel);
          if (metrics != null &&
              _stateGeneration() == startGen &&
              _currentState() == ConnectionState.connected) {
            _applyNativeMetrics(metrics);
          }
        }
        return false;
      }
      if (mapped == ConnectionState.error &&
          _currentState() == ConnectionState.disconnected) {
        return _tryRestoreKillSwitchHold(channel, startGen);
      }
      if (mapped == ConnectionState.connected ||
          mapped == ConnectionState.connecting) {
        if (_snapshotProvider() == null) {
          await _restoreSession();
          if (_stateGeneration() != startGen) return false;
        }
      }
      final metrics = mapped == ConnectionState.connected
          ? await _fetchMetricsSafe(channel)
          : null;
      if (_stateGeneration() != startGen) return false;
      _handleNativeState(mapped);
      if (mapped == ConnectionState.connected && metrics != null) {
        _applyNativeMetrics(metrics);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _syncCore(
    VpnMethodChannel channel,
    NativeVpnStatus status,
    int generation,
  ) async {
    if (_stateGeneration() != generation) return false;
    final restore = _restoreCore;
    if (restore != null &&
        (status == NativeVpnStatus.connecting ||
            status == NativeVpnStatus.connected ||
            status == NativeVpnStatus.error)) {
      final core = await channel.getActiveTunnelCore();
      if (_stateGeneration() != generation) return false;
      restore(core);
    }
    return true;
  }

  Future<bool> _tryRestoreKillSwitchHold(
    VpnMethodChannel channel,
    int startGen,
  ) async {
    final lastError = await channel.getLastError();
    if (_stateGeneration() != startGen ||
        _currentState() != ConnectionState.disconnected ||
        lastError != 'kill_switch_active') {
      return false;
    }
    _engageKillSwitch();
    return true;
  }

  Future<NativeVpnMetrics?> _fetchMetricsSafe(VpnMethodChannel channel) async {
    try {
      return await channel.getMetrics();
    } catch (_) {
      return null;
    }
  }
}
