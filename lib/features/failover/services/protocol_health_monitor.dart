import 'dart:async';

import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/core/network/heavy_traffic_probe.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/failover/models/protocol_health.dart';
import 'package:fetu/features/failover/services/protocol_health_probes.dart';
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

/// Канарейка 2-го слоя «жив ли интернет вообще» в обход TUN: три слоя
/// (независимые сетевые точки → состояние ОС Android → точка владельца
/// подписки); null, если проверить нельзя.
typedef ReferenceTcpProbeImpl = Future<bool?> Function(Duration timeout);

/// Мониторинг состояния здоровья активного VPN-протокола.
class ProtocolHealthMonitor {
  /// Создаёт монитор здоровья.
  ProtocolHealthMonitor({
    this.checkInterval = const Duration(seconds: 5),
    this.packetLossWindow = const Duration(seconds: 30),
    List<Uri> Function()? probeUrlsProvider,
    List<Uri> Function()? heavyProbeUrlsProvider,
    this.heavyProbeEveryNChecks = DiagnosticsConstants.heavyProbeEveryNChecks,
    BypassTcpProbeImpl? bypassTcpProbe,
    ReferenceTcpProbeImpl? referenceTcpProbe,
    @visibleForTesting HealthProbeImpl? healthProbe,
    @visibleForTesting HeavyProbeImpl? heavyProbe,
    @visibleForTesting CanaryTcpProbeImpl? canaryProbe,
  })  : _probeUrlsProvider = probeUrlsProvider,
        _heavyProbeUrlsProvider = heavyProbeUrlsProvider,
        _bypassTcpProbe = bypassTcpProbe,
        _referenceTcpProbe = referenceTcpProbe,
        _healthProbeOverride = healthProbe,
        _heavyProbe = heavyProbe,
        _heavyTrafficProbe = heavyProbe == null ? HeavyTrafficProbe() : null,
        _canaryProbe = canaryProbe ?? ProtocolHealthProbes.canaryTcp;

  /// Интервал периодической проверки здоровья.
  final Duration checkInterval;

  /// Окно времени для подсчёта потери пакетов.
  final Duration packetLossWindow;

  /// Через сколько проверок повторять тяжёлую пробу.
  ///
  /// Тяжёлая проба нужна редко: замерший канал проходит лёгкую пробу, поэтому
  /// без неё «зелёный» статус держится на мёртвом канале, но гонять 32 КБ
  /// каждую проверку нельзя — это сотни мегабайт в сутки.
  final int heavyProbeEveryNChecks;

  final List<Uri> Function()? _probeUrlsProvider;
  final List<Uri> Function()? _heavyProbeUrlsProvider;
  final BypassTcpProbeImpl? _bypassTcpProbe;
  final ReferenceTcpProbeImpl? _referenceTcpProbe;
  final HealthProbeImpl? _healthProbeOverride;
  final HeavyProbeImpl? _heavyProbe;
  final HeavyTrafficProbe? _heavyTrafficProbe;
  final CanaryTcpProbeImpl _canaryProbe;

  Timer? _monitorTimer;
  ServerNode? _monitoredNode;
  int? _canaryTcpPort;
  ServerNode? _canaryTarget;
  bool _isChecking = false;
  bool _paused = false;
  DateTime? _probesMutedUntil;
  int _generation = 0;
  int _checksSinceHeavyProbe = 0;
  final _healthController = StreamController<ProtocolHealth>.broadcast();

  final List<bool> _recentProbes = <bool>[];
  final List<DateTime> _coreWarnTimestamps = <DateTime>[];
  static const int _maxWindowProbes = 10;
  static const int _minProbesBeforeFail = 2;
  static const int _minCoreWarnCountBeforeFail = 2;
  static const Duration _coreWarnWindow = Duration(seconds: 15);
  int _consecutiveHeavyFailures = 0;

  /// Stream изменения состояния здоровья протокола.
  Stream<ProtocolHealth> get healthStream => _healthController.stream;

  ProtocolHealth _currentHealth = ProtocolHealth.unknown;

  /// Текущее состояние здоровья протокола.
  ProtocolHealth get currentHealth => _currentHealth;

  /// Поставлен ли мониторинг на паузу из-за потери физической сети.
  bool get isPaused => _paused;

