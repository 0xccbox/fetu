/// Координатор состояния туннеля: переходы статусов, верификация трафика,
/// замер задержки и персистентность сессии.
///
/// Выделен из [VpnConnectionService] (AGENTS.md №1): сервис владеет узлами и
/// операциями, этот класс — только состоянием и его сопровождением.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/diagnostics_constants.dart';
import '../../../core/platform/vpn_method_channel.dart';
import '../../diagnostics/services/real_delay_probe.dart';
import '../models/connection_state.dart';
import 'connection_native_events.dart';
import 'latency_sampler.dart';
import 'tunnel_connectivity_verifier.dart';
import 'tunnel_session_memory.dart';

/// Снимок активной сессии для сохранения (null — сохранять нечего).
typedef SessionSnapshotProvider = TunnelSessionRecord? Function();

/// Применяет восстановленную сессию к владельцу узлов (сервису подключения).
typedef SessionRestorer = void Function(TunnelSessionRecord record);

/// Обратный вызов применения отложенных изменений правил.
typedef RulesFlushCallback = Future<void> Function();

/// Владеет состоянием подключения и сопровождением активной сессии.
class TunnelStatusCoordinator {
  /// Создаёт координатор.
  ///
  /// [connectivityVerifier] — зонд реального трафика до показа «Подключено»;
  /// [sessionMemory] — персистентность сессии для рестарта приложения;
  /// [snapshotProvider]/[sessionRestorer]/[onRulesFlush] — коллбэки сервиса.
  TunnelStatusCoordinator({
    TunnelConnectivityVerifier? connectivityVerifier,
    TunnelSessionMemory? sessionMemory,
    LatencyProbe? latencyProbe,
    Duration? latencyFirstDelay,
    Duration? latencyInterval,
    required SessionSnapshotProvider snapshotProvider,
    required SessionRestorer sessionRestorer,
    required RulesFlushCallback onRulesFlush,
  })  : _connectivityVerifier = connectivityVerifier,
        _sessionMemory = sessionMemory,
        _snapshotProvider = snapshotProvider,
        _sessionRestorer = sessionRestorer,
        _onRulesFlush = onRulesFlush {
    _latencySampler = LatencySampler(
      probe: latencyProbe ?? RealDelayProbe().probe,
      onSample: (ms) => _measuredLatency = ms,
      firstDelay:
          latencyFirstDelay ?? DiagnosticsConstants.latencyFirstProbeDelay,
      interval: latencyInterval ?? DiagnosticsConstants.latencySampleInterval,
    );
  }

  final _stateController = StreamController<ConnectionState>.broadcast();
  final _coreErrorController = StreamController<String>.broadcast();

  final TunnelConnectivityVerifier? _connectivityVerifier;
  final TunnelSessionMemory? _sessionMemory;
  final SessionSnapshotProvider _snapshotProvider;
  final SessionRestorer _sessionRestorer;
  final RulesFlushCallback _onRulesFlush;

  late final LatencySampler _latencySampler;
  ConnectionState _current = ConnectionState.disconnected;
  DateTime? _connectionStart;
  int? _measuredLatency;
  bool _pendingRulesFlush = false;

  /// Поток изменений состояния подключения.
  Stream<ConnectionState> get stateStream => _stateController.stream;

  /// Поток ошибок ядра (для детекции DPI/сбоев в failover).
  Stream<String> get coreErrorStream => _coreErrorController.stream;

  /// Текущее состояние подключения.
  ConnectionState get current => _current;

  /// Последний замер задержки через туннель, мс.
  int? get measuredLatency => _measuredLatency;

  /// Длительность активной сессии в секундах (0 — туннеля нет).
  int get connectionDurationSeconds => _connectionStart == null
      ? 0
      : DateTime.now().difference(_connectionStart!).inSeconds;

  /// Обновляет интервал фоновых замеров задержки.
  void updateLatencyInterval(Duration interval) =>
      _latencySampler.updateInterval(interval);

  /// Публичное изменение состояния (для операций сервиса).
  void set(ConnectionState next) {
    if (_current == next) return;
    _current = next;
    if (!_stateController.isClosed) _stateController.add(next);
  }

