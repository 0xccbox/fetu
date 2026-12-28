part of 'ruleset_cache_manager.dart';

/// Загружает набор по HTTPS. Каждый переход проверяется до отправки запроса.
Future<RuleSetDownload?> _downloadRuleSet(
  Uri source,
  String? etag,
  int maxBytes,
) async {
  var current = source;
  final visited = {source};
  const redirectStatuses = {301, 302, 303, 307, 308};
  for (var redirects = 0;; redirects++) {
    final cancel = CancelToken();
    try {
      final response =
          await HttpConnectionPool.instance.client.getUri<ResponseBody>(
        current,
        cancelToken: cancel,
        options: Options(
          responseType: ResponseType.stream,
          followRedirects: false,
          maxRedirects: 0,
          receiveTimeout: SubscriptionConstants.srsDownloadTimeout,
          validateStatus: (_) => true,
          headers: {
            if (current == source && etag != null) 'If-None-Match': etag,
          },
        ),
      );
      final status = response.statusCode ?? 0;
      if (redirectStatuses.contains(status)) {
        final location = response.headers['location']?.singleOrNull?.trim();
        if (redirects >= NetworkConstants.maxRedirects ||
            location == null ||
            location.isEmpty) {
          return null;
        }
        final next = _parseSource(current.resolve(location).toString());
        // Редирект допустим только в пределах того же origin: иначе чужой
        // сервер мог бы увести загрузку на произвольный HTTPS-хост.
        if (next == null || next.origin != source.origin) return null;
        if (!visited.add(next)) return null;
        current = next;
        continue;
      }
      if (status == 304 && current == source && etag != null) {
        return const RuleSetDownload(statusCode: 304);
      }
      final body = response.data;
      if (status != 200 || body == null) return null;
      return RuleSetDownload(
        statusCode: status,
        bytes: await readBoundedBody(body, maxBytes),
        etag: current == source ? response.headers['etag']?.singleOrNull : null,
      );
    } on DioException {
      return null;
    } on FormatException {
      return null;
    } finally {
      // Dio может начать читать сетевой поток до того, как к нему
      // подключится потребитель. Прерываем чтение и при раннем выходе.
      cancel.cancel();
    }
  }
}
