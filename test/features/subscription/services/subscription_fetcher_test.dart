import 'package:dio/dio.dart';
import 'package:fetu/features/subscription/services/subscription_fetcher.dart';
import 'package:flutter_test/flutter_test.dart';

Response<String> _response(
  String url,
  int statusCode, {
  String data = '',
  Map<String, List<String>> headers = const <String, List<String>>{},
}) =>
    Response<String>(
      requestOptions: RequestOptions(path: url),
      statusCode: statusCode,
      data: data,
      headers: Headers.fromMap(headers),
    );

void main() {
  group('SubscriptionHttpFetcher', () {
    test('повторяет запрос при сетевой ошибке и успешно загружает', () async {
      var calls = 0;
      final sleeps = <Duration>[];
      final fetcher = SubscriptionHttpFetcher(
        sleep: (delay) async => sleeps.add(delay),
        httpGet: (url, _) async {
          calls++;
          if (calls < 2) {
            throw DioException(
              requestOptions: RequestOptions(path: url),
              type: DioExceptionType.connectionTimeout,
            );
          }
          return _response(url, 200, data: '{"version":2}');
        },
      );

      final result = await fetcher.fetch('https://primary.example/sub/tok');

      expect(calls, 2);
      expect(sleeps, hasLength(1));
      expect(result.body, '{"version":2}');
      expect(result.resolvedUrl, 'https://primary.example/sub/tok');
    });

    test('переходит на fallback URL при недоступности основного домена',
        () async {
      final requested = <String>[];
      final fetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        maxAttemptsPerUrl: 2,
        httpGet: (url, _) async {
          requested.add(url);
          if (url.startsWith('https://primary.example')) {
            return _response(url, 503);
          }
          return _response(url, 200, data: 'ok');
        },
      );

      final result = await fetcher.fetch(
        'https://primary.example/sub/tok',
        fallbackUrls: const ['https://backup.example/sub/tok'],
      );

      expect(requested, [
        'https://primary.example/sub/tok',
        'https://primary.example/sub/tok',
        'https://backup.example/sub/tok',
      ]);
      expect(result.body, 'ok');
      expect(result.resolvedUrl, 'https://backup.example/sub/tok');
    });

    test('учитывает Retry-After (с ограничением максимума) на 429/503',
        () async {
      final sleeps = <Duration>[];
      var calls = 0;
      final fetcher = SubscriptionHttpFetcher(
        sleep: (delay) async => sleeps.add(delay),
        httpGet: (url, _) async {
          calls++;
          if (calls == 1) {
            return _response(
              url,
              429,
              headers: {
                'retry-after': ['30'],
              },
            );
          }
          return _response(url, 200, data: 'ok');
        },
      );

      final result = await fetcher.fetch('https://primary.example/sub/tok');

      expect(result.body, 'ok');
      expect(sleeps.single, const Duration(seconds: 5));
    });

    test(
        'разбирает заголовки Fallback-Url и New-Domain и отсекает небезопасные',
        () async {
      final fetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        httpGet: (url, _) async => _response(
          url,
          200,
          data: 'ok',
          headers: {
            'fallback-url': ['https://mirror.example/sub/tok?x=1'],
            'new-domain': ['new.example'],
          },
        ),
      );

      final result = await fetcher.fetch('https://old.example/sub/tok?a=1');

      expect(result.fallbackUrls, ['https://mirror.example/sub/tok?x=1']);
      expect(result.newDomainUrl, 'https://new.example/sub/tok?a=1');

      final unsafeFetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        httpGet: (url, _) async => _response(
          url,
          200,
          data: 'ok',
          headers: {
            'fallback-url': ['http://insecure.example/sub/tok'],
            'new-domain': ['evil.example/path'],
          },
        ),
      );
      final unsafeResult = await unsafeFetcher.fetch('https://old.example/sub');
      expect(unsafeResult.fallbackUrls, isEmpty);
      expect(unsafeResult.newDomainUrl, isNull);
    });

    test('403 не пробует fallback и классифицируется как accessDenied',
        () async {
      final requested = <String>[];
      final fetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        httpGet: (url, _) async {
          requested.add(url);
          return _response(url, 403);
        },
      );

      await expectLater(
        fetcher.fetch(
          'https://primary.example/sub/tok',
          fallbackUrls: const ['https://backup.example/sub/tok'],
        ),
        throwsA(
          isA<SubscriptionFetchException>().having(
            (e) => e.kind,
            'kind',
            SubscriptionFetchErrorKind.accessDenied,
          ),
        ),
      );
      expect(requested, ['https://primary.example/sub/tok']);
    });

    test('404 и пустое тело классифицируются корректно', () async {
      final notFoundFetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        httpGet: (url, _) async => _response(url, 404),
      );
      await expectLater(
        notFoundFetcher.fetch('https://primary.example/sub/tok'),
        throwsA(
          isA<SubscriptionFetchException>().having(
            (e) => e.kind,
            'kind',
            SubscriptionFetchErrorKind.notFound,
          ),
        ),
      );

      final emptyFetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        maxAttemptsPerUrl: 2,
        httpGet: (url, _) async => _response(url, 200, data: '   '),
      );
      await expectLater(
        emptyFetcher.fetch('https://primary.example/sub/tok'),
        throwsA(
          isA<SubscriptionFetchException>().having(
            (e) => e.kind,
            'kind',
            SubscriptionFetchErrorKind.serverError,
          ),
        ),
      );
    });

    test('передаёт заголовки устройства (HWID) в запросе подписки', () async {
      Map<String, dynamic>? sentHeaders;
      final fetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        headersProvider: () async =>
            {'x-hwid': 'abc123', 'x-device-os': 'Android'},
        httpGet: (url, options) async {
          sentHeaders = options.headers;
          return _response(url, 200, data: '{"version":2}');
        },
      );

      await fetcher.fetch('https://primary.example/sub/tok');

      expect(sentHeaders?['x-hwid'], 'abc123');
      expect(sentHeaders?['x-device-os'], 'Android');
    });

    test('сбой поставщика заголовков не ломает загрузку', () async {
      final fetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        headersProvider: () async => throw StateError('no storage'),
        httpGet: (url, _) async => _response(url, 200, data: '{"version":2}'),
      );

      final result = await fetcher.fetch('https://primary.example/sub/tok');
      expect(result.body, '{"version":2}');
    });

    test('разбирает заголовок Profile-Update-Interval (часы в секунды)',
        () async {
      final fetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        httpGet: (url, _) async => _response(
          url,
          200,
          data: 'ok',
          headers: {
            'profile-update-interval': ['3'],
          },
        ),
      );

      final result = await fetcher.fetch('https://primary.example/sub/tok');
      expect(result.profileUpdateIntervalSeconds, 10800);

      final fractionalFetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        httpGet: (url, _) async => _response(
          url,
          200,
          data: 'ok',
          headers: {
            'profile-update-interval': ['0.5'],
          },
        ),
      );
      final fractional =
          await fractionalFetcher.fetch('https://primary.example/sub/tok');
      expect(fractional.profileUpdateIntervalSeconds, 1800);

      final invalidFetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        httpGet: (url, _) async => _response(
          url,
          200,
          data: 'ok',
          headers: {
            'profile-update-interval': ['-2'],
          },
        ),
      );
      final invalid =
          await invalidFetcher.fetch('https://primary.example/sub/tok');
      expect(invalid.profileUpdateIntervalSeconds, isNull);
    });
  });
}
