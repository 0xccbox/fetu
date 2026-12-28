/// Сервис измерения задержки узлов (TCP ping + Real-Delay HTTP 204)
/// с 5-минутным кэшированием (AGENTS.md, правило 22).
library;

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:meta/meta.dart';

import '../../../core/constants/diagnostics_constants.dart';
import '../../../core/constants/server_constants.dart';
import '../../../core/network/http_connection_pool.dart';
import '../../../core/network/probe_race.dart';
import '../../connection/models/server_node.dart' show ProtocolType;
import '../../subscription/models/subscription_node.dart';
import 'endpoint_rtt_cache.dart';

part 'ping_service_probes.dart';

/// Результат замера одного узла.
@immutable
class PingSample {
  /// Создаёт снимок замера.
  const PingSample({
    required this.nodeId,
    required this.latencyMs,
    required this.measuredAt,
    this.jitterMs = 0,
    this.packetLossPercent = 0,
    this.payloadProbePassed = true,
  });

  /// Идентификатор узла.
  final String nodeId;

  /// Измеренная задержка (мс), либо `null` при недоступности.
  final int? latencyMs;

  /// Оценка джиттера (мс).
  final double jitterMs;

  /// Потеря пакетов (%).
  final double packetLossPercent;

  /// Пройдена ли проверка полезной нагрузки >24 КБ (для Real-Delay).
  final bool payloadProbePassed;

  /// Время замера.
  final DateTime measuredAt;

  /// Доступен ли узел.
  bool get isReachable => latencyMs != null && latencyMs! >= 0;
}

/// Инъектируемый TCP-зонд до `(host, port)` (для unit-тестов без сети).
typedef TcpPingProbe = Future<Duration?> Function(
  String host,
  int port,
  Duration timeout,
);

/// TCP-зонд в обход активного VPN-туннеля.
///
/// `true` — порт открылся в обход TUN, `false` — порт недоступен в обход TUN,
/// `null` — платформа не поддерживает обход (допустим fallback на обычный TCP).
typedef BypassTcpPingProbe = Future<bool?> Function(
  String host,
  int port,
  Duration timeout,
);

/// Инъектируемый Real-Delay HTTP 204 зонд через общий HTTP-пул (для тестов).
typedef RealDelay204Probe = Future<Duration?> Function(
  Uri url,
  Duration timeout,
);

/// Инъектируемый источник текущего времени (для детерминированных тестов кэша).
typedef ClockProvider = DateTime Function();

typedef _ProbeKey = ({
  String nodeId,
  String? host,
  String ports,
  bool realDelay,
  bool bypass,
});

/// Измеритель задержек серверов с кэшем на 5 минут.
class PingService {
  /// Создаёт сервис измерения пинга.
  PingService({
    Duration cacheTtl = ServerConstants.pingCacheTtl,
    List<Uri> Function()? probeUrlsProvider,
    @visibleForTesting TcpPingProbe? tcpProbe,
    @visibleForTesting RealDelay204Probe? realDelayProbe,
    @visibleForTesting ClockProvider? clock,
    BypassTcpPingProbe? bypassTcpProbe,
    bool Function()? isTunnelActive,
  })  : _cacheTtl = cacheTtl,
        _probeUrlsProvider = probeUrlsProvider ?? _defaultProbeUrls,
        _tcpProbe = tcpProbe ?? _defaultTcpProbe,
        _realDelayProbe = realDelayProbe ?? _defaultRealDelay204Probe,
        _cancellableRealDelay = realDelayProbe == null,
        _clock = clock ?? DateTime.now,
        _endpointRtt = EndpointRttCache(clock: clock ?? DateTime.now),
        _bypassTcpProbe = bypassTcpProbe,
        _isTunnelActive = isTunnelActive;

  final Duration _cacheTtl;
  final List<Uri> Function() _probeUrlsProvider;
  final TcpPingProbe _tcpProbe;
  final RealDelay204Probe _realDelayProbe;
  final bool _cancellableRealDelay;
  final ClockProvider _clock;
  final EndpointRttCache _endpointRtt;

  /// Зонд TCP-порта в обход TUN: используется только при активном туннеле.
  final BypassTcpPingProbe? _bypassTcpProbe;

