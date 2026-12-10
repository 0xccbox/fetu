/// Зонд Real-Delay: сквозная задержка до интернета через туннель.
///
/// Измеряет время HTTP 204-ответа (connectivity-check) через общий
/// пул соединений (AGENTS.md, правило 3): при активном VPN-туннеле
/// запрос проходит через него, и зонд показывает реальную
/// end-to-end задержку, а не ICMP-ping.
library;

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:meta/meta.dart';

import '../../../core/constants/diagnostics_constants.dart';
import '../../../core/network/http_connection_pool.dart';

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
        _urlsProvider = urlsProvider ?? defaultUrls;

  final RealDelayProbeImpl _probeImpl;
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
      return _probeImpl(urls.first, effectiveTimeout);
    }
    final completer = Completer<Duration?>();
    var remaining = urls.length;
    for (final candidate in urls) {
      unawaited(
        Future<Duration?>(() => _probeImpl(candidate, effectiveTimeout))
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