  /// Запускает периодический мониторинг узла.
  void startMonitoring(
    ServerNode node, {
    int? canaryTcpPort,
    ServerNode? canaryTarget,
  }) {
    stopMonitoring();

    _monitoredNode = node;
    _canaryTcpPort = canaryTcpPort;
    _canaryTarget = canaryTarget;
    _paused = false;
    _currentHealth = ProtocolHealth.unknown;
    _recentProbes.clear();
    _coreWarnTimestamps.clear();
    // Первая проверка после старта — тяжёлая: лёгкая проба проходит и через
    // замерший канал, поэтому без неё монитор сразу покажет «здоров».
    _checksSinceHeavyProbe = heavyProbeEveryNChecks;

    _monitorTimer = Timer.periodic(checkInterval, (_) {
      final current = _monitoredNode;
      if (!_paused && current != null) unawaited(_checkHealth(current));
    });
  }

  /// Готовит сессию мониторинга, запуская таймер только при [startTimer].
  void prepareSession(
    ServerNode node, {
    int? canaryTcpPort,
    ServerNode? canaryTarget,
    required bool startTimer,
  }) {
    if (startTimer) {
      startMonitoring(
        node,
        canaryTcpPort: canaryTcpPort,
        canaryTarget: canaryTarget,
      );
      return;
    }
    reset();
    _monitoredNode = node;
    _canaryTcpPort = canaryTcpPort;
    _canaryTarget = canaryTarget;
  }

  /// Запускает отложенный таймер для уже подготовленного узла.
  void activateTimer(ServerNode node) => startMonitoring(
        node,
        canaryTcpPort: _canaryTcpPort,
        canaryTarget: _canaryTarget,
      );

  /// Обновляет активный узел без перезапуска таймера после failover-переключения.
  void updateMonitoredNode(ServerNode node) {
    _monitoredNode = node;
  }

