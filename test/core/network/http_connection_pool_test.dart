import 'package:dio/dio.dart';
import 'package:fetu/core/network/http_connection_pool.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter({this.fail = false});

  final bool fail;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (fail) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    return ResponseBody.fromString('ok', 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('HttpConnectionPool не логирует URL/секретные пути при успехе и ошибке',
      () async {
    final logs = <String>[];
    final previousDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) logs.add(message);
    };
    final client = HttpConnectionPool.instance.client;
    final previousAdapter = client.httpClientAdapter;
    addTearDown(() {
      debugPrint = previousDebugPrint;
      client.httpClientAdapter = previousAdapter;
    });

    const secretPath = '/sub/secret_token_do_not_leak';
    client.httpClientAdapter = _StubAdapter();
    await client.get<String>('https://example.invalid$secretPath');

    client.httpClientAdapter = _StubAdapter(fail: true);
    await expectLater(
      client.get<String>('https://example.invalid$secretPath'),
      throwsA(isA<DioException>()),
    );

    expect(
      logs.any(
        (line) =>
            line.contains('secret_token_do_not_leak') ||
            line.contains('example.invalid'),
      ),
      isFalse,
    );
    expect(logs.any((line) => line.contains('GET -> 200')), isTrue);
    expect(
      logs.any((line) => line.contains('GET failed: connectionError')),
      isTrue,
    );
  });
}
