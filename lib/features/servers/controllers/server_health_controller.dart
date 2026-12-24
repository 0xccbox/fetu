/// Проверка доступности серверов всех провайдеров по запросу пользователя.
///
/// Отдельно от [PingService.measureNode] и `ServerListController`: последний
/// измеряет только текущую подписку для сортировки, а здесь нужен снимок по
/// каждому провайдеру с постепенными результатами и без смены «текущего»
/// списка серверов.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/constants/server_constants.dart';
import '../../subscription/models/subscription_node.dart';
import '../models/server_health.dart';
import '../services/ping_service.dart';

/// Контроллер проверки серверов.
class ServerHealthController extends ChangeNotifier {
  /// Создаёт контроллер поверх [PingService].
  ServerHealthController({
    required PingService pingService,
    DateTime Function()? clock,
  })  : _pingService = pingService,
        _clock = clock ?? DateTime.now;

  final PingService _pingService;
  final DateTime Function() _clock;
  static const Duration _notifyInterval = Duration(milliseconds: 80);

  final Map<String, ServerHealthReport> _reports = {};
  final Map<String, Future<void>> _running = {};
  final Map<String, List<SubscriptionNode>> _runningNodes = {};
  final Map<String, Object> _attempts = {};
  Timer? _notifyTimer;
  bool _disposed = false;

  /// Последний снимок проверки провайдера [ownerKey]; null — не проверяли.
  ServerHealthReport? reportFor(String ownerKey) => _reports[ownerKey];

  /// Идёт ли проверка у какого-либо провайдера.
  bool get isCheckingAny => _running.isNotEmpty;

  /// Идёт ли проверка у провайдера [ownerKey].
  bool isChecking(String ownerKey) => _running.containsKey(ownerKey);

  /// Проверяет TCP-доступность серверов [nodes] провайдера [ownerKey].
  ///
  /// Повторный вызов во время проверки возвращает тот же Future. UDP-only
  /// узлы помечаются [ServerHealthState.unsupported] и в сеть не ходят.
  Future<void> checkServers({
    required String ownerKey,
    required List<SubscriptionNode> nodes,
  }) {
    if (_disposed) return Future<void>.value();
    if (nodes.isEmpty) {
      _attempts.remove(ownerKey);
      _runningNodes.remove(ownerKey);
      unawaited(_running.remove(ownerKey));
      _removeReport(ownerKey);
      return Future<void>.value();
    }
    final running = _running[ownerKey];
    if (running != null && _sameNodes(_runningNodes[ownerKey], nodes)) {
      return running;
    }
    final initial = Map<SubscriptionNode, ServerHealthResult>.identity();
    final checkable = <SubscriptionNode>[];
    for (final node in nodes) {
      if (PingService.hasTcpPorts(node)) {
        initial[node] = const ServerHealthResult(
          state: ServerHealthState.checking,
        );
        checkable.add(node);
      } else {
        initial[node] = const ServerHealthResult(
          state: ServerHealthState.unsupported,
        );
      }
    }
    final report = ServerHealthReport(
      results: initial,
      inProgress: checkable.isNotEmpty,
      checkedAt: checkable.isEmpty ? _clock() : null,
    );
    _reports[ownerKey] = report;
    final attempt = Object();
    _attempts[ownerKey] = attempt;
    _flushNotify();
    if (checkable.isEmpty) {
      // Прежняя проверка (если шла) устарела вместе со старым списком узлов.
      _attempts.remove(ownerKey);
      _runningNodes.remove(ownerKey);
      unawaited(_running.remove(ownerKey));
      return Future<void>.value();
    }

    final future = _run(
      ownerKey: ownerKey,
      attempt: attempt,
      initial: initial,
      checkable: checkable,
    );
    _running[ownerKey] = future;
    _runningNodes[ownerKey] = List.unmodifiable(nodes);
    return future;
  }

  static bool _sameNodes(
    List<SubscriptionNode>? first,
    List<SubscriptionNode> second,
  ) {
    if (first == null || first.length != second.length) return false;
    for (var i = 0; i < first.length; i++) {
      if (!identical(first[i], second[i])) return false;
    }
    return true;
  }

  /// Проверяет серверы сразу у нескольких провайдеров.
  Future<void> checkAll(Map<String, List<SubscriptionNode>> targets) async {
    await Future.wait<void>([
      for (final entry in targets.entries)
        checkServers(ownerKey: entry.key, nodes: entry.value),
    ]);
  }

  Future<void> _run({
    required String ownerKey,
    required Object attempt,
    required Map<SubscriptionNode, ServerHealthResult> initial,
    required List<SubscriptionNode> checkable,
  }) async {
    final results = Map<SubscriptionNode, ServerHealthResult>.identity()
      ..addAll(initial);
    var cursor = 0;
    final workers =
        math.min(checkable.length, ServerConstants.maxConcurrentProbes);
    Future<void> worker() async {
      while (cursor < checkable.length) {
        if (_disposed || !identical(_attempts[ownerKey], attempt)) return;
        final node = checkable[cursor++];
        final result = await _probe(node, ownerKey: ownerKey, attempt: attempt);
        if (_disposed || !identical(_attempts[ownerKey], attempt)) return;
        results[node] = result;
        _reports[ownerKey] = ServerHealthReport(
          results: results,
          inProgress: true,
          checkedAt: _clock(),
        );
        _scheduleNotify();
      }
    }

    try {
      await Future.wait<void>([
        for (var i = 0; i < workers; i++) worker(),
      ]);
    } finally {
      if (identical(_attempts[ownerKey], attempt)) {
        unawaited(_running.remove(ownerKey));
        _runningNodes.remove(ownerKey);
      }
      if (!_disposed && identical(_attempts[ownerKey], attempt)) {
        _reports[ownerKey] = ServerHealthReport(
          results: results,
          checkedAt: _clock(),
        );
        _flushNotify();
      }
    }
  }

  Future<ServerHealthResult> _probe(
    SubscriptionNode node, {
    required String ownerKey,
    required Object attempt,
  }) async {
    try {
      final sample = await _pingService.measureNode(
        node,
        forceRefresh: true,
        shouldContinue: () =>
            !_disposed && identical(_attempts[ownerKey], attempt),
      );
      if (sample.isReachable) {
        return ServerHealthResult(
          state: ServerHealthState.reachable,
          latencyMs: sample.latencyMs,
          checkedAt: sample.measuredAt,
        );
      }
    } catch (_) {
      // Любой сбой зонда — это «не ответил», а не падение проверки.
    }
    return ServerHealthResult(
      state: ServerHealthState.unreachable,
      checkedAt: _clock(),
    );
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
    _notifyTimer?.cancel();
    _notifyTimer = null;
    _reports.clear();
    _running.clear();
    _runningNodes.clear();
    _attempts.clear();
    super.dispose();
  }
}