  /// Обрабатывает статус нативного слоя.
  void handleNativeState(ConnectionState nextState) {
    if (nextState == ConnectionState.connected) {
      if (_current == ConnectionState.connecting &&
          _connectivityVerifier != null) {
        // Натив поднял TUN, но трафик ещё не подтверждён: держим «Подключение…»,
        // пока зонд не пройдёт — защита от «Защищено», когда канала нет.
        unawaited(_verifyAndExposeConnected());
        return;
      }
      _onTunnelConnected();
      return;
    }
    set(nextState);
    if (nextState == ConnectionState.disconnected ||
        nextState == ConnectionState.error) {
      _latencySampler.stop();
      _measuredLatency = null;
      if (nextState == ConnectionState.disconnected) {
        _connectionStart = null;
        _pendingRulesFlush = false;
        unawaited(_sessionMemory?.clear());
      }
    }
  }

  /// Обрабатывает ошибку нативного слоя.
  void handleNativeError(String error) {
    if (kDebugMode) debugPrint('[TunnelStatus] Native error received');
    if (!_coreErrorController.isClosed) _coreErrorController.add(error);
    set(ConnectionState.error);
  }

  /// Завершает подключение мок-режима (без нативного ядра, верификации
  /// и замеров задержки: сэмплер запускает реальные таймеры).
  void completeMockConnected() {
    set(ConnectionState.connected);
    _connectionStart = DateTime.now();
    _flushPendingRules();
  }

  /// Синхронизирует состояние при старте сервиса.
  ///
  /// Сначала восстанавливает узел (по живому VPN), потом публикует статус:
  /// слушатели stateStream увидят уже актуальный currentNode.
  Future<void> syncInitialState(VpnMethodChannel channel) async {
    try {
      final status = await channel.getStatus();
      final restored =
          status == NativeVpnStatus.connected && await _restoreSession();
      set(ConnectionNativeEvents.mapNativeStatus(status));
      if (restored) {
        _connectionStart = DateTime.now();
        _latencySampler.start();
      }
    } catch (_) {
      if (kDebugMode) debugPrint('[TunnelStatus] Initial state sync skipped');
    }
  }

  /// Освобождает ресурсы.
  void dispose() {
    _latencySampler.stop();
    _stateController.close();
    _coreErrorController.close();
  }

  /// Переводит туннель в «connected» и запускает сопровождение сессии.
  void _onTunnelConnected() {
    set(ConnectionState.connected);
    _connectionStart = DateTime.now();
    _latencySampler.start();
    unawaited(_persistSession());
    _flushPendingRules();
  }

  /// Проверяет, что через туннель реально идёт трафик, до показа «Подключено».
  Future<void> _verifyAndExposeConnected() async {
    final verifier = _connectivityVerifier;
    if (verifier == null) {
      _onTunnelConnected();
      return;
    }
    final verified = await verifier.verify();
    // За время проверки состояние могло измениться (disconnect/failover).
    if (_current != ConnectionState.connecting) return;
    if (verified) {
      _onTunnelConnected();
      return;
    }
    // Туннель поднят, но интернета через него нет — честная ошибка, а не
    // «Защищено». Ядро живо: failover может сменить канал через reload.
    if (!_coreErrorController.isClosed) {
      _coreErrorController.add('traffic_verification_failed');
    }
    set(ConnectionState.error);
  }

  /// Сохраняет активную сессию для восстановления после рестарта приложения.
  Future<void> _persistSession() async {
    final memory = _sessionMemory;
    if (memory == null) return;
    final record = _snapshotProvider();
    if (record == null) return;
    await memory.save(record);
  }

  /// Восстанавливает сессию из персистентности; true — удалось.
  Future<bool> _restoreSession() async {
    final memory = _sessionMemory;
    if (memory == null) return false;
    final record = await memory.load();
    if (record == null) return false;
    _sessionRestorer(record);
    return true;
  }

  /// Применяет отложенные изменения правил после подключения.
  void _flushPendingRules() {
    if (!_pendingRulesFlush) return;
    _pendingRulesFlush = false;
    unawaited(_onRulesFlush());
  }

  /// Помечает, что правила изменились во время установления туннеля.
  void deferRulesFlush() => _pendingRulesFlush = true;
}
