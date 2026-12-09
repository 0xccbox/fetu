import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/core/network/http_connection_pool.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/failover/models/protocol_health.dart';
import 'package:meta/meta.dart';

/// Инъектируемая проверка доступности туннеля (для тестов и мок-режима).
typedef HealthProbeImpl = Future<bool> Function(ServerNode node);

/// Инъектируемая TCP canary-проверка до порта узла.
typedef CanaryTcpProbeImpl = Future<bool> Function(ServerNode node, int port);

/// Нативная canary-проверка в обход активного TUN (null, если обход недоступен).
typedef BypassTcpProbeImpl = Future<bool?> Function(
  ServerNode node,
  int port,
  Duration timeout,
);

/// Канарейка 2-го слоя: независимый зонд физической сети в обход TUN
/// («жив ли интернет вообще»); null, если проверить нельзя.
typedef ReferenceTcpProbeImpl = Future<bool?> Function(Duration timeout);

/// Мониторинг состояния здоровья активного VPN-протокола.
class ProtocolHealthMonitor {
  /// Создаёт монитор здоровья.
  ProtocolHealthMonitor({
    this.checkInterval = const Duration(seconds: 5),
    this.packetLossWindow = const Duration(seconds: 30),
    List<Uri> Function()? probeUrlsProvider,
    BypassTcpProbeImpl? bypassTcpProbe,
    ReferenceTcpProbeImpl? referenceTcpProbe,
    @visibleForTesting HealthProbeImpl? healthProbe,
    @visibleForTesting CanaryTcpProbeImpl? canaryProbe,
  })  : _probeUrlsProvider = probeUrlsProvider,
        _bypassTcpProbe = bypassTcpProbe,
        _referenceTcpProbe = referenceTcpProbe,
        _healthProbeOverride = healthProbe,
        _canaryProbe = canaryProbe ?? _defaultCanaryTcpProbe;

  /// Интервал периодической проверки здоровья.
  final Duration checkInterval;

  /// Окно времени для подсчёта потери пакетов.
  final Duration packetLossWindow;

  final List<Uri> Function()? _probeUrlsProvider;
  final BypassTcpProbeImpl? _bypassTcpProbe;
  final ReferenceTcpProbeImpl? _referenceTcpProbe;
  final HealthProbeImpl? _healthProbeOverride;
  final CanaryTcpProbeImpl _canaryProbe;

  Timer? _monitorTimer;
  ServerNode? _monitoredNode;
  int? _canaryTcpPort;
  bool _isChecking = false;
  bool _paused = false;
  int _generation = 0;
  final _healthController = StreamController<ProtocolHealth>.broadcast();

  final List<bool> _recentProbes = <bool>[];
  final List<DateTime> _coreWarnTimestamps = <DateTime>[];
  static const int _maxWindowProbes = 10;
  static const int _minProbesBeforeFail = 2;
  static const int _minCoreWarnCountBeforeFail = 2;
  static const Duration _coreWarnWindow = Duration(seconds: 15);

  /// Stream изменения состояния здоровья протокола.
  Stream<ProtocolHealth> get healthStream => _healthController.stream;

  ProtocolHealth _currentHealth = ProtocolHealth.unknown;

  /// Текущее состояние здоровья протокола.
  ProtocolHealth get currentHealth => _currentHealth;

  /// Поставлен ли мониторинг на паузу из-за потери физической сети.
  bool get isPaused => _paused;

  /// Запускает периодический мониторинг узла.
  void startMonitoring(ServerNode node, {int? canaryTcpPort}) {
    stopMonitoring();

    _monitoredNode = node;
    _canaryTcpPort = canaryTcpPort;
    _paused = false;
    _currentHealth = ProtocolHealth.unknown;
    _recentProbes.clear();
    _coreWarnTimestamps.clear();

    _monitorTimer = Timer.periodic(checkInterval, (_) {
      if (!_paused) unawaited(_checkHealth(node));
    });
  }

  /// Ставит периодические проверки на паузу при потере физической сети (`none`).
  ///
  /// Не затирает узел/порт, чтобы при возвращении сети продолжить мониторинг
  /// без сжигания списка протоколов в лифте, метро или авиарежиме.
  void pauseMonitoring() {
    if (_paused) return;
    _paused = true;
    _generation++;
    _monitorTimer?.cancel();
    _monitorTimer = null;
  }