  /// Возвращает `true`, когда TUN активен и прямой [Socket.connect] идёт сквозь него.
  final bool Function()? _isTunnelActive;

  /// Активен ли туннель и доступен ли зонд в обход него для TCP-замеров.
  bool get _useBypassTcpProbe =>
      _bypassTcpProbe != null && _isTunnelActive?.call() == true;

  static List<Uri> _defaultProbeUrls() => [
        for (final raw in DiagnosticsConstants.connectivityProbeUrls)
          Uri.parse(raw),
      ];

  final _cache = <_ProbeKey, PingSample>{};
  final _pendingProbes = <_ProbeKey, Object>{};
  int _cacheGeneration = 0;
  DateTime? _lastCachePruneAt;

  /// Число живых записей кэша (для тестов гигиены памяти).
  @visibleForTesting
  int get cachedEntryCount => _cache.length;

  /// Возвращает успешный TCP-замер, если он не старше TTL (5 минут).
  PingSample? getCached(SubscriptionNode node) => _cached(
        (
          nodeId: node.id,
          host: node.primaryAddress,
          ports: _endpointsKey(_tcpEndpoints(node)),
          realDelay: false,
          bypass: _useBypassTcpProbe,
        ),
      );

  PingSample? _cached(_ProbeKey key) {
    final entry = _cache[key];
    if (entry != null && _clock().difference(entry.measuredAt) >= _cacheTtl) {
      _cache.remove(key);
      return null;
    }
    return entry;
  }

  /// Очищает кэш и не сохраняет результаты уже начатых замеров.
  void clearCache() {
    _cacheGeneration++;
    _cache.clear();
    _pendingProbes.clear();
    _endpointRtt.clear();
    _lastCachePruneAt = null;
  }

  /// Удаляет просроченные записи, чтобы кэш не копил старые узлы и адреса
  /// после смены подписки. Не чаще раза в TTL.
  void _pruneExpired(DateTime now) {
    final last = _lastCachePruneAt;
    if (last != null && now.difference(last) < _cacheTtl) return;
    _lastCachePruneAt = now;
    _cache.removeWhere(
      (_, entry) => now.difference(entry.measuredAt) >= _cacheTtl,
    );
  }

  /// Измеряет задержку узла, повторно используя только успешные замеры.
  ///
  /// Если активен туннель и включён [useRealDelayWhenConnected], выполняет
  /// HTTP-зонд; иначе использует TCP-порты узла, а не порт UDP-протокола.
  /// [shouldContinue] останавливает очередь устаревшего замера между пробами.
  Future<PingSample> measureNode(
    SubscriptionNode node, {
    bool forceRefresh = false,
    bool isTunnelActive = false,
    bool useRealDelayWhenConnected = false,
    bool Function()? shouldContinue,
    bool allowBypass = true,
  }) async {
    final host = node.primaryAddress;
    final endpoints = _tcpEndpoints(node);
    final realDelay = isTunnelActive && useRealDelayWhenConnected;
    final useBypass = allowBypass && _useBypassTcpProbe;
    final key = (
      nodeId: node.id,
      host: host,
      ports: _endpointsKey(endpoints),
      realDelay: realDelay,
      bypass: useBypass,
    );
    final generation = _cacheGeneration;
    bool isCurrent() =>
        generation == _cacheGeneration && (shouldContinue?.call() ?? true);

    if (!isCurrent()) return _sample(node, null);
    if (!forceRefresh) {
      final cached = _cached(key);
      if (cached != null) return cached;
    }

    final probe = Object();
    _pendingProbes[key] = probe;
    try {
      final Duration? elapsed;
      if (realDelay) {
        elapsed = (host == null || host.isEmpty) && endpoints.isEmpty
            ? null
            : await probeRealDelay204();
      } else {
        elapsed = endpoints.isEmpty
            ? null
            : node.entries.isNotEmpty
                ? await _probeTcpEndpointsBest(
                    endpoints,
                    isCurrent,
                    forceRefresh: forceRefresh,
                    generation: generation,
                    allowBypass: allowBypass,
                  )
                : await _probeTcpEndpoints(
                    endpoints,
                    isCurrent,
                    forceRefresh: forceRefresh,
                    generation: generation,
                    allowBypass: allowBypass,
                  );
      }
      final sample = _sample(node, elapsed);
      // Только новейшая действующая проба может изменить кэш этого адреса.
      if (identical(_pendingProbes[key], probe) && isCurrent()) {
        if (sample.isReachable) {
          _pruneExpired(sample.measuredAt);
          _cache[key] = sample;
        } else {
          // Следующее явное нажатие должно повторить неудавшийся замер.
          _cache.remove(key);
        }
      }
      return sample;
    } finally {
      if (identical(_pendingProbes[key], probe)) _pendingProbes.remove(key);
    }
  }

