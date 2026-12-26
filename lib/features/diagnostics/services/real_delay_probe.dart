/// Зонд Real-Delay: сквозная задержка до интернета через туннель.
///
/// Измеряет время HTTP 204-ответа (connectivity-check) через общий
/// пул соединений (AGENTS.md, правило 3): при активном VPN-туннеле
/// запрос проходит через него, и зонд показывает реальную
/// end-to-end задержку, а не ICMP-ping.
library;

import 'package:dio/dio.dart';
import 'package:meta/meta.dart';

import '../../../core/constants/diagnostics_constants.dart';
import '../../../core/network/http_connection_pool.dart';
import '../../../core/network/probe_race.dart';

/// Инъектируемая реализация зонда (для тестов, без реальной сети).
typedef RealDelayProbeImpl = Future<Duration?> Function(
  Uri url,
  Duration timeout,
);

/// Поставщик списка независимых check-URL для зондов задержки и здоровья.
typedef ProbeUrlsProvider = List<Uri> Function();

/// Измеритель Real-Delay.
class RealDelayProbe {
  /// Создаёт зонд.
  ///
  /// [probeImpl] — переопределение транспортного слоя (тесты);
  /// [urlsProvider] — актуальный список URL (подписка + резервные по умолчанию).
  RealDelayProbe({
    @visibleForTesting RealDelayProbeImpl? probeImpl,
    ProbeUrlsProvider? urlsProvider,
  })  : _probeImpl = probeImpl ?? _probeViaConnectionPool,
        _cancellableTransport = probeImpl == null,
        _urlsProvider = urlsProvider ?? defaultUrls;

  final RealDelayProbeImpl _probeImpl;
  final bool _cancellableTransport;
  final ProbeUrlsProvider _urlsProvider;

  /// Независимые конечные точки проверки по умолчанию.
  static List<Uri> defaultUrls() => [
        for (final raw in DiagnosticsConstants.connectivityProbeUrls)
          Uri.parse(raw),
      ];

  /// Выполняет зонд.
  ///
  /// Если [url] передан явно — проверяет только его; если не задан — запускает
  /// гонку по всем независимым URL из [urlsProvider] и возвращает самую быструю
  /// успешную задержку.
  Future<Duration?> probe([Uri? url, Duration? timeout]) {
    final effectiveTimeout = timeout ?? DiagnosticsConstants.realDelayTimeout;
    if (url != null) {
      return _probeImpl(url, effectiveTimeout);
    }
    return probeAny(effectiveTimeout);
  }

  /// Гонка по всем URL из [urlsProvider]: возвращает задержку первого
  /// успешного ответа или `null`, если не ответил ни один хост.
  ///
  /// Кандидаты стартуют по очереди ([probeRaceStagger]), а проигравшие
  /// отменяются после первого ответа — лишние TLS-рукопожатия не остаются
  /// висеть в фоне после каждого замера.
  Future<Duration?> probeAny([Duration? timeout]) {
    final urls = _urlsProvider();
    final effectiveTimeout = timeout ?? DiagnosticsConstants.realDelayTimeout;
    if (urls.isEmpty) {
      return _probeImpl(
        Uri.parse(DiagnosticsConstants.realDelayProbeUrl),
        effectiveTimeout,
      );
    }
    if (urls.length == 1) {
      return _probeCandidate(urls.first, effectiveTimeout, ProbeAttempt());
    }
    return raceProbes<Duration>(
      candidates: urls.length,
      stagger: probeRaceStagger,
      launch: (index, attempt) =>
          _probeCandidate(urls[index], effectiveTimeout, attempt),
      isSuccess: (value) => value != null,
    );
  }

  /// Отменяемый зонд конкретного [url] для внешней гонки [raceProbes].
  Future<Duration?> probeCancellable(
    Uri url,
    Duration timeout,
    ProbeAttempt attempt,
  ) =>
      _probeCandidate(url, timeout, attempt);

  Future<Duration?> _probeCandidate(
    Uri url,
    Duration timeout,
    ProbeAttempt attempt,
  ) =>
      _cancellableTransport
          ? _probeViaConnectionPoolCancellable(url, timeout, attempt)
          : _probeImpl(url, timeout);

  /// Транспорт через общий пул (правило 3: никаких HttpClient()).
  ///
  /// Отменяемый вариант для гонки [probeAny]: [attempt] обрывает запрос
  /// `CancelToken`, когда другой URL уже ответил.
  static Future<Duration?> _probeViaConnectionPoolCancellable(
    Uri url,
    Duration timeout,
    ProbeAttempt attempt,
  ) async {
    final stopwatch = Stopwatch()..start();
    final cancel = CancelToken();
    attempt.onCancel(cancel.cancel);
    if (attempt.isCancelled) return null;
    try {
      await HttpConnectionPool.instance.client.getUri<ResponseBody>(
        url,
        cancelToken: cancel,
        options: Options(
          followRedirects: false,
          responseType: ResponseType.stream,
          connectTimeout: timeout,
          receiveTimeout: timeout,
          sendTimeout: timeout,
          // Зонд не должен переиспользовать старые keep-alive сокеты после переподключения VPN.
          persistentConnection: false,
          headers: const {'Connection': 'close'},
          // Real-Delay-канон: успешным считается ответ 204 No Content.
          validateStatus: (status) => status == 204 || status == 200,
        ),
      );
      return stopwatch.elapsed;
    } on DioException {
      return null;
    } finally {
      if (!cancel.isCancelled) cancel.cancel();
    }
  }

  /// Транспорт через общий пул (правило 3: никаких HttpClient()).
  static Future<Duration?> _probeViaConnectionPool(
    Uri url,
    Duration timeout,
  ) async {
    final stopwatch = Stopwatch()..start();
    final cancel = CancelToken();
    try {
      await HttpConnectionPool.instance.client.getUri<ResponseBody>(
        url,
        cancelToken: cancel,
        options: Options(
          followRedirects: false,
          responseType: ResponseType.stream,
          connectTimeout: timeout,
          receiveTimeout: timeout,
          sendTimeout: timeout,
          // Зонд не должен переиспользовать старые keep-alive сокеты после переподключения VPN.
          persistentConnection: false,
          headers: const {'Connection': 'close'},
          // Real-Delay-канон: успешным считается ответ 204 No Content.
          validateStatus: (status) => status == 204 || status == 200,
        ),
      );
      return stopwatch.elapsed;
    } on DioException {
      return null;
    } finally {
      cancel.cancel();
    }
  }
}