  /// Снимает паузу после восстановления физической сети и сбрасывает окно сбоев.
  void resumeMonitoring() {
    final node = _monitoredNode;
    _paused = false;
    _recentProbes.clear();
    _currentHealth = ProtocolHealth.unknown;
    if (node == null || _monitorTimer != null) return;
    _monitorTimer = Timer.periodic(checkInterval, (_) {
      if (!_paused) unawaited(_checkHealth(node));
    });
  }

  /// Останавливает мониторинг.
  void stopMonitoring() {
    _generation++;
    _paused = false;
    _monitoredNode = null;
    _monitorTimer?.cancel();
    _monitorTimer = null;
  }

  Future<void> _checkHealth(ServerNode node) async {
    if (_isChecking || _paused) return;
    _isChecking = true;
    final gen = _generation;
    try {
      final ok = await _runHealthProbe(node);
      if (gen != _generation || _paused) return;
      _recentProbes.add(ok);
      if (_recentProbes.length > _maxWindowProbes) {
        _recentProbes.removeAt(0);
      }

      final failures = _recentProbes.where((passed) => !passed).length;
      final failureRate =
          _recentProbes.isEmpty ? 0.0 : failures / _recentProbes.length;

      if (_recentProbes.length >= _minProbesBeforeFail && failureRate > 0.5) {
        _updateHealth(ProtocolHealth.failed);
      } else if (failureRate > 0.05) {
        _updateHealth(ProtocolHealth.degraded);
      } else {
        _coreWarnTimestamps.clear();
        _updateHealth(ProtocolHealth.healthy);
      }
    } catch (_) {
      if (gen == _generation &&
          !_paused &&
          _recentProbes.length >= _minProbesBeforeFail) {
        _updateHealth(ProtocolHealth.failed);
      }
    } finally {
      _isChecking = false;
    }
  }

  Future<bool> _runHealthProbe(ServerNode node) {
    final custom = _healthProbeOverride;
    if (custom != null) return custom(node);
    final urls = _probeUrlsProvider?.call() ??
        [
          for (final raw in DiagnosticsConstants.connectivityProbeUrls)
            Uri.parse(raw),
        ];
    return _defaultMultiUrlProbe(urls);
  }

  /// Проверяет сквозную доступность по гонке независимых URL (правило 3).
  static Future<bool> _defaultMultiUrlProbe(List<Uri> urls) {
    if (urls.isEmpty) return Future<bool>.value(false);
    final completer = Completer<bool>();
    var remaining = urls.length;
    for (final url in urls) {
      unawaited(
        _probeSingleUrl(url)
            .then((ok) {
              if (ok && !completer.isCompleted) completer.complete(true);
            })
            .catchError((Object _) {})
            .whenComplete(() {
              remaining--;
              if (remaining == 0 && !completer.isCompleted) {
                completer.complete(false);
              }
            }),
      );
    }
    return completer.future;
  }

  static Future<bool> _probeSingleUrl(Uri url) async {
    try {
      final response = await HttpConnectionPool.instance.client.getUri<void>(
        url,
        options: Options(
          connectTimeout: DiagnosticsConstants.realDelayTimeout,
          receiveTimeout: DiagnosticsConstants.realDelayTimeout,
          sendTimeout: DiagnosticsConstants.realDelayTimeout,
          persistentConnection: false,
          headers: const {'Connection': 'close'},
          validateStatus: (status) => status == 204 || status == 200,
        ),
      );
      return response.statusCode == 204 || response.statusCode == 200;
    } on DioException {
      return false;
    }
  }

  /// Canary TCP-проверка: доступен ли узел по TCP в обход TUN, когда UDP деградирует.
  Future<bool> checkCanaryTcp(ServerNode node, {int? tcpPort}) async {
    try {
      final port = _resolveCanaryPort(node, tcpPort);
      final bypass = _bypassTcpProbe;
      if (bypass != null && node.address.isNotEmpty && port > 0) {
        final nativeResult =
            await bypass(node, port, FailoverConstants.bypassProbeTimeout);
        if (nativeResult != null) return nativeResult;
      }
      return await _canaryProbe(node, port);
    } catch (_) {
      return false;
    }
  }

