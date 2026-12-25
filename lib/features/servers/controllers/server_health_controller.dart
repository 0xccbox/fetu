/// Проверка доступности серверов всех провайдеров.
///
/// Сохраняет свежие результаты по стабильному ключу (`id` + адрес/SNI),
/// отслеживает срок годности [ServerConstants.healthResultTtl], сохраняет
/// исходы реальных подключений (включая UDP-only) и делегирует зондирование
/// [ServerHealthProber].
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/server_constants.dart';
import '../../subscription/models/subscription_node.dart';
import '../models/server_health.dart';
import '../services/ping_service.dart';
import '../services/priority_probe_pool.dart';
import '../services/server_health_prober.dart';
import '../services/tls_hello_probe.dart';

export '../services/server_health_prober.dart'
    show BypassTcpProbe, BypassTlsProbe;

/// Контроллер проверки серверов.
class ServerHealthController extends ChangeNotifier {
  /// Создаёт контроллер поверх [PingService] и опциональных TLS/bypass-зондов.
  ServerHealthController({
    required PingService pingService,
    TlsHelloProbe? tlsProbe,
    BypassTcpProbe? bypassTcpProbe,
    BypassTlsProbe? bypassTlsProbe,
    bool Function()? isTunnelActive,
    Duration resultTtl = ServerConstants.healthResultTtl,
    int maxGlobalConcurrent = ServerConstants.maxGlobalConcurrentProbes,
    DateTime Function()? clock,
  })  : _prober = ServerHealthProber(
          pingService: pingService,
          tlsProbe: tlsProbe ?? defaultTlsHelloProbe,
          bypassTcpProbe: bypassTcpProbe,
          bypassTlsProbe: bypassTlsProbe,
          clock: clock,
        ),
        _probePool = PriorityProbePool(maxConcurrent: maxGlobalConcurrent),
        _isTunnelActive = isTunnelActive ?? (() => false),
        _resultTtl = resultTtl,
        _clock = clock ?? DateTime.now;

  final ServerHealthProber _prober;
  final PriorityProbePool _probePool;
  final bool Function() _isTunnelActive;
  final Duration _resultTtl;
  final DateTime Function() _clock;
  static const Duration _notifyInterval = Duration(milliseconds: 80);

  final Map<String, ServerHealthReport> _reports = {};
  final Map<String, Map<String, ServerHealthResult>> _liveOutcomes = {};
  final Map<String, List<SubscriptionNode>> _lastNodes = {};
  final Map<String, bool> _lastBypassMode = {};
  final Map<String, Future<void>> _running = {};
  final Map<String,
          ({List<String> keys, bool bypass, int priority, bool reused})>
      _runningMeta = {};
  final Map<String, Object> _attempts = {};
  Timer? _notifyTimer;
  bool _disposed = false;

  /// Последний снимок проверки провайдера [ownerKey]; null — пусто или протухло.
  ServerHealthReport? reportFor(String ownerKey) {
    final now = _clock();
    final base = _reports[ownerKey];
    final live = _liveOutcomes[ownerKey];
    if (base == null && (live == null || live.isEmpty)) return null;

    final merged = <String, ServerHealthResult>{};
    if (base != null) {
      base.results.forEach((key, result) {
        if (result.isFreshAt(now, ttl: _resultTtl)) merged[key] = result;
      });
    }
    if (live != null) {
      live.forEach((key, result) {
        if (!result.isFreshAt(now, ttl: _resultTtl)) return;
        final existing = merged[key];
        final isNewer = existing == null ||
            existing.state == ServerHealthState.unsupported ||
            existing.checkedAt == null ||
            (result.checkedAt != null &&
                !result.checkedAt!.isBefore(existing.checkedAt!));
        if (isNewer && existing?.state != ServerHealthState.checking) {
          merged[key] = result;
        }
      });
    }
    if (merged.isEmpty) return null;
    DateTime? checkedAt = base?.checkedAt;
    if (checkedAt == null) {
      for (final result in merged.values) {
        final at = result.checkedAt;
        if (at != null && (checkedAt == null || at.isAfter(checkedAt))) {
          checkedAt = at;
        }
      }
    }
    return ServerHealthReport(
      results: merged,
      inProgress: base?.inProgress ?? false,
      checkedAt: checkedAt,
      ttl: _resultTtl,
      clock: _clock,
    );
  }

