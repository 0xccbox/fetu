/// Координатор состояния туннеля: переходы статусов, верификация трафика,
/// замер задержки и персистентность сессии.
///
/// Выделен из [VpnConnectionService] (AGENTS.md №1): сервис владеет узлами и
/// операциями, этот класс — только состоянием и его сопровождением.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/diagnostics_constants.dart';
import '../../../core/constants/protocol_constants.dart';
import '../../../core/network/probe_race.dart';
import '../../../core/platform/vpn_method_channel.dart';
import '../../diagnostics/services/real_delay_probe.dart';
import '../models/connection_metrics.dart';
import '../models/connection_state.dart';
import 'connection_native_events.dart';
import 'latency_sampler.dart';
import 'tunnel_connectivity_verifier.dart';
import 'tunnel_session_memory.dart';
import 'tunnel_session_sync.dart';

part 'tunnel_status_coordinator_lifecycle.dart';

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
    Future<void> Function()? onConnectTimeout,
    Duration connectWatchdogTimeout = ProtocolConstants.connectWatchdogTimeout,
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
    _sessionSync = TunnelSessionSync(
      stateGeneration: () => _stateGeneration,
      currentState: () => _current,
      snapshotProvider: _snapshotProvider,
      restoreSession: _restoreSession,
      setState: set,
      handleNativeState: handleNativeState,
      engageKillSwitch: engageKillSwitch,
      startLatencySession: _startLatencySession,
      applyNativeMetrics: recordNativeMetrics,
    );
    _onConnectTimeout = onConnectTimeout;
    _connectWatchdogTimeout = connectWatchdogTimeout;
  }

  Future<void> Function()? _onConnectTimeout;
  Duration _connectWatchdogTimeout = ProtocolConstants.connectWatchdogTimeout;
  Duration? _connectWatchdogTimeoutOverride;
  Timer? _connectWatchdogTimer;
  bool _watchdogSuspended = false;
  bool _ignoreNativeConnected = false;

  final _stateController = StreamController<ConnectionState>.broadcast();
  final _coreErrorController = StreamController<String>.broadcast();

  final TunnelConnectivityVerifier? _connectivityVerifier;
  final TunnelSessionMemory? _sessionMemory;
  final SessionSnapshotProvider _snapshotProvider;
  final SessionRestorer _sessionRestorer;
  final RulesFlushCallback _onRulesFlush;

  late final LatencySampler _latencySampler;
  late final TunnelSessionSync _sessionSync;
  ConnectionState _current = ConnectionState.disconnected;
  ConnectionMetrics _metrics = const ConnectionMetrics.empty();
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
  bool _disposed = false;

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

  /// Освобождён ли координатор (поздние результаты операций нужно отбросить).
  bool get isDisposed => _disposed;

  /// Фиксирует метаданные умного выбора для текущей сессии.
  void setSmartSession({required bool isSmart, String? reason}) {
    _isSmartSession = isSmart;
    _smartReason = isSmart ? reason : null;
  }

  /// Актуальные метрики подключения (длительность синхронизируется с живой сессией).
  ConnectionMetrics get currentMetrics => _current.isActive
      ? _metrics.copyWith(connectionDuration: connectionDurationSeconds)
      : _metrics;

  /// Сохраняет обновлённые метрики (мок-режим или поток канала).
  void setMetrics(ConnectionMetrics metrics) => _metrics = metrics;

  /// Сбрасывает накопленные метрики в ноль.
  void resetMetrics() => _metrics = const ConnectionMetrics.empty();

  /// Применяет нативные метрики и синхронизирует время сессии.
  void recordNativeMetrics(NativeVpnMetrics metrics) {
    syncNativeDuration(metrics.durationSeconds);
    _metrics = ConnectionNativeEvents.toConnectionMetrics(
      metrics,
      connectionDuration: connectionDurationSeconds,
      measuredLatency: _measuredLatency,
    );
  }

  /// Момент старта текущей активной сессии (если подключены).
  DateTime? get connectionStart => _connectionStart;

  /// Длительность активной сессии в секундах (0 — туннеля нет).
  int get connectionDurationSeconds => _connectionStart == null
      ? 0
      : DateTime.now()
          .difference(_connectionStart!)
          .inSeconds
          .clamp(0, 1 << 30);

  /// Сбрасывает время старта перед запуском нового подключения с нуля.
  void resetStartForNewConnection() => _clearTelemetry(clearStart: true);

  /// Синхронизирует локальный старт сессии с реальным аптаймом нативного ядра.
  void syncNativeDuration(int? durationSeconds) {
    if (durationSeconds == null || durationSeconds < 0) return;
    if (_current != ConnectionState.connected &&
        _current != ConnectionState.connecting) {
      return;
    }
    final candidate =
        DateTime.now().subtract(Duration(seconds: durationSeconds));
    final current = _connectionStart;
    if (current == null) {
      _connectionStart = candidate;
      return;
    }
    if (durationSeconds > 0 &&
        current.difference(candidate).inSeconds.abs() >= 2) {
      _connectionStart = candidate;
    }
  }

  /// Обновляет интервал фоновых замеров задержки.
  void updateLatencyInterval(Duration interval) =>
      _latencySampler.updateInterval(interval);

  /// Настроен ли зонд реального трафика.
  bool get hasConnectivityVerifier => _connectivityVerifier != null;

  /// Публичное изменение состояния (для операций сервиса).
  void set(ConnectionState next) {
    if (_disposed) return;
    _stateGeneration++;
    final active =
        next == ConnectionState.connecting || next == ConnectionState.connected;
    final off = next == ConnectionState.disconnected;
    if (active || off) {
      _preserveErrorOnDisconnect = false;
      _isKillSwitchHold = false;
    }
    if (next == ConnectionState.connecting || off) _verificationGeneration++;
    // Явный новый запуск или полное отключение снимают «забор» отмены.
    if (next == ConnectionState.connecting || off) {
      _ignoreNativeConnected = false;
    }
    if (off) _clearTelemetry(clearStart: true);
    if (next != ConnectionState.connecting) {
      _recoveryVerificationPending = false;
    }
    if (_current == next) return;
    _current = next;
    if (next != ConnectionState.connecting) {
      _connectWatchdogTimeoutOverride = null;
    }
    _syncConnectWatchdog();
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
    if (_current != ConnectionState.disconnected &&
        _current != ConnectionState.disconnecting) {
      set(ConnectionState.error);
    }
  }

  /// Обрабатывает статус нативного слоя.
  void handleNativeState(ConnectionState nextState) {
    if (_disposed) return;
    // Запуск, который отменили или оборвал сторож, не должен «включить» VPN.
    if (_ignoreNativeConnected) {
      if (nextState == ConnectionState.connected) return;
      if (nextState == ConnectionState.disconnected) {
        _ignoreNativeConnected = false;
      }
    }
    if (_preserveErrorOnDisconnect) {
      if (nextState == ConnectionState.disconnecting) return;
      if (nextState == ConnectionState.disconnected) {
        _preserveErrorOnDisconnect = false;
        return;
      }
      _preserveErrorOnDisconnect = false;
    }
    if (nextState == ConnectionState.connected) {
      _connectWatchdogTimer?.cancel();
      _connectWatchdogTimer = null;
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
    if (error == 'kill_switch_partial') {
      // Информационный код: blackhole поднят только для IPv4. Состояние уже
      // переведено в удержание кодом `kill_switch_active`, не перезаписываем его.
      if (kDebugMode) debugPrint('[TunnelStatus] Kill switch: partial block');
      return;
    }
    if (error == 'kill_switch_active' || error == 'KILL_SWITCH_ACTIVE') {
      _isKillSwitchHold = true;
    } else if (error == DiagnosticsConstants.killSwitchUnavailableError) {
      _isKillSwitchHold = false;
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

  /// Сохраняет снимок текущей сессии в персистентное хранилище.
  Future<void> persistSession() => _persistSession();

  /// Освобождает ресурсы.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _connectWatchdogTimer?.cancel();
    _connectWatchdogTimer = null;
    _stateGeneration++;
    _latencySampler.stop();
    _stateController.close();
    _coreErrorController.close();
  }

  /// Переводит туннель в «connected» и запускает сопровождение сессии.
  void _onTunnelConnected() {
    if (_disposed) return;
    set(ConnectionState.connected);
    _connectionStart ??= DateTime.now();
    _latencySampler.start();
    unawaited(_persistSession());
    _flushPendingRules();
  }

  void _startLatencySession({bool startSampler = true}) {
    if (_disposed) return;
    _connectionStart ??= DateTime.now();
    if (startSampler) _latencySampler.start();
  }

  void _clearTelemetry({bool clearStart = false}) =>
      clearLatencyAndMetrics(clearStart: clearStart);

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
    if (_disposed ||
        gen != _verificationGeneration ||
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
    if (_disposed || gen != _verificationGeneration) return false;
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
    // Жёсткий внешний бюджет верификации: вложенные пробы не должны
    // растягивать «Подключаемся…» дольше расчётного лимита всех попыток.
    final retries = verifier.attempts > 1 ? verifier.attempts - 1 : 0;
    final perAttemptMs =
        verifier.timeoutMs + verifier.extraProbeBudget.inMilliseconds;
    final verifyBudget = Duration(
      milliseconds: (perAttemptMs * verifier.attempts) +
          verifier.retryDelay.inMilliseconds * retries +
          2000,
    );
    final verifyAttempt = ProbeAttempt();
    final verified = await verifier.verify(attempt: verifyAttempt).timeout(
      verifyBudget,
      onTimeout: () {
        verifyAttempt.cancel();
        return false;
      },
    );
    // За время проверки состояние могло измениться (disconnect/failover).
    if (_disposed ||
        gen != _verificationGeneration ||
        _current != ConnectionState.connecting) {
      verifyAttempt.cancel();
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

  Future<void> _persistSession() => persistActiveSession();

  Future<bool> _restoreSession() => restorePersistedSession();

  /// Применяет отложенные изменения правил после подключения.
  void _flushPendingRules() {
    if (!_pendingRulesFlush) return;
    _pendingRulesFlush = false;
    unawaited(_onRulesFlush());
  }

  /// Помечает, что правила изменились во время установления туннеля.
  void deferRulesFlush() => _pendingRulesFlush = true;
}
