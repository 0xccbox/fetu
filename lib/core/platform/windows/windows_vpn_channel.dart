/// Desktop-адаптер VPN для Windows: управляет дочерним `sing-box.exe`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../../constants/windows_core_constants.dart';
import '../vpn_method_channel.dart';
import 'clash_api_client.dart';
import 'windows_core_config.dart';
import 'windows_core_locator.dart';
import 'windows_core_process.dart';
import 'windows_job_guard.dart';
import 'windows_metrics_tracker.dart';

/// Коды ошибок, которые адаптер кладёт в [VpnChannelException.code].
abstract final class WindowsVpnErrorCodes {
  /// Не найден `sing-box.exe`.
  static const String coreUnavailable = 'VPN_CORE_UNAVAILABLE';

  /// Нет прав администратора для Wintun.
  static const String elevationRequired = 'VPN_ELEVATION_REQUIRED';

  /// Ядро не запустилось или завершилось при старте.
  static const String startFailed = 'CORE_START_FAILED';

  /// Туннель не запущен.
  static const String notConnected = 'NOT_CONNECTED';

  /// Туннель уже запущен.
  static const String alreadyConnected = 'ALREADY_CONNECTED';
}

/// VPN-канал Windows, совместимый по контракту с [VpnMethodChannel].
///
/// Конфигурация передаётся ядру через stdin без файла на диске (правило 33).
/// Все операции сериализуются (правило 8). У `sing-box.exe` нет «горячей»
/// перезагрузки по Clash API (`PUT /configs` возвращает 204 и конфиг не
/// применяет), поэтому [reloadConfig] — быстрая замена процесса внутри
/// мьютекса без публикации статуса `disconnected`.
class WindowsVpnChannel implements VpnMethodChannel {
  final String? Function() _locateCore;
  final bool Function() _isElevated;
  final CoreProcessStarter _startProcess;
  final CoreConfigChecker? _checkConfig;
  final ClashApiClient Function(int port, String secret) _clashFactory;
  final Future<int> Function() _pickPort;
  final WindowsJobGuard? _jobGuard;
  final Duration _startTimeout;

  final _statusController = StreamController<NativeVpnStatus>.broadcast();
  final _metricsController = StreamController<NativeVpnMetrics>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  NativeVpnStatus _status = NativeVpnStatus.disconnected;
  CoreProcess? _process;
  ClashApiClient? _clash;
  StreamSubscription<String>? _logSub;
  StreamSubscription<String>? _logLinesSub;
  final List<String> _coreLogs = <String>[];
  late final WindowsMetricsTracker _metricsTracker = WindowsMetricsTracker(
    onMetrics: (metrics) {
      if (!_metricsController.isClosed) _metricsController.add(metrics);
    },
  );
  bool _expectedExit = false;
  bool _killSwitchEnabled = false;
  String? _lastGoodConfig;
  Future<void> _tail = Future<void>.value();

  /// Создаёт канал; параметры нужны только для тестов.
  WindowsVpnChannel({
    String? Function()? locateCore,
    bool Function()? isElevated,
    CoreProcessStarter? startProcess,
    CoreConfigChecker? checkConfig,
    ClashApiClient Function(int port, String secret)? clashFactory,
    Future<int> Function()? pickPort,
    WindowsJobGuard? jobGuard,
    Duration startTimeout = WindowsCoreConstants.startTimeout,
  })  : _startTimeout = startTimeout,
        _locateCore = locateCore ?? locateWindowsCore,
        _isElevated = isElevated ?? isWindowsElevated,
        _startProcess = startProcess ?? SystemCoreProcess.start,
        _checkConfig = checkConfig ??
            (startProcess == null ? SystemCoreProcess.checkConfig : null),
        _clashFactory = clashFactory ??
            ((port, secret) => ClashApiClient(port: port, secret: secret)),
        _pickPort = pickPort ?? _pickFreeLoopbackPort,
        _jobGuard = jobGuard ?? (Platform.isWindows ? WindowsJobGuard() : null);

  /// Единственный экземпляр приложения.
  static final WindowsVpnChannel instance = WindowsVpnChannel();

  @override
  Stream<NativeVpnStatus> get statusStream => _statusController.stream;

  @override
  Stream<NativeVpnMetrics> get metricsStream => _metricsController.stream;

  @override
  Stream<String> get errorStream => _errorController.stream;

  @override
  Stream<PhysicalNetworkChange> get physicalNetworkStream =>
      const Stream<PhysicalNetworkChange>.empty();

  @override
  Future<bool> isVpnAvailable() async => _locateCore() != null;

  /// Права администратора нельзя получить внутри процесса: возвращает
  /// текущее состояние, а [connect] объясняет причину отказа кодом.
  @override
  Future<bool> requestVpnPermission() async => _isElevated();

