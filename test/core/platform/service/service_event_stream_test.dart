import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fetu/core/platform/service/service_endpoint.dart';
import 'package:fetu/core/platform/service/service_event_stream.dart';
import 'package:flutter_test/flutter_test.dart';

class _StreamAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final snapshots = <Map<String, dynamic>>[];
  StreamController<Uint8List>? activeStream;
  int eventRequests = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.uri.path == '/v1/events') {
      eventRequests++;
      if (eventRequests == 1) {
        return ResponseBody.fromString(
          '{"error":"boom"}',
          500,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      }
      final controller = StreamController<Uint8List>();
      activeStream = controller;
      unawaited(cancelFuture?.then((_) => controller.close()));
      Timer.run(() {
        if (!controller.isClosed) {
          controller.add(
            Uint8List.fromList(
              utf8.encode(
                'data: {"status":"connected","downloadBytes":2048}\n\n',
              ),
            ),
          );
        }
      });
      return ResponseBody(
        controller.stream,
        200,
        headers: {
          Headers.contentTypeHeader: ['text/event-stream'],
        },
      );
    }
    return ResponseBody.fromString('{}', 404);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('stop во время ожидания переподключения не оставляет монитор мёртвым',
      () async {
    final adapter = _StreamAdapter();
    final cs = StreamController<Map<String, dynamic>>.broadcast();
    final stream = ServiceEventStream(
      dio: Dio()..httpClientAdapter = adapter,
      readEndpoint: () =>
          const ServiceEndpoint(port: 4321, token: 'tok', version: '1'),
      fetchState: () async => null,
      shouldSkipSnapshot: () => false,
      onSnapshot: (snapshot) {
        adapter.snapshots.add(snapshot);
        cs.add(snapshot);
      },
      reconnectDelay: const Duration(hours: 1),
    );
    addTearDown(() async {
      stream.stop();
      await cs.close();
    });

    stream.start();
    for (var i = 0; i < 20 && adapter.eventRequests < 1; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(adapter.eventRequests, 1);
    // Даём циклу войти в ожидание таймера переподключения.
    await Future<void>.delayed(Duration.zero);

    stream.stop();
    expect(stream.isRunning, isFalse);
    stream.start();
    expect(stream.isRunning, isTrue);

    for (var i = 0; i < 40 && adapter.snapshots.isEmpty; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(adapter.eventRequests, 2);
    expect(adapter.snapshots.single['downloadBytes'], 2048);
  });
}