  /// Идёт ли проверка у какого-либо провайдера.
  bool get isCheckingAny => _running.isNotEmpty;

  /// Идёт ли проверка у провайдера [ownerKey].
  bool isChecking(String ownerKey) => _running.containsKey(ownerKey);

  /// Удаляет устаревшие отчёты и отдельные просроченные записи.
  void pruneExpired() {
    if (_disposed) return;
    final now = _clock();
    var changed = false;
    _liveOutcomes.removeWhere((_, map) {
      final before = map.length;
      map.removeWhere((_, result) => !result.isFreshAt(now, ttl: _resultTtl));
      if (map.length != before) changed = true;
      return map.isEmpty;
    });
    final nextReports = <String, ServerHealthReport>{};
    _reports.forEach((ownerKey, report) {
      if (report.inProgress) {
        nextReports[ownerKey] = report;
        return;
      }
      final fresh = <String, ServerHealthResult>{};
      report.results.forEach((key, result) {
        if (result.isFreshAt(now, ttl: _resultTtl)) fresh[key] = result;
      });
      if (fresh.length != report.results.length) changed = true;
      if (fresh.isNotEmpty) {
        nextReports[ownerKey] = ServerHealthReport(
          results: fresh,
          checkedAt: report.checkedAt,
          ttl: _resultTtl,
          clock: _clock,
        );
      }
    });
    if (changed) {
      _reports
        ..clear()
        ..addAll(nextReports);
      _lastBypassMode.removeWhere(
        (key, _) => !_reports.containsKey(key) && !_running.containsKey(key),
      );
      _flushNotify();
    }
  }

  /// Сохраняет только активных провайдеров, очищая удалённых и истёкших.
  void retainOwners(Set<String> activeKeys) {
    if (_disposed) return;
    var changed = false;
    final knownKeys = <String>{
      ..._reports.keys,
      ..._attempts.keys,
      ..._runningMeta.keys,
      ..._running.keys,
      ..._liveOutcomes.keys,
      ..._lastNodes.keys,
      ..._lastBypassMode.keys,
    };
    for (final key in knownKeys) {
      if (activeKeys.contains(key)) continue;
      final oldAttempt = _attempts.remove(key);
      if (oldAttempt != null) _probePool.cancelGroup(oldAttempt);
      _runningMeta.remove(key);
      _lastBypassMode.remove(key);
      _lastNodes.remove(key);
      unawaited(_running.remove(key));
      if (_reports.remove(key) != null) changed = true;
      if (_liveOutcomes.remove(key) != null) changed = true;
    }
    if (changed) _flushNotify();
  }

  /// Мгновенно обновляет точку по итогу реального подключения (включая UDP-only).
  void recordNodeOutcome({
    required String nodeId,
    required String nodeAddress,
    required bool reachable,
  }) {
    if (_disposed) return;
    final now = _clock();
    final result = ServerHealthResult(
      state: reachable
          ? ServerHealthState.reachable
          : ServerHealthState.unreachable,
      checkedAt: now,
      method: ServerHealthMethod.liveConnection,
    );
    var changed = false;
    for (final entry in _lastNodes.entries) {
      final ownerKey = entry.key;
      for (final node in entry.value) {
        if (!ServerHealthKey.matchesNode(
          node,
          nodeId: nodeId,
          nodeAddress: nodeAddress,
        )) {
          continue;
        }
        final map = _liveOutcomes.putIfAbsent(ownerKey, () => {});
        map[ServerHealthKey.of(node)] = result;
        changed = true;
      }
    }
    if (changed) _flushNotify();
  }

  /// Сохраняет известный список узлов провайдера для мгновенной привязки исходов.
  void registerNodes(String ownerKey, List<SubscriptionNode> nodes) {
    if (_disposed) return;
    _lastNodes[ownerKey] = List<SubscriptionNode>.unmodifiable(nodes);
  }

