import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fetu/core/network/http_connection_pool.dart';
import 'package:fetu/features/subscription/services/ruleset_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('набор правил по http:// отклоняется без обращения в сеть', () async {
    var calls = 0;
    final manager = RuleSetCacheManager(
      fetcher: (url, etag) async {
        calls++;
        return RuleSetDownload(
          statusCode: 200,
          bytes: Uint8List.fromList([1, 2, 3]),
        );
      },
    );

    final result = await manager.fetch(
      id: 'plain',
      url: 'http://cdn.example/r.srs',
    );

    expect(calls, 0);
    expect(result.status, RuleSetFetchStatus.failed);
  });

  test('http-зеркало пропускается, https-зеркало принимается', () async {
    final fetched = <String>[];
    final manager = RuleSetCacheManager(
      fetcher: (url, etag) async {
        fetched.add(url);
        return RuleSetDownload(
          statusCode: 200,
          bytes: Uint8List.fromList([1, 2, 3]),
        );
      },
    );

    final result = await manager.fetch(
      id: 'mixed',
      url: 'http://cdn.example/r.srs',
      backupUrls: const ['https://mirror.example/r.srs'],
    );

    expect(fetched, ['https://mirror.example/r.srs']);
    expect(result.status, RuleSetFetchStatus.updated);
  });

  test('редирект на чужой хост отклоняется без второго запроса (A44)',
      () async {
    var closed = 0;
    final requests = <Uri>[];
    _useAdapter((options) {
      expect(options.followRedirects, isFalse);
      requests.add(options.uri);
      return ResponseBody(
        Stream<Uint8List>.multi((stream) {
          stream.onCancel = () {
            closed++;
          };
        }),
        302,
        headers: {
          'location': ['https://cdn.example/next'],
        },
      );
    });
    final result = await RuleSetCacheManager().fetch(
      id: 'rules',
      url: 'https://origin.example/rules.srs',
    );
    expect(result.status, RuleSetFetchStatus.failed);
    expect(requests.map((uri) => uri.toString()), [
      'https://origin.example/rules.srs',
    ]);
    await Future<void>.delayed(Duration.zero);
    expect(closed, 1);
  });

  test('редирект на http в том же origin отклоняется (A44)', () async {
    final requests = <Uri>[];
    _useAdapter((options) {
      requests.add(options.uri);
      return ResponseBody.fromString(
        '',
        302,
        headers: {
          'location': ['http://origin.example/rules.srs'],
        },
      );
    });
    final result = await RuleSetCacheManager().fetch(
      id: 'rules',
      url: 'https://origin.example/rules.srs',
    );
    expect(result.status, RuleSetFetchStatus.failed);
    expect(requests, hasLength(1));
  });

  test('допустимый HTTPS редирект приводит к загрузке набора', () async {
    _useAdapter(
      (options) => options.uri.path == '/rules.srs'
          ? ResponseBody.fromString(
              '',
              308,
              headers: {
                'location': ['/package.srs'],
              },
            )
          : ResponseBody.fromBytes([1, 2, 3], 200),
    );
    final result = await RuleSetCacheManager().fetch(
      id: 'rules',
      url: 'https://origin.example/rules.srs',
    );
    expect(result.status, RuleSetFetchStatus.updated);
    expect(result.ruleSet!.bytes, [1, 2, 3]);
  });

  test('лимит подписки обрывает незаконченный поток без Content-Length',
      () async {
    var closed = false;
    _useAdapter(
      (_) => ResponseBody(
        Stream<Uint8List>.multi((stream) {
          stream.onCancel = () {
            closed = true;
          };
          stream.add(Uint8List(1024));
          stream.add(Uint8List(1));
        }),
        200,
      ),
    );
    final result = await RuleSetCacheManager().fetch(
      id: 'rules',
      url: 'https://origin.example/rules.srs',
      maxSizeKb: 1,
    );
    expect(result.status, RuleSetFetchStatus.failed);
    expect(result.error, contains('лимит'));
    await Future<void>.delayed(Duration.zero);
    expect(closed, isTrue);
  });
}

void _useAdapter(ResponseBody Function(RequestOptions) response) {
  final client = HttpConnectionPool.instance.client;
  final original = client.httpClientAdapter;
  client.httpClientAdapter = _RuleSetAdapter(response);
  addTearDown(() => client.httpClientAdapter = original);
}

final class _RuleSetAdapter implements HttpClientAdapter {
  _RuleSetAdapter(this.response);

  final ResponseBody Function(RequestOptions) response;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      response(options);

  @override
  void close({bool force = false}) {}
}