  /// TCP-зонд до узла строго в обход TUN (второй слой канарейки).
  ///
  /// В отличие от [checkCanaryTcp] не подменяет нативный обход сокетом
  /// внутри туннеля: `null` означает «обход недоступен, вывода нет».
  Future<bool?> checkNodeBypassTcp(ServerNode node, {int? tcpPort}) async {
    final bypass = _bypassTcpProbe;
    if (bypass == null) return null;
    final port = _resolveCanaryPort(node, tcpPort);
    if (node.address.isEmpty || port <= 0) return null;
    try {
      return await bypass(node, port, FailoverConstants.bypassProbeTimeout);
    } catch (_) {
      return null;
    }
  }

  /// Канарейка 2-го слоя: есть ли у пользователя интернет в обход туннеля.
  ///
  /// Независимый TCP-хост физической сети: `true` — интернет есть,
  /// `false` — физической сети нет (утечки невозможны), `null` — проверить
  /// нельзя.
  Future<bool?> probeReferenceConnectivity() async {
    final probe = _referenceTcpProbe;
    if (probe == null) return null;
    try {
      return await probe(FailoverConstants.bypassProbeTimeout);
    } catch (_) {
      return null;
    }
  }

  int _resolveCanaryPort(ServerNode node, int? tcpPort) =>
      tcpPort ??
      _canaryTcpPort ??
      (node.config['port'] as int?) ??
      (node.config['server_port'] as int?) ??
      443;

  static Future<bool> _defaultCanaryTcpProbe(ServerNode node, int port) async {
    if (node.address.isEmpty || port <= 0) return false;
    Socket? socket;
    try {
      socket = await Socket.connect(
        node.address,
        port,
        timeout: FailoverConstants.bypassProbeTimeout,
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      socket?.destroy();
    }
  }

  /// Передаёт сообщение об ошибке ядра и обновляет здоровье при совпадении.
  ///
  /// Предупреждения ядра (`core_warn:*`) требуют минимум 2 срабатывания в
  /// коротком окне (15 с), чтобы единичный недоступный сайт не вызывал failover.
  void reportLogError(String log) {
    final parsed = parseErrorFromLog(log);
    if (parsed == ProtocolHealth.unknown) return;
    if (log.toLowerCase().startsWith('core_warn:')) {
      final now = DateTime.now();
      _coreWarnTimestamps.removeWhere(
        (ts) => now.difference(ts) > _coreWarnWindow,
      );
      _coreWarnTimestamps.add(now);
      if (_coreWarnTimestamps.length < _minCoreWarnCountBeforeFail) {
        _updateHealth(ProtocolHealth.degraded);
        return;
      }
      _coreWarnTimestamps.clear();
    }
    _updateHealth(parsed);
  }

  /// Классифицирует текстовую ошибку или обезличенный код `core_warn:*` ядра.
  ProtocolHealth parseErrorFromLog(String log) {
    final lowerLog = log.toLowerCase();

    if (lowerLog == 'core_warn:handshake_timeout' ||
        lowerLog == 'core_warn:tls_error' ||
        lowerLog == 'core_warn:auth_failed' ||
        lowerLog == 'core_warn:connection_reset' ||
        lowerLog.contains('connection reset') ||
        (lowerLog.contains('timeout') && lowerLog.contains('handshake')) ||
        lowerLog.contains('tls handshake failure')) {
      return ProtocolHealth.blocked;
    }

    if (lowerLog == 'core_warn:network_unreachable' ||
        lowerLog == 'core_warn:route_failed' ||
        lowerLog.contains('connection refused') ||
        lowerLog.contains('no route to host') ||
        lowerLog.contains('network unreachable') ||
        lowerLog
            .contains(DiagnosticsConstants.trafficVerificationFailedError)) {
      return ProtocolHealth.failed;
    }

    if (lowerLog.contains('packet loss') ||
        lowerLog.contains('high latency') ||
        lowerLog.contains('unstable')) {
      return ProtocolHealth.degraded;
    }

    return ProtocolHealth.unknown;
  }

  void _updateHealth(ProtocolHealth newHealth) {
    if (_currentHealth != newHealth) {
      _currentHealth = newHealth;
      if (!_healthController.isClosed) {
        _healthController.add(newHealth);
      }
    }
  }

  /// Сбрасывает накопленную статистику для нового подключения.
  void reset() {
    _generation++;
    _recentProbes.clear();
    _coreWarnTimestamps.clear();
    _currentHealth = ProtocolHealth.unknown;
  }

  /// Освобождает ресурсы монитора.
  void dispose() {
    stopMonitoring();
    _healthController.close();
  }
}
