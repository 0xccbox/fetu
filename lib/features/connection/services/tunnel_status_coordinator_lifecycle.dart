part of 'tunnel_status_coordinator.dart';

extension TunnelStatusCoordinatorLifecycle on TunnelStatusCoordinator {
  /// Завершает подключение мок-режима (без нативного ядра, верификации
  /// и замеров задержки: сэмплер запускает реальные таймеры).
  void completeMockConnected() {
    if (_disposed) return;
    set(ConnectionState.connected);
    _connectionStart ??= DateTime.now();
    _flushPendingRules();
  }

  /// Синхронизирует состояние при старте сервиса.
  Future<void> syncInitialState(VpnMethodChannel channel) =>
      _sessionSync.syncInitialState(channel);

  /// Повторно сверяет состояние с нативным сервисом (например, при возврате из фона).
  Future<bool> syncWithNativeState(VpnMethodChannel channel) =>
      _sessionSync.syncWithNativeState(channel);

  /// Проверяет трафик кандидата failover за заданный бюджет без смены статуса.
  Future<bool> probeCandidateTraffic(Duration timeout, int attempts) async {
    final verifier = _connectivityVerifier;
    if (verifier == null || attempts <= 0) return true;
    for (var i = 0; i < attempts; i++) {
      if (await verifier.probeOnce(timeout)) return true;
    }
    return false;
  }

  /// Задаёт бюджет сторожа на время следующего подключения (например, с
  /// медленным внешним модулем StormDNS). `null` возвращает базовый таймаут.
  void setConnectWatchdogTimeout(Duration? timeout) {
    _connectWatchdogTimeoutOverride = timeout;
    if (_current == ConnectionState.connecting) _syncConnectWatchdog();
  }

  /// Запускает/снимает сторож зависшего подключения по текущему статусу.
  ///
  /// Сторож следит только за первичным запуском. Восстановление после провала
  /// проверки трафика (`beginRecovery`) и живой перебор каналов имеют свой
  /// финал (`channels_exhausted`, Kill Switch) и идут минутами по замыслу:
  /// грубый разрыв посреди такого перебора рвал бы Kill Switch и тут же
  /// «оживлялся» откатом `reloadConfig`.
  void _syncConnectWatchdog() {
    _connectWatchdogTimer?.cancel();
    _connectWatchdogTimer = null;
    if (_disposed ||
        _current != ConnectionState.connecting ||
        _recoveryVerificationPending ||
        _watchdogSuspended) {
      return;
    }
    _connectWatchdogTimer = Timer(
      _connectWatchdogTimeoutOverride ?? _connectWatchdogTimeout,
      () {
        if (_disposed ||
            _current != ConnectionState.connecting ||
            _recoveryVerificationPending) {
          return;
        }
        final onTimeout = _onConnectTimeout;
        if (onTimeout != null) {
          unawaited(Future<void>.sync(onTimeout));
        } else {
          _failTrafficVerification();
        }
      },
    );
  }

  /// Ставит сторож на паузу, пока пользователь не вернулся в приложение.
  ///
  /// На Android `connect` ждёт системный диалог разрешения VPN, и приложение
  /// на это время уходит в фон: время диалога в 45 секунд не засчитывается.
  /// При возврате отсчёт начинается заново.
  void setWatchdogSuspended(bool suspended) {
    if (_watchdogSuspended == suspended) return;
    _watchdogSuspended = suspended;
    _syncConnectWatchdog();
  }

  /// Прерывает текущее ожидание подключения без перевода в ошибку (при отмене).
  void abortConnectingQuietly() {
    _verificationGeneration++;
    _connectWatchdogTimer?.cancel();
    _connectWatchdogTimer = null;
    _recoveryVerificationPending = false;
    if (_current == ConnectionState.connecting) {
      set(ConnectionState.disconnected);
    }
    // Флаг ставим ПОСЛЕ `set`: переход в `disconnected` сам снимает «забор».
    ignoreNativeConnectedUntilReset();
  }

  /// После отмены или сторожа нативный слой может всё же доложить `connected`
  /// от уже ушедшего в ядро запуска. Игнорируем его до `disconnected` или до
  /// явного нового запуска: иначе на миг мигнёт «Защищено» и запишется ложный
  /// успех узла.
  void ignoreNativeConnectedUntilReset() => _ignoreNativeConnected = true;

  /// Сообщает подписчикам, что сторож остановил зависший старт подключения.
  void emitConnectTimeoutError() =>
      _emitCoreError(DiagnosticsConstants.connectTimeoutError);

  /// Сбрасывает телеметрию таймера и скорости при смене состояния.
  void clearLatencyAndMetrics({bool clearStart = false}) {
    _latencySampler.stop();
    _measuredLatency = null;
    if (clearStart) {
      _connectionStart = null;
      _metrics = const ConnectionMetrics.empty();
      _pendingRulesFlush = false;
    }
  }

  /// Сохраняет активную сессию в защищённое хранилище.
  Future<void> persistActiveSession() async {
    final memory = _sessionMemory;
    if (memory == null) return;
    final record = _snapshotProvider();
    if (record == null) return;
    await memory.save(record);
  }

  /// Восстанавливает сохранённую сессию в новый экземпляр сервиса.
  Future<bool> restorePersistedSession() async {
    final memory = _sessionMemory;
    if (memory == null) return false;
    final record = await memory.load();
    if (record == null) return false;
    if (_connectionStart == null &&
        record.connectedAt != null &&
        !record.connectedAt!.isAfter(DateTime.now())) {
      _connectionStart = record.connectedAt;
    }
    _isSmartSession = record.isSmart;
    _smartReason = record.smartReason;
    _sessionRestorer(record);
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
}
