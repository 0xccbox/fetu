part of 'ping_service.dart';

/// Сетевые примитивы [PingService]: TCP-рукопожатия и Real-Delay зонды.
extension _PingServiceProbes on PingService {
  /// Короткоживущий кэш TCP-рукопожатия до `host:port`.
  Future<Duration?> _probeTcpEndpoint(
    String host,
    int port,
    Duration timeout, {
    required bool forceRefresh,
    required int generation,
    bool allowBypass = true,
  }) async {
    final useBypass = allowBypass && _useBypassTcpProbe;
    final key = useBypass ? 'bypass:$host:$port' : 'direct:$host:$port';
    if (!forceRefresh) {
      final cached = _endpointRtt.get(key);
      if (cached != null) return cached;
    }
    final elapsed = await _measureTcpRtt(
      host,
      port,
      timeout,
      allowBypass: allowBypass,
    );
    if (elapsed != null) {
      if (generation == _cacheGeneration) {
        _endpointRtt.put(key, elapsed);
      }
    } else {
      // Неудачное рукопожатие не должно маскироваться старым успехом.
      _endpointRtt.remove(key);
    }
    return elapsed;
  }

  /// Замеряет RTT TCP-порта: при активном TUN — в обход туннеля, иначе напрямую.
  ///
  /// Если обход вернул `false`, порт честно недоступен — повторный `Socket.connect`
  /// сквозь TUN дал бы ложный успех. Fallback на [_tcpProbe] допустим только
  /// при `null` (платформа не поддерживает обход).
  Future<Duration?> _measureTcpRtt(
    String host,
    int port,
    Duration timeout, {
    bool allowBypass = true,
  }) async {
    final bypass = _bypassTcpProbe;
    if (allowBypass && bypass != null && _isTunnelActive?.call() == true) {
      final stopwatch = Stopwatch()..start();
      final opened = await bypass(host, port, timeout);
      if (opened != null) {
        return opened ? stopwatch.elapsed : null;
      }
    }
    return _tcpProbe(host, port, timeout);
  }

  Future<Duration?> _probeTcpEndpoints(
    List<({String host, int port})> endpoints,
    bool Function() isCurrent, {
    required bool forceRefresh,
    required int generation,
    bool allowBypass = true,
  }) async {
    final budget = Stopwatch()..start();
    for (var i = 0; i < endpoints.length && isCurrent(); i++) {
      // Все TCP-порты делят прежний бюджет одного узла.
      final remaining = ServerConstants.tcpPingTimeout - budget.elapsed;
      final timeout = remaining ~/ (endpoints.length - i);
      if (timeout <= Duration.zero) break;
      final endpoint = endpoints[i];
      final elapsed = await _probeTcpEndpoint(
        endpoint.host,
        endpoint.port,
        timeout,
        forceRefresh: forceRefresh,
        generation: generation,
        allowBypass: allowBypass,
      );
      if (elapsed != null) return elapsed;
    }
    return null;
  }

  /// Замеряет все двери узла параллельно и возвращает лучший (минимальный) RTT.
  ///
  /// Для узлов без дверей остаётся прежний порядок «первый живой протокол»,
  /// чтобы пинг не ждал заведомо более медленный CDN-канал.
  Future<Duration?> _probeTcpEndpointsBest(
    List<({String host, int port})> endpoints,
    bool Function() isCurrent, {
    required bool forceRefresh,
    required int generation,
    bool allowBypass = true,
  }) async {
    if (endpoints.isEmpty) return null;
    final results = await Future.wait<Duration?>([
      for (final endpoint in endpoints)
        _probeTcpEndpoint(
          endpoint.host,
          endpoint.port,
          ServerConstants.tcpPingTimeout,
          forceRefresh: forceRefresh,
          generation: generation,
          allowBypass: allowBypass,
        ).catchError((Object _) => null),
    ]);
    if (!isCurrent()) return null;
    Duration? best;
    for (final elapsed in results) {
      if (elapsed == null) continue;
      if (best == null || elapsed < best) best = elapsed;
    }
    return best;
  }

  /// Запускает кандидата Real-Delay зонда с поддержкой отмены.
  Future<Duration?> _runRealDelayCandidate(
    Uri url,
    Duration timeout,
    ProbeAttempt attempt,
  ) =>
      _cancellableRealDelay
          ? _realDelay204Cancellable(url, timeout, attempt)
          : _realDelayProbe(url, timeout);
}

Future<Duration?> _defaultTcpProbe(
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

Future<Duration?> _defaultRealDelay204Probe(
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

/// Отменяемый вариант зонда для гонки [PingService.probeRealDelay204]:
/// проигравший запрос обрывается `CancelToken`, не дожидаясь таймаута.
Future<Duration?> _realDelay204Cancellable(
  Uri url,
  Duration timeout,
  ProbeAttempt attempt,
) async {
  final stopwatch = Stopwatch()..start();
  final cancel = CancelToken();
  attempt.onCancel(cancel.cancel);
  if (attempt.isCancelled) return null;
  try {
    await HttpConnectionPool.instance.client.getUri<dynamic>(
      url,
      cancelToken: cancel,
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