  /// Параллельно измеряет список узлов [nodes] с ограничением параллелизма.
  /// Ключ — исходный объект узла, так как ID может повторяться в подписке.
  /// При отмене через [shouldContinue] возвращает уже полученные результаты.
  Future<Map<SubscriptionNode, PingSample>> measureAll(
    List<SubscriptionNode> nodes, {
    bool forceRefresh = false,
    bool Function()? shouldContinue,
  }) async {
    final results = Map<SubscriptionNode, PingSample>.identity();
    if (nodes.isEmpty) return results;

    final generation = _cacheGeneration;
    bool isCurrent() =>
        generation == _cacheGeneration && (shouldContinue?.call() ?? true);
    var cursor = 0;
    final workersCount = nodes.length < ServerConstants.maxConcurrentProbes
        ? nodes.length
        : ServerConstants.maxConcurrentProbes;

    Future<void> worker() async {
      while (cursor < nodes.length && isCurrent()) {
        final node = nodes[cursor++];
        final sample = await measureNode(
          node,
          forceRefresh: forceRefresh,
          shouldContinue: isCurrent,
        );
        if (isCurrent()) results[node] = sample;
      }
    }

    await Future.wait([
      for (var i = 0; i < workersCount; i++) worker(),
    ]);
    return results;
  }

  /// Выполняет сквозной HTTP 204 зонд по независимым check-URL через пул соединений.
  ///
  /// Кандидаты стартуют по очереди ([probeRaceStagger]), а проигравшие
  /// отменяются после первого ответа: гонка не оставляет лишних соединений.
  Future<Duration?> probeRealDelay204() {
    final urls = _probeUrlsProvider();
    if (urls.isEmpty) {
      return _runRealDelayCandidate(
        Uri.parse(DiagnosticsConstants.realDelayProbeUrl),
        ServerConstants.realDelayTimeout,
        ProbeAttempt(),
      );
    }
    if (urls.length == 1) {
      return _runRealDelayCandidate(
        urls.first,
        ServerConstants.realDelayTimeout,
        ProbeAttempt(),
      );
    }
    return raceProbes<Duration>(
      candidates: urls.length,
      stagger: probeRaceStagger,
      launch: (index, attempt) => _runRealDelayCandidate(
        urls[index],
        ServerConstants.realDelayTimeout,
        attempt,
      ),
      isSuccess: (value) => value != null,
    );
  }

  static List<({String host, int port})> _tcpEndpoints(SubscriptionNode node) {
    final seen = <String>{};
    final result = <({String host, int port})>[];
    for (final target in _tcpTargets(node)) {
      if (seen.add('${target.host}:${target.port}')) {
        result.add((host: target.host, port: target.port));
      }
    }
    return result;
  }

  static List<({ProtocolType type, String host, int port})> _tcpTargets(
    SubscriptionNode node,
  ) {
    final fallbackHost = _nonEmptyHost(node.primaryAddress);
    final tcp = node.protocols
        .where((p) => p.protocolType?.isTcp == true)
        .toList()
      ..sort((a, b) => a.priority.compareTo(b.priority));
    final entries = node.entries;
    if (entries.isNotEmpty) {
      final result = <({ProtocolType type, String host, int port})>[];
      for (final entry in entries) {
        for (final protocol in tcp) {
          final type = protocol.protocolType;
          if (type == null) continue;
          final host =
              _nonEmptyHost(protocol.address) ?? _nonEmptyHost(entry.address);
          if (host == null) continue;
          final port = entry.portFor(protocol.type) ?? protocol.port;
          if (port < 1 || port > 65535) continue;
          result.add((type: type, host: host, port: port));
        }
      }
      return result;
    }
    final result = <({ProtocolType type, String host, int port})>[];
    for (final protocol in tcp) {
      final type = protocol.protocolType;
      if (type == null || protocol.port < 1 || protocol.port > 65535) continue;
      final host = _nonEmptyHost(protocol.address) ?? fallbackHost;
      if (host == null) continue;
      result.add((type: type, host: host, port: protocol.port));
    }
    return result;
  }