  @override
  Future<void> connect(
    String configJson, {
    bool? killSwitchEnabled,
  }) =>
      _serialized(() async {
        if (_process != null) {
          throw const VpnChannelException(
            'VPN already connected',
            code: WindowsVpnErrorCodes.alreadyConnected,
          );
        }
        if (killSwitchEnabled != null) _killSwitchEnabled = killSwitchEnabled;
        _setStatus(NativeVpnStatus.connecting);
        try {
          await _startCore(configJson);
        } on Object {
          _setStatus(NativeVpnStatus.error);
          rethrow;
        }
        _setStatus(NativeVpnStatus.connected);
        _startMetrics();
      });

  @override
  Future<void> disconnect() => _serialized(() async {
        _lastGoodConfig = null;
        if (_process == null) {
          if (_status != NativeVpnStatus.disconnected) {
            _setStatus(NativeVpnStatus.disconnected);
          }
          return;
        }
        _setStatus(NativeVpnStatus.disconnecting);
        await _stopCore();
        _setStatus(NativeVpnStatus.disconnected);
      });

  @override
  Future<void> reloadConfig(
    String configJson, {
    bool? killSwitchEnabled,
  }) =>
      _serialized(() async {
        if (_process == null && _status != NativeVpnStatus.error) {
          throw const VpnChannelException(
            'VPN not connected, nothing to reload',
            code: WindowsVpnErrorCodes.notConnected,
          );
        }
        final adapted = _adaptConfig(configJson, killSwitch: killSwitchEnabled);
        final core = _locateCore();
        if (core != null && _checkConfig != null) {
          final valid = await _checkConfig(core, adapted);
          if (!valid) {
            throw const VpnChannelException(
              'sing-box rejected configuration',
              code: 'INVALID_CONFIG',
            );
          }
        }
        if (killSwitchEnabled != null) _killSwitchEnabled = killSwitchEnabled;
        final previousConfig = _lastGoodConfig;
        _stopMetrics();
        await _stopCore();
        try {
          await _startCore(configJson);
        } on Object {
          var rolledBack = false;
          if (previousConfig != null) {
            try {
              await _startCore(previousConfig);
              rolledBack = true;
            } on Object {
              // Откат не удался — честно уходим в error.
            }
          }
          if (rolledBack) {
            _setStatus(NativeVpnStatus.connected);
            _startMetrics();
          } else {
            _setStatus(NativeVpnStatus.error);
          }
          rethrow;
        }
        _setStatus(NativeVpnStatus.connected);
        _startMetrics();
      });

  @override
  Future<NativeVpnStatus> getStatus() async => _status;

  @override
  Future<NativeVpnMetrics?> getMetrics() async => _metricsTracker.lastMetrics;

  /// У Windows-адаптера нет системного уведомления Android — no-op.
  @override
  Future<void> updateNotificationSession(String sessionJson) async {}

  @override
  Future<void> setTrafficVerificationPending(bool pending) async {}

  @override
  bool get supportsPostCrashKillSwitch => false;

  @override
  Future<bool> setKillSwitch(bool enabled) async {
    _killSwitchEnabled = enabled;
    return false;
  }

  @override
  Future<bool> enterKillSwitchHold() async => false;

  @override
  Future<String?> getLastError() async => null;

  @override
  Future<String?> getNativeLibraryDir() async => null;

  @override
  Future<List<String>> getCoreLogs() async => List.unmodifiable(_coreLogs);

  @override
  Future<bool?> probeTcpBypass({
    required String host,
    required int port,
    int timeoutMs = 2000,
  }) async =>
      null;

  @override
  Future<bool?> probeTlsBypass({
    required String host,
    required int port,
    required String sni,
    int timeoutMs = 2000,
  }) async =>
      null;

  @override
  Future<bool> isUnderlyingCaptivePortal() async => false;

  @override
  Future<bool?> getPhysicalInternetState() async => null;

  @override
  Future<VpnLockdownState?> getSystemVpnLockdown() async => null;

  @override
  Future<bool> openVpnSettings() async => false;

  @override
  Future<bool> resetConnections() async {
    final clash = _clash;
    if (_process == null || clash == null) return false;
    return clash.resetConnections();
  }

  @override
  Future<void> onSystemSuspend() async {
    _stopMetrics(clearLast: false);
  }

  @override
  Future<void> onSystemResume() => _serialized(() async {
        if (_process == null || _status != NativeVpnStatus.connected) return;
        final clash = _clash;
        final alive = clash != null &&
            await clash.resetConnections() &&
            await clash.isReady();
        if (alive) {
          _startMetrics();
          return;
        }
        final fallback = _lastGoodConfig;
        if (fallback == null) {
          _setStatus(NativeVpnStatus.error);
          return;
        }
        _stopMetrics();
        await _stopCore();
        try {
          await _startCore(fallback);
          _setStatus(NativeVpnStatus.connected);
          _startMetrics();
        } on Object {
          _setStatus(NativeVpnStatus.error);
        }
      });

  /// Запущен ли сейчас дочерний процесс `sing-box.exe`.
  bool get hasLiveProcess => _process != null;

  /// Принудительно завершает дочерний процесс ядра без ожидания очереди.
  void forceKillProcess() {
    _expectedExit = true;
    _lastGoodConfig = null;
    _stopMetrics();
    unawaited(_logSub?.cancel());
    _logSub = null;
    unawaited(_logLinesSub?.cancel());
    _logLinesSub = null;
    _process?.kill();
    _process = null;
    _clash = null;
  }

