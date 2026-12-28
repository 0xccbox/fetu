import 'package:dio/dio.dart';
import 'package:fetu/core/constants/network_constants.dart';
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

    test('отменённый запрос не повторяется даже с типом unknown', () async {
      var calls = 0;
      final cancel = CancelToken()..cancel('user cancelled');
      final fetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        httpGet: (url, _) async {
          calls++;
          throw DioException(
            requestOptions: RequestOptions(path: url, cancelToken: cancel),
            type: DioExceptionType.unknown,
          );
        },
      );

      await expectLater(
        fetcher.fetch('https://primary.example/sub/tok'),
        throwsA(isA<SubscriptionFetchException>()),
      );

      expect(calls, 1);
    });

    test('общий дедлайн прекращает повторы и не ждёт сверх лимита (B38)',
        () async {
      var calls = 0;
      final sleeps = <Duration>[];
      final fetcher = SubscriptionHttpFetcher(
        totalTimeout: const Duration(seconds: 10),
        maxAttemptsPerUrl: 5,
        sleep: (delay) async => sleeps.add(delay),
        httpGet: (url, _) async {
          calls++;
          return _response(
            url,
            503,
            headers: {
              'retry-after': ['4'],
            },
          );
        },
      );

      final result = fetcher.fetch('https://primary.example/sub/tok');

      await expectLater(result, throwsA(isA<SubscriptionFetchException>()));
      // Две паузы по 4 с (8 с) и три запроса; третья пауза уже не влезла бы.
      expect(calls, 3);
      expect(sleeps, hasLength(2));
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

    test('принимает HTTPS-зеркала без смены адреса по New-Domain', () async {
      final fetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        httpGet: (url, _) async => _response(
          url,
          200,
          data: 'ok',
          headers: {
            'fallback-url': ['https://old.example/mirror/tok?x=1'],
            'new-domain': ['new.example'],
          },
        ),
      );

      final result = await fetcher.fetch('https://old.example/sub/tok?a=1');

      expect(result.fallbackUrls, ['https://old.example/mirror/tok?x=1']);
      expect(result.resolvedUrl, 'https://old.example/sub/tok?a=1');

      final unsafeFetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        httpGet: (url, _) async => _response(
          url,
          200,
          data: 'ok',
          headers: {
            'fallback-url': ['https://unapproved.example/sub/tok'],
            'new-domain': ['evil.example/path'],
          },
        ),
      );
      final unsafeResult = await unsafeFetcher.fetch('https://old.example/sub');
      expect(unsafeResult.fallbackUrls, isEmpty);
    });

    test('адрес с userinfo отвергается до запроса, редирект не выполняется',
        () async {
      final requested = <String>[];
      final fetcher = SubscriptionHttpFetcher(
        httpGet: (url, options) async {
          requested.add(url);
          expect(options.followRedirects, isFalse);
          return _response(
            url,
            308,
            headers: {
              'location': ['https://mirror.example/sub'],
            },
          );
        },
      );
      await expectLater(
        fetcher.fetch('https://user@primary.example/sub'),
        throwsA(isA<SubscriptionFetchException>()),
      );
      expect(requested, isEmpty);
      await expectLater(
        fetcher.fetch('https://primary.example/sub'),
        throwsA(isA<SubscriptionFetchException>()),
      );
      expect(requested, ['https://primary.example/sub']);
    });

    test('отклоняет плохой порт зеркала и сохраняет полученную подписку',
        () async {
      final fetcher = SubscriptionHttpFetcher(
        httpGet: (url, _) async => _response(
          url,
          200,
          data: 'ok',
          headers: {
            'fallback-url': [
              'https://primary.example:999999999999999999999999999/sub',
            ],
          },
        ),
      );
      final result = await fetcher.fetch('https://primary.example/sub');
      expect(result.body, 'ok');
      expect(result.fallbackUrls, isEmpty);
    });

    test('проходит относительный и абсолютный переходы того же HTTPS-источника',
        () async {
      final requested = <String>[];
      final fetcher = SubscriptionHttpFetcher(
        httpGet: (url, options) async {
          expect(options.followRedirects, isFalse);
          requested.add(url);
          return switch (Uri.parse(url).path) {
            '/sub/start' => _response(
                url,
                302,
                headers: {
                  'location': ['next?profile=sample'],
                },
              ),
            '/sub/next' => _response(
                url,
                308,
                headers: {
                  'location': ['https://PRIMARY.example:443/final#preview'],
                },
              ),
            _ => _response(url, 200, data: 'ok'),
          };
        },
      );
      final result = await fetcher.fetch('https://primary.example/sub/start');
      expect(requested, [
        'https://primary.example/sub/start',
        'https://primary.example/sub/next?profile=sample',
        'https://primary.example/final',
      ]);
      expect(result.resolvedUrl, requested.last);
    });

    test('проверяет каждый переход на схему, хост, порт и userinfo', () async {
      for (final location in [
        'http://primary.example/final',
        '//external.example/final',
        'https://primary.example:443/final',
        'https://primary.example:999999999999999999999999999/final',
        'https://user@primary.example:8443/final',
      ]) {
        final requested = <String>[];
        final fetcher = SubscriptionHttpFetcher(
          httpGet: (url, _) async {
            requested.add(url);
            return _response(
              url,
              307,
              headers: {
                'location': [requested.length == 1 ? '/next' : location],
              },
            );
          },
        );
        await expectLater(
          fetcher.fetch('https://primary.example:8443/start'),
          throwsA(isA<SubscriptionFetchException>()),
        );
        expect(requested, [
          'https://primary.example:8443/start',
          'https://primary.example:8443/next',
        ]);
      }
    });

    test('останавливает бесконечную цепочку переходов одного источника',
        () async {
      var calls = 0;
      final fetcher = SubscriptionHttpFetcher(
        httpGet: (url, _) async => _response(
          url,
          301,
          headers: {
            'location': ['/next/${++calls}'],
          },
        ),
      );
      await expectLater(
        fetcher.fetch('https://primary.example/start'),
        throwsA(isA<SubscriptionFetchException>()),
      );
      expect(calls, NetworkConstants.maxRedirects + 1);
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