  /// Переводит canary-проверку на другую дверь вместе с её TCP-портом.
  void updateCanaryTarget(ServerNode? target) {
    _canaryTarget = target;
    _canaryTcpPort = null;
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
      final current = _monitoredNode;
      if (!_paused && current != null) unawaited(_checkHealth(current));
    });
  }

  /// Немедленно проверяет текущий узел один раз (если не на паузе и не идёт другая проверка).
  ///
  /// Используется при восстановлении физической сети: после сброса соединений
  /// ядра не нужно ждать очередного 5-секундного тика таймера.
  Future<void> checkNow() async {
    final node = _monitoredNode;
    if (node == null || _paused || _probesMuted) return;
    await _checkHealth(node);
  }

  /// Откладывает старт проб на [duration] без выставления `isPaused`: на время
  /// перебиндинга сокетов ядром канал не считается мёртвым, но туннель активен.
  void deferProbes(Duration duration) {
    _probesMutedUntil = DateTime.now().add(duration);
    _recentProbes.clear();
    _coreWarnTimestamps.clear();
    _consecutiveHeavyFailures = 0;
  }

  void clearDeferredProbes() {
    _probesMutedUntil = null;
  }

  bool get _probesMuted =>
      _probesMutedUntil != null && DateTime.now().isBefore(_probesMutedUntil!);

  /// Останавливает мониторинг.
  void stopMonitoring() {
    _generation++;
    _paused = false;
    _monitoredNode = null;
    _canaryTarget = null;
    _monitorTimer?.cancel();
    _monitorTimer = null;
  }

  Future<void> _checkHealth(ServerNode node) async {
    if (_isChecking || _paused || _probesMuted) return;
    _isChecking = true;
    final gen = _generation;
    try {
      final result = await _runHealthProbe(node);
      if (gen != _generation || _paused) return;
      _recentProbes.add(result.ok);
      if (_recentProbes.length > _maxWindowProbes) {
        _recentProbes.removeAt(0);
      }

      if (result.heavy && !result.ok) {
        // Тяжёлая проба скачивает десятки КБ: сразу после смены сети одиночный
        // срыв может быть временным. Сбой подтверждаем вторым провалом подряд.
        _consecutiveHeavyFailures++;
        if (_consecutiveHeavyFailures >= 2) {
          _updateHealth(ProtocolHealth.failed);
        } else {
          _updateHealth(ProtocolHealth.degraded);
        }
        return;
      }
      if (result.ok) _consecutiveHeavyFailures = 0;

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
          _recentProbes.length >= _minProbesBeforeFail + 1) {
        _updateHealth(ProtocolHealth.failed);
      }
    } finally {
      _isChecking = false;
    }
  }

  /// Выполняет проверку канала: тяжёлую по расписанию, иначе лёгкую.
  Future<({bool ok, bool heavy})> _runHealthProbe(ServerNode node) async {
    final custom = _healthProbeOverride;
    if (custom != null) return (ok: await custom(node), heavy: false);
    if (_heavyProbeDue()) {
      // Одиночный провал может быть медленным каналом — подтверждаем второй
      // пробой, чтобы не уводить пользователя с живого канала.
      final ok = await _runHeavyProbe();
      return (ok: ok || await _runHeavyProbe(), heavy: true);
    }
    final urls = _probeUrlsProvider?.call() ??
        [
          for (final raw in DiagnosticsConstants.connectivityProbeUrls)
            Uri.parse(raw),
        ];
    return (ok: await ProtocolHealthProbes.multiUrl(urls), heavy: false);
  }

  /// Пора ли делать тяжёлую пробу вместо лёгкой.
  ///
  /// Тяжёлая проба выполняется первой после старта и затем раз в
  /// [heavyProbeEveryNChecks] проверок. После провала счётчик сбрасывается,
  /// поэтому следующая проверка снова тяжёлая — до подтверждения сбоя.
  bool _heavyProbeDue() {
    if (_heavyProbeUrlsProvider?.call().isEmpty ?? true) return false;
    if (_checksSinceHeavyProbe < heavyProbeEveryNChecks) {
      _checksSinceHeavyProbe++;
      return false;
    }
    _checksSinceHeavyProbe = 0;
    return true;
  }

  /// Скачивает не меньше порога байт: отличает живой канал от замерзшего.
  ///
  /// Пустой список адресов (провайдер не дал `heavy_check_urls`) — проба не
  /// выполняется, вызывающий код делает лёгкую пробу.
  Future<bool> _runHeavyProbe() async {
    final urls = _heavyProbeUrlsProvider?.call() ?? const <Uri>[];
    if (urls.isEmpty) return false;
    const timeout = DiagnosticsConstants.heavyProbeTimeout;
    final probe = _heavyTrafficProbe;
    if (probe != null) {
      for (final url in urls) {
        if (await probe.probe(url, timeout)) return true;
      }
      return false;
    }
    // Тестовый транспорт: возвращает число скачанных байт.
    final custom = _heavyProbe;
    if (custom == null) return false;
    for (final url in urls) {
      try {
        if (await custom(url, timeout) >=
            DiagnosticsConstants.heavyProbeMinBytes) {
          return true;
        }
      } catch (_) {
        // Сбой одного адреса — пробуем следующий.
      }
    }
    return false;
  }

  /// Canary TCP-проверка: доступен ли узел по TCP в обход TUN, когда UDP деградирует.
  Future<bool> checkCanaryTcp(
    ServerNode node, {
    int? tcpPort,
    ServerNode? canaryTarget,
  }) async {
    try {
      final probeNode = canaryTarget ?? _canaryTarget ?? node;
      final port = _resolveCanaryPort(probeNode, tcpPort);
      final bypass = _bypassTcpProbe;
      if (bypass != null && probeNode.address.isNotEmpty && port > 0) {
        final nativeResult =
            await bypass(probeNode, port, FailoverConstants.bypassProbeTimeout);
        if (nativeResult != null) return nativeResult;
      }
      return await _canaryProbe(probeNode, port);
    } catch (_) {
      return false;
    }
  }

  /// TCP-зонд до узла строго в обход TUN (второй слой канарейки).
  ///
  /// В отличие от [checkCanaryTcp] не подменяет нативный обход сокетом
  /// внутри туннеля: `null` означает «обход недоступен, вывода нет».
  Future<bool?> checkNodeBypassTcp(
    ServerNode node, {
    int? tcpPort,
    ServerNode? target,
  }) async {
    final bypass = _bypassTcpProbe;
    if (bypass == null) return null;
    final probeNode =
        target ?? (!node.protocol.isTcp ? _canaryTarget : null) ?? node;
    final port = tcpPort ??
        (probeNode.protocol.isTcp
            ? ((probeNode.config['port'] as int?) ??
                (probeNode.config['server_port'] as int?) ??
                _canaryTcpPort)
            : _canaryTcpPort) ??
        _resolveCanaryPort(probeNode, null);
    if (probeNode.address.isEmpty || port <= 0) return null;
    try {
      return await bypass(
        probeNode,
        port,
        FailoverConstants.bypassProbeTimeout,
      );
    } catch (_) {
      return null;
    }
  }

  /// Канарейка 2-го слоя: есть ли у пользователя интернет в обход туннеля.
  ///
  /// Три слоя по порядку (независимые сетевые точки → состояние ОС Android →
  /// своя точка владельца подписки): `true` — интернет есть, `false` —
  /// физической сети нет (утечки невозможны), `null` — проверить нельзя.
  /// Одна заблокированная точка больше не выглядит как «интернета нет».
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

  /// Передаёт сообщение об ошибке ядра и обновляет здоровье при совпадении.
  ///
  /// Предупреждения ядра (`core_warn:*`) требуют минимум 2 срабатывания в
  /// коротком окне (15 с), чтобы единичный недоступный сайт не вызывал failover.
  void reportLogError(String log) {
    if (_probesMuted) return;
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
