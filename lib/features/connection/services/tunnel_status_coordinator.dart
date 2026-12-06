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
  bool _preserveErrorOnDisconnect = false;
  bool _recoveryVerificationPending = false;
  bool _isSmartSession = false;
  bool _isKillSwitchHold = false;
  String? _smartReason;
  int _verificationGeneration = 0;
  int _stateGeneration = 0;

  /// Поток изменений состояния подключения.
  Stream<ConnectionState> get stateStream => _stateController.stream;

  /// Поток ошибок ядра (для детекции DPI/сбоев в failover).
  Stream<String> get coreErrorStream => _coreErrorController.stream;

  /// Текущее состояние подключения.
  ConnectionState get current => _current;

  /// Последний замер задержки через туннель, мс.
  int? get measuredLatency => _measuredLatency;

  /// Запущена ли активная сессия через «Умный выбор сервера».
  bool get isSmartSession => _isSmartSession;

  /// Удерживается ли сейчас блокировка Kill Switch вместо обычного статуса.
  bool get isKillSwitchHold => _isKillSwitchHold;

  /// Причина выбора сервера в активной умной сессии (если передана провайдером).
  String? get smartReason => _smartReason;

  /// Фиксирует метаданные умного выбора для текущей сессии.
  void setSmartSession({required bool isSmart, String? reason}) {
    _isSmartSession = isSmart;
    _smartReason = isSmart ? reason : null;
  }

  /// Длительность активной сессии в секундах (0 — туннеля нет).
  int get connectionDurationSeconds => _connectionStart == null
      ? 0
      : DateTime.now().difference(_connectionStart!).inSeconds;

  /// Обновляет интервал фоновых замеров задержки.
  void updateLatencyInterval(Duration interval) =>
      _latencySampler.updateInterval(interval);

  /// Настроен ли зонд реального трафика.
  bool get hasConnectivityVerifier => _connectivityVerifier != null;

  /// Публичное изменение состояния (для операций сервиса).
  void set(ConnectionState next) {
    _stateGeneration++;
    final isConnectingOrConnected =
        next == ConnectionState.connecting || next == ConnectionState.connected;
    final isDisconnected = next == ConnectionState.disconnected;
    if (isConnectingOrConnected) _preserveErrorOnDisconnect = false;
    if (isConnectingOrConnected || isDisconnected) _isKillSwitchHold = false;
    if (next == ConnectionState.connecting || isDisconnected) {
      _verificationGeneration++;
    }
    if (next != ConnectionState.connecting) {
      _recoveryVerificationPending = false;
    }
    if (_current == next) return;
    _current = next;
    if (!_stateController.isClosed) _stateController.add(next);
  }

  /// Помечает переход из `error` в `connecting` для ручной проверки трафика
  /// после live-reload, блокируя преждевременное `connected` от натива.
  void beginRecovery() {
    _recoveryVerificationPending = true;
    set(ConnectionState.connecting);
    _recoveryVerificationPending = true;
  }

  /// Завершает восстановление после reload: сбрасывает флаг и даёт статус.
  bool get isRecoveryPending => _recoveryVerificationPending;

  /// Отменяет незавершённое восстановление и возвращает статус `error`.
  void cancelRecovery() {
    _recoveryVerificationPending = false;
    set(ConnectionState.error);
  }

  /// Обрабатывает статус нативного слоя.
  void handleNativeState(ConnectionState nextState) {
    if (_preserveErrorOnDisconnect) {
      if (nextState == ConnectionState.disconnecting) return;
      if (nextState == ConnectionState.disconnected) {
        _preserveErrorOnDisconnect = false;
        return;
      }
      _preserveErrorOnDisconnect = false;
    }
    if (nextState == ConnectionState.connected) {
      if (_recoveryVerificationPending) {
        // Восстановление из error само запустит зонд трафика после reloadConfig.
        return;
      }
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
      final disconnected = nextState == ConnectionState.disconnected;
      _clearTelemetry(clearStart: disconnected);
      if (disconnected) {
        _isSmartSession = false;
        _smartReason = null;
        unawaited(_sessionMemory?.clear());
      }
    }
  }

  /// Обрабатывает ошибку нативного слоя.
  ///
  /// Санитизированные предупреждения ядра (`core_warn:...`) передаются в
  /// failover-монитор без сброса статуса «Подключено», чтобы сработал Zero-Drop
  /// failover; фатальные коды и `kill_switch_active` переводят статус в `error`.
  void handleNativeError(String error) {
    if (error.startsWith('core_warn:')) {
      _emitCoreError(error);
      return;
    }
    if (error == 'kill_switch_active' || error == 'KILL_SWITCH_ACTIVE') {
      _isKillSwitchHold = true;
    }
    if (kDebugMode) debugPrint('[TunnelStatus] Native error received');
    _clearTelemetry();
    _emitCoreError(error);
    set(ConnectionState.error);
  }

  /// Переводит туннель в удержание Kill Switch (`error`) без закрытия блокирующего TUN/WFP.
  void engageKillSwitch() {
    _verificationGeneration++;
    _recoveryVerificationPending = false;
    _clearTelemetry(clearStart: true);
    _isKillSwitchHold = true;
    _emitCoreError('kill_switch_active');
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
  /// Сначала восстанавливает узел (по живому или стартующему VPN), потом
  /// публикует статус: слушатели stateStream увидят уже актуальный currentNode.
  Future<void> syncInitialState(VpnMethodChannel channel) async {
    final startGen = _stateGeneration;
    try {
      final status = await channel.getStatus();
      if (_stateGeneration != startGen ||
          _current != ConnectionState.disconnected) {
        return;
      }
      // Восстанавливаем как живой/стартующий туннель, так и удержание Kill Switch
      // после перезапуска приложения (иначе баннер разблокировки пропадёт).
      if (status == NativeVpnStatus.error) {
        await _tryRestoreKillSwitchHold(channel, startGen);
        return;
      }
      if (status == NativeVpnStatus.disconnected) return;
      final restored = (status == NativeVpnStatus.connected ||
              status == NativeVpnStatus.connecting) &&
          await _restoreSession();
      if (_stateGeneration != startGen ||
          _current != ConnectionState.disconnected) {
        return;
      }
      set(ConnectionNativeEvents.mapNativeStatus(status));
      if (restored && status == NativeVpnStatus.connected) {
        _startLatencySession();
      }
    } catch (_) {
      if (kDebugMode) debugPrint('[TunnelStatus] Initial state sync skipped');
    }
  }

  Future<bool> _tryRestoreKillSwitchHold(
    VpnMethodChannel channel,
    int startGen,
  ) async {
    final lastError = await channel.getLastError();
    if (_stateGeneration != startGen ||
        _current != ConnectionState.disconnected ||
        lastError != 'kill_switch_active') {
      return false;
    }
    engageKillSwitch();
    return true;
  }

  /// Повторно сверяет состояние с нативным сервисом (например, при возврате из фона).
  ///
  /// Returns: `true`, если состояние или восстановленная сессия изменились.
  Future<bool> syncWithNativeState(VpnMethodChannel channel) async {
    final startGen = _stateGeneration;
    try {
      final status = await channel.getStatus();
      if (_stateGeneration != startGen) return false;
      final mapped = ConnectionNativeEvents.mapNativeStatus(status);
      if (mapped == _current) {
        if ((mapped == ConnectionState.connected ||
                mapped == ConnectionState.connecting) &&
            _snapshotProvider() == null) {
          final restored = await _restoreSession();
          if (_stateGeneration == startGen &&
              restored &&
              mapped == ConnectionState.connected) {
            _startLatencySession();
          }
          return restored;
        }
        return false;
      }
      if (mapped == ConnectionState.error &&
          _current == ConnectionState.disconnected) {
        return _tryRestoreKillSwitchHold(channel, startGen);
      }
      if (mapped == ConnectionState.connected ||
          mapped == ConnectionState.connecting) {
        if (_snapshotProvider() == null) {
          await _restoreSession();
          if (_stateGeneration != startGen) return false;
        }
      }
      handleNativeState(mapped);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Сохраняет снимок текущей сессии в персистентное хранилище.
  Future<void> persistSession() => _persistSession();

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

  void _startLatencySession() {
    _connectionStart ??= DateTime.now();
    _latencySampler.start();
  }

  void _clearTelemetry({bool clearStart = false}) {
    _latencySampler.stop();
    _measuredLatency = null;
    if (clearStart) {
      _connectionStart = null;
      _pendingRulesFlush = false;
    }
  }

  void _emitCoreError(String code) {
    if (!_coreErrorController.isClosed) _coreErrorController.add(code);
  }

  void _failTrafficVerification() {
    _clearTelemetry();
    set(ConnectionState.error);
    _emitCoreError(DiagnosticsConstants.trafficVerificationFailedError);
  }

  /// Запускает зонд трафика для текущей попытки без изменения статуса.
  Future<bool> verifyTraffic() async {
    final verifier = _connectivityVerifier;
    if (verifier == null) return true;
    final gen = _verificationGeneration;
    final verified = await verifier.verify();
    if (gen != _verificationGeneration ||
        _current != ConnectionState.connecting) {
      return false;
    }
    return verified;
  }

  /// Переводит подтверждённую попытку подключения в «Подключено».
  void completeVerifiedConnection() {
    _recoveryVerificationPending = false;
    if (_current != ConnectionState.connecting) return;
    _onTunnelConnected();
  }

  /// Проверяет прохождение трафика сразу после live-переключения протокола/релея.
  ///
  /// В отличие от [finishRecoveryIfNeeded] срабатывает и тогда, когда до
  /// переключения туннель уже был в состоянии `connected` (живой failover).
  Future<bool> verifyActiveConnection() async {
    final verifier = _connectivityVerifier;
    if (verifier == null) return true;
    final gen = _verificationGeneration;
    final ok = await verifier.verify();
    if (gen != _verificationGeneration) return false;
    if (_current != ConnectionState.connected &&
        _current != ConnectionState.connecting) {
      return false;
    }
    if (!ok) {
      _failTrafficVerification();
      return false;
    }
    if (_current == ConnectionState.connecting) _onTunnelConnected();
    return true;
  }

  /// Завершает восстановление после reload, при необходимости проверяя трафик.
  Future<bool> finishRecoveryIfNeeded({required bool verifyTraffic}) async {
    final wasRecovering =
        _recoveryVerificationPending || _current == ConnectionState.error;
    if (!wasRecovering) return true;
    if (!verifyTraffic || !hasConnectivityVerifier) {
      completeVerifiedConnection();
      if (_current != ConnectionState.connected) {
        set(ConnectionState.connected);
      }
      return true;
    }
    if (_current != ConnectionState.connecting) beginRecovery();
    final ok = await this.verifyTraffic();
    if (!ok) {
      cancelRecovery();
      return false;
    }
    completeVerifiedConnection();
    return true;
  }

  /// Закрывает мёртвый нативный TUN, сохраняя честный статус ошибки для UI.
  Future<void> disconnectPreservingError(
    Future<void> Function() disconnectNative,
  ) async {
    _preserveErrorOnDisconnect = true;
    _verificationGeneration++;
    _clearTelemetry(clearStart: true);
    unawaited(_sessionMemory?.clear());
    set(ConnectionState.error);
    try {
      await disconnectNative();
    } catch (_) {
      // Нативный сервис мог уже остановиться; UI остаётся в error.
    }
  }

  /// Проверяет, что через туннель реально идёт трафик, до показа «Подключено».
  Future<void> _verifyAndExposeConnected() async {
    final verifier = _connectivityVerifier;
    if (verifier == null) {
      _onTunnelConnected();
      return;
    }
    final gen = _verificationGeneration;
    final verified = await verifier.verify();
    // За время проверки состояние могло измениться (disconnect/failover).
    if (gen != _verificationGeneration ||
        _current != ConnectionState.connecting) {
      return;
    }
    if (verified) {
      _onTunnelConnected();
      return;
    }
    // Туннель поднят, но интернета через него нет — честная ошибка, а не
    // «Защищено». Ядро живо: failover может сменить канал через reload.
    _failTrafficVerification();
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
    _isSmartSession = record.isSmart;
    _smartReason = record.smartReason;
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
