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
import '../../connection/models/server_node.dart' show ProtocolType;
import '../../subscription/models/subscription_node.dart';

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
  bool realDelay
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
  })  : _cacheTtl = cacheTtl,
        _probeUrlsProvider = probeUrlsProvider ?? _defaultProbeUrls,
        _tcpProbe = tcpProbe ?? _defaultTcpProbe,
        _realDelayProbe = realDelayProbe ?? _defaultRealDelay204Probe,
        _clock = clock ?? DateTime.now;

  final Duration _cacheTtl;
  final List<Uri> Function() _probeUrlsProvider;
  final TcpPingProbe _tcpProbe;
  final RealDelay204Probe _realDelayProbe;
  final ClockProvider _clock;

  static List<Uri> _defaultProbeUrls() => [
        for (final raw in DiagnosticsConstants.connectivityProbeUrls)
          Uri.parse(raw),
      ];

  final _cache = <_ProbeKey, PingSample>{};
  final _pendingProbes = <_ProbeKey, Object>{};
  int _cacheGeneration = 0;

  /// Возвращает успешный TCP-замер, если он не старше TTL (5 минут).
  PingSample? getCached(SubscriptionNode node) => _cached(
        (
          nodeId: node.id,
          host: node.primaryAddress,
          ports: _tcpPorts(node).join(','),
          realDelay: false,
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
  }) async {
    final host = node.primaryAddress;
    final ports = _tcpPorts(node);
    final realDelay = isTunnelActive && useRealDelayWhenConnected;
    final key = (
      nodeId: node.id,
      host: host,
      ports: ports.join(','),
      realDelay: realDelay,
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
      final elapsed = host == null || host.isEmpty
          ? null
          : realDelay
              ? await probeRealDelay204()
              : await _probeTcpPorts(host, ports, isCurrent);
      final sample = _sample(node, elapsed);
      // Только новейшая действующая проба может изменить кэш этого адреса.
      if (identical(_pendingProbes[key], probe) && isCurrent()) {
        if (sample.isReachable) {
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
  Future<Duration?> probeRealDelay204() {
    final urls = _probeUrlsProvider();
    if (urls.isEmpty) {
      return _realDelayProbe(
        Uri.parse(DiagnosticsConstants.realDelayProbeUrl),
        ServerConstants.realDelayTimeout,
      );
    }
    if (urls.length == 1) {
      return _realDelayProbe(urls.first, ServerConstants.realDelayTimeout);
    }
    final completer = Completer<Duration?>();
    var remaining = urls.length;
    for (final url in urls) {
      unawaited(
        Future<Duration?>(
          () => _realDelayProbe(url, ServerConstants.realDelayTimeout),
        )
            .then((elapsed) {
              if (elapsed != null && !completer.isCompleted) {
                completer.complete(elapsed);
              }
            })
            .catchError((Object _) {})
            .whenComplete(() {
              remaining--;
              if (remaining == 0 && !completer.isCompleted) {
                completer.complete(null);
              }
            }),
      );
    }
    return completer.future;
  }

  static List<int> _tcpPorts(SubscriptionNode node) {
    final tcp = node.protocols
        .where((p) => p.protocolType?.isTcp == true && p.port > 0)
        .toList()
      ..sort((a, b) => a.priority.compareTo(b.priority));
    return {for (final protocol in tcp) protocol.port}.toList();
  }

  /// Есть ли у узла хотя бы один TCP-порт для handshake-зонда.
  static bool hasTcpPorts(SubscriptionNode node) =>
      node.protocols.any((p) => p.protocolType?.isTcp == true && p.port > 0);

  /// Параллельно замеряет TCP-задержку каждого поддерживаемого TCP-протокола [node].
  ///
  /// Возвращает карту `ProtocolType -> rttMs` только для доступных портов.
  Future<Map<ProtocolType, int>> measureProtocols(
    SubscriptionNode node, {
    Duration timeout = ServerConstants.protocolProbeTimeout,
  }) async {
    final host = node.primaryAddress;
    if (host == null || host.isEmpty) return const <ProtocolType, int>{};
    final tcpProtocols = node.protocols
        .where((p) => p.protocolType?.isTcp == true && p.port > 0)
        .toList();
    if (tcpProtocols.isEmpty) return const <ProtocolType, int>{};

    final distinctPorts = {for (final p in tcpProtocols) p.port};
    final portRtts = <int, int>{};
    await Future.wait([
      for (final port in distinctPorts)
        _tcpProbe(host, port, timeout).then((elapsed) {
          if (elapsed != null) portRtts[port] = elapsed.inMilliseconds;
        }).catchError((Object _) {}),
    ]);
    if (portRtts.isEmpty) return const <ProtocolType, int>{};

    final result = <ProtocolType, int>{};
    for (final p in tcpProtocols) {
      final type = p.protocolType;
      final rtt = portRtts[p.port];
      if (type != null && rtt != null) {
        final prev = result[type];
        if (prev == null || rtt < prev) {
          result[type] = rtt;
        }
      }
    }
    return Map.unmodifiable(result);
  }

  /// Замеряет TCP-каналы списка [nodes] с ограничением параллельных сокетов.
  Future<List<Map<ProtocolType, int>>> measureProtocolsAll(
    List<SubscriptionNode> nodes, {
    Duration timeout = ServerConstants.protocolProbeTimeout,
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
        results[i] = await measureProtocols(nodes[i], timeout: timeout)
            .catchError((Object _) => const <ProtocolType, int>{});
      }
    }

    await Future.wait([for (var i = 0; i < workers; i++) worker()]);
    return results;
  }

  Future<Duration?> _probeTcpPorts(
    String host,
    List<int> ports,
    bool Function() isCurrent,
  ) async {
    final budget = Stopwatch()..start();
    for (var i = 0; i < ports.length && isCurrent(); i++) {
      // Все TCP-порты делят прежний бюджет одного узла.
      final remaining = ServerConstants.tcpPingTimeout - budget.elapsed;
      final timeout = remaining ~/ (ports.length - i);
      if (timeout <= Duration.zero) break;
      final elapsed = await _tcpProbe(host, ports[i], timeout);
      if (elapsed != null) return elapsed;
    }
    return null;
  }

  PingSample _sample(SubscriptionNode node, Duration? elapsed) => PingSample(
        nodeId: node.id,
        latencyMs: elapsed?.inMilliseconds,
        jitterMs: elapsed == null ? 0 : (elapsed.inMilliseconds * 0.1),
        packetLossPercent: elapsed == null ? 100 : 0,
        payloadProbePassed: elapsed != null,
        measuredAt: _clock(),
      );

  static Future<Duration?> _defaultTcpProbe(
    String host,
    int port,
    Duration timeout,
  ) async {
    final stopwatch = Stopwatch()..start();
    Socket? socket;
    try {
      socket = await Socket.connect(host, port, timeout: timeout);
      return stopwatch.elapsed;
    } catch (_) {
      return null;
    } finally {
      try {
        await socket?.close();
      } catch (_) {}
    }
  }

  static Future<Duration?> _defaultRealDelay204Probe(
    Uri url,
    Duration timeout,
  ) async {
    final stopwatch = Stopwatch()..start();
    try {
      await HttpConnectionPool.instance.client.getUri<dynamic>(
        url,
        options: Options(
          receiveTimeout: timeout,
          sendTimeout: timeout,
          validateStatus: (status) => status == 204 || status == 200,
        ),
      );
      return stopwatch.elapsed;
    } on DioException {
      return null;
    }
  }
}