  @override
  void dispose() {
    forceKillProcess();
    _statusController.close();
    _metricsController.close();
    _errorController.close();
  }

  String _adaptConfig(
    String configJson, {
    int? clashPort,
    String? secret,
    bool? killSwitch,
  }) {
    try {
      return WindowsCoreConfig.adapt(
        configJson,
        clashPort: clashPort,
        secret: secret,
        strictRoute: (killSwitch ?? _killSwitchEnabled) ? true : null,
      );
    } on FormatException catch (e) {
      throw VpnChannelException(
        'Invalid JSON configuration: ${e.message}',
        code: 'INVALID_CONFIG',
      );
    }
  }

  Future<void> _startCore(String configJson) async {
    final core = _locateCore();
    if (core == null) {
      throw const VpnChannelException(
        'sing-box.exe not found',
        code: WindowsVpnErrorCodes.coreUnavailable,
      );
    }
    if (!_isElevated()) {
      throw const VpnChannelException(
        'Administrator rights are required for the Wintun adapter',
        code: WindowsVpnErrorCodes.elevationRequired,
      );
    }
    final port = await _pickPort();
    final secret = _randomSecret();
    final config = _adaptConfig(configJson, clashPort: port, secret: secret);

    final process =
        await _startProcess(core, WindowsCoreConstants.coreArguments);
    _jobGuard?.attach(process.pid);
    _expectedExit = false;
    _process = process;
    _clash = _clashFactory(port, secret)..bindToProcess(process.pid);
    unawaited(_logSub?.cancel());
    unawaited(_logLinesSub?.cancel());
    _logSub = process is CoreProcessLogSource
        ? (process as CoreProcessLogSource).sanitizedErrors.listen((code) {
            if (!_errorController.isClosed) _errorController.add(code);
          })
        : null;
    _logLinesSub = process is CoreProcessLogLines
        ? (process as CoreProcessLogLines).sanitizedLogLines.listen(
              _appendCoreLog,
            )
        : null;
    unawaited(process.exitCode.then((_) => _onCoreExited(process)));

    try {
      await process.writeConfig(config);
      await _waitReady(process);
      _lastGoodConfig = configJson;
    } on Object {
      await _stopCore();
      rethrow;
    }
  }

  Future<void> _waitReady(CoreProcess process) async {
    final clash = _clash!;
    final deadline = DateTime.now().add(_startTimeout);
    while (DateTime.now().isBefore(deadline)) {
      if (!identical(_process, process)) break;
      if (await clash.isReady()) return;
      await Future<void>.delayed(WindowsCoreConstants.readyPollInterval);
    }
    throw const VpnChannelException(
      'sing-box did not become ready',
      code: WindowsVpnErrorCodes.startFailed,
    );
  }

  Future<void> _stopCore() async {
    final process = _process;
    if (process == null) return;
    _expectedExit = true;
    _stopMetrics();
    await _logSub?.cancel();
    _logSub = null;
    await _logLinesSub?.cancel();
    _logLinesSub = null;
    process.kill();
    try {
      await process.exitCode.timeout(WindowsCoreConstants.stopTimeout);
    } on TimeoutException {
      // Процесс не завершился за отведённое время: дальше поделать нечего,
      // Job Object добьёт его при закрытии приложения.
    }
    _process = null;
    _clash = null;
  }

  void _onCoreExited(CoreProcess process) {
    if (_expectedExit || !identical(_process, process)) return;
    _process = null;
    _clash = null;
    _stopMetrics();
    unawaited(_logSub?.cancel());
    _logSub = null;
    unawaited(_logLinesSub?.cancel());
    _logLinesSub = null;
    _appendCoreLog('core process exited unexpectedly');
    if (!_errorController.isClosed) {
      _errorController.add('core exited');
    }
    _setStatus(NativeVpnStatus.error);
  }

  void _startMetrics() => _metricsTracker.start(_clash);

  void _stopMetrics({bool clearLast = true}) =>
      _metricsTracker.stop(clearLast: clearLast);

  void _appendCoreLog(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return;
    _coreLogs.add(trimmed);
    if (_coreLogs.length > 60) {
      _coreLogs.removeRange(0, _coreLogs.length - 60);
    }
  }

  void _setStatus(NativeVpnStatus next) {
    _status = next;
    if (!_statusController.isClosed) _statusController.add(next);
  }

  Future<void> _serialized(Future<void> Function() action) {
    final run = _tail.catchError((Object _) {}).then((_) => action());
    _tail = run.catchError((Object _) {});
    return run;
  }

  static String _randomSecret() {
    final random = Random.secure();
    final bytes = List<int>.generate(
      WindowsCoreConstants.clashSecretBytes,
      (_) => random.nextInt(256),
    );
    return base64UrlEncode(bytes);
  }

  static Future<int> _pickFreeLoopbackPort() async {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();
    return port;
  }
}
