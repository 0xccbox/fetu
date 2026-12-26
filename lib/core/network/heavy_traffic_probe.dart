/// Тяжёлая проба: отличает живой канал от «замерзшего» по объёму скачанного.
///
/// В РФ соединение проходит TCP/TLS-рукопожатие, отдаёт первые 14–24 КБ и
/// замирает без RST/FIN. Лёгкая проба (204-ответ на пустой запрос) через такой
/// канал проходит, поэтому клиент показывает «Подключено» без трафика. Эта
/// проба скачивает не меньше [heavyProbeMinBytes] и падает, если тело не
/// набралось.
///
/// Тяжёлая проба — подтверждение, а не регулярная проверка: 32 КБ на каждый
/// тик монитора здоровья сожгли бы сотни мегабайт в сутки.
library;

import 'package:dio/dio.dart';
import 'package:meta/meta.dart';

import '../constants/diagnostics_constants.dart';
import 'http_connection_pool.dart';
import 'probe_race.dart';

/// Инъектируемая реализация тяжёлой пробы (для тестов, без реальной сети).
typedef HeavyProbeImpl = Future<int> Function(Uri url, Duration timeout);

/// Скачивает не меньше порога байт, чтобы убедиться, что канал не замер.
class HeavyTrafficProbe {
  /// Создаёт пробу.
  ///
  /// [probeImpl] — переопределение транспортного слоя (тесты);
  /// [minBytes] — сколько байт нужно получить для успеха.
  HeavyTrafficProbe({
    @visibleForTesting HeavyProbeImpl? probeImpl,
    int minBytes = DiagnosticsConstants.heavyProbeMinBytes,
  })  : _probeImpl = probeImpl,
        _minBytes = minBytes;

  final HeavyProbeImpl? _probeImpl;
  final int _minBytes;

  /// Сколько байт требуется для успешной пробы.
  int get minBytes => _minBytes;

  /// Проверяет, что через туннель реально проходит объём [minBytes].
  ///
  /// [attempt] позволяет отменить запрос сразу после победы другого кандидата
  /// или истечения внешнего бюджета проверки.
  /// Returns: true, если скачано достаточно байт; false — канал замер,
  /// ответил ошибкой или тело оказалось меньше порога.
  Future<bool> probe(
    Uri url,
    Duration timeout, {
    ProbeAttempt? attempt,
  }) async {
    try {
      final impl = _probeImpl;
      final bytes = impl != null
          ? await impl(url, timeout)
          : await _probeViaConnectionPool(url, timeout, _minBytes, attempt);
      return bytes >= _minBytes;
    } catch (_) {
      // Любой сбой — канал не прошёл тяжёлую пробу.
      return false;
    }
  }

  /// Транспорт через общий пул (правило 3: никаких HttpClient()).
  ///
  /// Ответ не буферизуется целиком: тело читается потоком и обрывается, как
  /// только набрался порог, поэтому заведомо большой ответ не съедает память.
  /// Адрес запроса не логируется (правило 16: в адресах подписки лежат ключи).
  static Future<int> _probeViaConnectionPool(
    Uri url,
    Duration timeout,
    int minBytes,
    ProbeAttempt? attempt,
  ) async {
    final client = HttpConnectionPool.instance.client;
    final cancel = CancelToken();
    attempt?.onCancel(cancel.cancel);
    if (attempt?.isCancelled == true) return 0;
    final stopwatch = Stopwatch()..start();
    try {
      final response = await client.getUri<ResponseBody>(
        url,
        cancelToken: cancel,
        options: Options(
          followRedirects: false,
          connectTimeout: timeout,
          receiveTimeout: timeout,
          sendTimeout: timeout,
          // Старые keep-alive сокеты после переподключения VPN не годятся.
          persistentConnection: false,
          headers: const {'Connection': 'close', 'Range': 'bytes=0-65535'},
          responseType: ResponseType.stream,
          validateStatus: (status) =>
              status == 200 || status == 206 || status == 204,
        ),
      );
      final remaining = timeout - stopwatch.elapsed;
      if (remaining <= Duration.zero) return 0;
      return await _readSample(response.data!.stream, minBytes)
          .timeout(remaining);
    } finally {
      if (!cancel.isCancelled) cancel.cancel();
    }
  }

  static Future<int> _readSample(Stream<List<int>> stream, int minBytes) async {
    var received = 0;
    await for (final chunk in stream) {
      received += chunk.length;
      if (received >= minBytes) break;
    }
    return received;
  }
}