  /// Проверяет доступность серверов [nodes] провайдера [ownerKey].
  ///
  /// [priority] — чем меньше число, тем раньше задачи получают слот в общем
  /// пуле (0 — видимые и ручные проверки, 1 — фоновая очередь).
  /// [reuseIfFreshWithin] позволяет при массовом обновлении не перепроверять
  /// узлы, чей результат ещё свеж (и снят в том же режиме обхода VPN).
  Future<void> checkServers({
    required String ownerKey,
    required List<SubscriptionNode> nodes,
    int priority = 0,
    Duration? reuseIfFreshWithin,
  }) {
    if (_disposed) return Future<void>.value();
    if (nodes.isEmpty) {
      final oldAttempt = _attempts.remove(ownerKey);
      if (oldAttempt != null) _probePool.cancelGroup(oldAttempt);
      _runningMeta.remove(ownerKey);
      _lastNodes.remove(ownerKey);
      _lastBypassMode.remove(ownerKey);
      _liveOutcomes.remove(ownerKey);
      unawaited(_running.remove(ownerKey));
      _removeReport(ownerKey);
      return Future<void>.value();
    }
    _lastNodes[ownerKey] = List<SubscriptionNode>.unmodifiable(nodes);
    final bypassMode = _isTunnelActive();
    final nodeKeys = [for (final node in nodes) ServerHealthKey.of(node)];
    final running = _running[ownerKey];
    final meta = _runningMeta[ownerKey];
    final forceFresh = reuseIfFreshWithin == null;
    if (running != null &&
        meta != null &&
        meta.bypass == bypassMode &&
        listEquals(meta.keys, nodeKeys) &&
        !(forceFresh && meta.reused)) {
      if (priority < meta.priority) {
        final activeAttempt = _attempts[ownerKey];
        if (activeAttempt != null) {
          _probePool.promoteGroup(activeAttempt, priority);
        }
        _runningMeta[ownerKey] = (
          keys: meta.keys,
          bypass: meta.bypass,
          priority: priority,
          reused: meta.reused,
        );
      }
      return running;
    }

    final previousAttempt = _attempts.remove(ownerKey);
    if (previousAttempt != null) _probePool.cancelGroup(previousAttempt);

    final now = _clock();
    final previous = reportFor(ownerKey);
    final sameBypass = _lastBypassMode[ownerKey] == bypassMode;
    final initial = <String, ServerHealthResult>{};
    final checkable = <SubscriptionNode>[];
    final seenKeys = <String>{};
    final liveForOwner = _liveOutcomes[ownerKey];
    var reusedAny = false;
    for (final node in nodes) {
      final key = ServerHealthKey.of(node);
      if (!seenKeys.add(key)) continue;
      if (PingService.hasTcpPorts(node) &&
          (!bypassMode || _prober.supportsBypass)) {
        final existing = previous?.results[key];
        final canReuse = reuseIfFreshWithin != null &&
            sameBypass &&
            existing != null &&
            (existing.state == ServerHealthState.reachable ||
                existing.state == ServerHealthState.unreachable) &&
            existing.isFreshAt(now, ttl: reuseIfFreshWithin);
        if (canReuse) {
          initial[key] = existing;
          reusedAny = true;
        } else {
          initial[key] = const ServerHealthResult(
            state: ServerHealthState.checking,
            method: ServerHealthMethod.none,
          );
          checkable.add(node);
        }
      } else {
        final live = liveForOwner?[key];
        initial[key] = (live != null && live.isFreshAt(now, ttl: _resultTtl))
            ? live
            : ServerHealthResult(
                state: ServerHealthState.unsupported,
                checkedAt: now,
                method: ServerHealthMethod.none,
              );
      }
    }
    _lastBypassMode[ownerKey] = bypassMode;
    _reports[ownerKey] = ServerHealthReport(
      results: initial,
      inProgress: checkable.isNotEmpty,
      checkedAt: checkable.isEmpty ? now : null,
      ttl: _resultTtl,
      clock: _clock,
    );
    if (checkable.isEmpty) {
      _runningMeta.remove(ownerKey);
      unawaited(_running.remove(ownerKey));
      _flushNotify();
      return Future<void>.value();
    }
    final attempt = Object();
    _attempts[ownerKey] = attempt;
    _flushNotify();

    final future = _run(
      ownerKey: ownerKey,
      attempt: attempt,
      initial: initial,
      checkable: checkable,
      bypassMode: bypassMode,
      priority: priority,
    );
    _running[ownerKey] = future;
    _runningMeta[ownerKey] = (
      keys: List.unmodifiable(nodeKeys),
      bypass: bypassMode,
      priority: priority,
      reused: reusedAny,
    );
    return future;
  }