  static String? _nonEmptyHost(String? raw) {
    final trimmed = raw?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  static String _endpointsKey(List<({String host, int port})> endpoints) =>
      [for (final e in endpoints) '${e.host}:${e.port}'].join(',');

  /// Есть ли у узла хотя бы один TCP-порт для handshake-зонда.
  static bool hasTcpPorts(SubscriptionNode node) =>
      _tcpTargets(node).isNotEmpty;

  /// Параллельно замеряет TCP-задержку каждого поддерживаемого TCP-протокола [node].
  ///
  /// Возвращает карту `ProtocolType -> rttMs` только для доступных портов.
  Future<Map<ProtocolType, int>> measureProtocols(
    SubscriptionNode node, {
    Duration timeout = ServerConstants.protocolProbeTimeout,
    bool forceRefresh = false,
  }) async {
    final targets = _tcpTargets(node);
    if (targets.isEmpty) return const <ProtocolType, int>{};

    final endpointsByKey = <String, ({String host, int port})>{};
    for (final target in targets) {
      endpointsByKey.putIfAbsent(
        '${target.host}:${target.port}',
        () => (host: target.host, port: target.port),
      );
    }
    if (endpointsByKey.isEmpty) return const <ProtocolType, int>{};

    final generation = _cacheGeneration;
    final endpointRtts = <String, int>{};
    await Future.wait([
      for (final entry in endpointsByKey.entries)
        _probeTcpEndpoint(
          entry.value.host,
          entry.value.port,
          timeout,
          forceRefresh: forceRefresh,
          generation: generation,
        ).then((elapsed) {
          if (elapsed != null) endpointRtts[entry.key] = elapsed.inMilliseconds;
        }).catchError((Object _) {}),
    ]);
    if (endpointRtts.isEmpty) return const <ProtocolType, int>{};

    final result = <ProtocolType, int>{};
    for (final target in targets) {
      final rtt = endpointRtts['${target.host}:${target.port}'];
      if (rtt != null) {
        final prev = result[target.type];
        if (prev == null || rtt < prev) {
          result[target.type] = rtt;
        }
      }
    }
    return Map.unmodifiable(result);
  }

  /// Замеряет TCP-каналы списка [nodes] с ограничением параллельных сокетов.
  Future<List<Map<ProtocolType, int>>> measureProtocolsAll(
    List<SubscriptionNode> nodes, {
    Duration timeout = ServerConstants.protocolProbeTimeout,
    bool forceRefresh = false,
  }) async {
    final results = List<Map<ProtocolType, int>>.filled(
      nodes.length,
      const <ProtocolType, int>{},
    );
    if (nodes.isEmpty) return results;
    var nextIndex = 0;
    final workers = nodes.length < ServerConstants.maxConcurrentProbes
        ? nodes.length
        : ServerConstants.maxConcurrentProbes;
    Future<void> worker() async {
      while (true) {
        final i = nextIndex++;
        if (i >= nodes.length) return;
        results[i] = await measureProtocols(
          nodes[i],
          timeout: timeout,
          forceRefresh: forceRefresh,
        ).catchError((Object _) => const <ProtocolType, int>{});
      }
    }

    await Future.wait([for (var i = 0; i < workers; i++) worker()]);
    return results;
  }

  PingSample _sample(SubscriptionNode node, Duration? elapsed) => PingSample(
        nodeId: node.id,
        latencyMs: elapsed?.inMilliseconds,
        // Одно TCP-рукопожатие не измеряет джиттер; не подменяем его
        // производной от задержки, чтобы рейтинг не считал один сигнал дважды.
        jitterMs: 0,
        packetLossPercent: elapsed == null ? 100 : 0,
        payloadProbePassed: elapsed != null,
        measuredAt: _clock(),
      );
}