  /// Проверяет серверы сразу у нескольких провайдеров через общую очередь.
  ///
  /// Провайдеры из [priorityOwners] (видимые на экране) получают приоритет 0
  /// и проверяются первыми, остальные идут следом в фоне с общим лимитом.
  Future<void> checkAll(
    Map<String, List<SubscriptionNode>> targets, {
    Set<String> priorityOwners = const {},
    Duration? reuseIfFreshWithin,
  }) async {
    final ordered = [
      for (final entry in targets.entries)
        if (priorityOwners.contains(entry.key)) entry,
      for (final entry in targets.entries)
        if (!priorityOwners.contains(entry.key)) entry,
    ];
    await Future.wait<void>([
      for (final entry in ordered)
        checkServers(
          ownerKey: entry.key,
          nodes: entry.value,
          priority: priorityOwners.contains(entry.key) ? 0 : 1,
          reuseIfFreshWithin: reuseIfFreshWithin,
        ),
    ]);
  }

  Future<void> _run({
    required String ownerKey,
    required Object attempt,
    required Map<String, ServerHealthResult> initial,
    required List<SubscriptionNode> checkable,
    required bool bypassMode,
    required int priority,
  }) async {
    final results = Map<String, ServerHealthResult>.of(initial);
    Future<void> runOne(SubscriptionNode node) async {
      final slot = await _probePool.acquire(
        priority: priority,
        group: attempt,
      );
      if (slot == null) return;
      try {
        if (_disposed || !identical(_attempts[ownerKey], attempt)) return;
        final result = await _prober.probe(
          node,
          bypassMode: bypassMode,
          canContinue: () =>
              !_disposed && identical(_attempts[ownerKey], attempt),
        );
        if (_disposed || !identical(_attempts[ownerKey], attempt)) return;
        results[ServerHealthKey.of(node)] = result;
        _reports[ownerKey] = ServerHealthReport(
          results: results,
          inProgress: true,
          checkedAt: _clock(),
          ttl: _resultTtl,
          clock: _clock,
        );
        _scheduleNotify();
      } finally {
        slot.release();
      }
    }

    try {
      await Future.wait<void>([
        for (final node in checkable) runOne(node),
      ]);
    } finally {
      if (identical(_attempts[ownerKey], attempt)) {
        unawaited(_running.remove(ownerKey));
        _runningMeta.remove(ownerKey);
      }
      if (!_disposed && identical(_attempts[ownerKey], attempt)) {
        _reports[ownerKey] = ServerHealthReport(
          results: results,
          checkedAt: _clock(),
          ttl: _resultTtl,
          clock: _clock,
        );
        _flushNotify();
      }
    }
  }

  void _removeReport(String ownerKey) {
    if (_reports.remove(ownerKey) != null) _flushNotify();
  }

  void _scheduleNotify() {
    if (_disposed || _notifyTimer != null) return;
    _notifyTimer = Timer(_notifyInterval, () {
      _notifyTimer = null;
      _notify();
    });
  }

  void _flushNotify() {
    _notifyTimer?.cancel();
    _notifyTimer = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _probePool.dispose();
    _notifyTimer?.cancel();
    _notifyTimer = null;
    _reports.clear();
    _liveOutcomes.clear();
    _lastNodes.clear();
    _lastBypassMode.clear();
    _running.clear();
    _runningMeta.clear();
    _attempts.clear();
    super.dispose();
  }
}
