import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:fetu/core/platform/service/service_endpoint.dart';
import 'package:fetu/core/platform/service/service_vpn_channel.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:flutter_test/flutter_test.dart';

/// Подмена HTTP-слоя: запоминает запросы и отвечает по сценарию.
class _FakeAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final bodies = <String?>[];
  int status = 200;
  Map<String, dynamic> reply = {'status': 'connected'};
  bool unreachable = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    bodies.add(options.data as String?);
    if (unreachable) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    return ResponseBody.fromString(
      jsonEncode(reply),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  const endpoint = ServiceEndpoint(port: 4321, token: 'tok', version: '1');
  late _FakeAdapter adapter;
  late ServiceEndpoint? current;
  late ServiceVpnChannel channel;

  setUp(() {
    adapter = _FakeAdapter();
    current = endpoint;
    channel = ServiceVpnChannel(
      readEndpoint: () => current,
      dio: Dio()..httpClientAdapter = adapter,
    );
  });

  tearDown(() => channel.dispose());

  group('ServiceEndpoint', () {
    test('разбирает корректный service.json', () {
      final parsed = ServiceEndpoint.tryParse(
        '{"port":1234,"token":"abc","version":"1"}',
      );
      expect(parsed?.port, 1234);
      expect(parsed?.token, 'abc');
    });

    test('отвергает мусор', () {
      for (final raw in [
        '',
        'x',
        '[]',
        '{}',
        '{"port":"1","token":"t"}',
        '{"port":0,"token":"t"}',
        '{"port":70000,"token":"t"}',
        '{"port":1,"token":""}',
      ]) {
        expect(ServiceEndpoint.tryParse(raw), isNull, reason: raw);
      }
    });

    test('каталог данных зависит от ОС и переопределяется окружением', () {
      expect(
        serviceDataDirectory(
          environment: {'ProgramData': r'D:\PD'},
          operatingSystem: 'windows',
        ),
        r'D:\PD\Fetu',
      );
      expect(
        serviceDataDirectory(environment: {}, operatingSystem: 'linux'),
        '/var/lib/fetu',
      );
      expect(
        serviceDataDirectory(environment: {}, operatingSystem: 'macos'),
        '/Library/Application Support/Fetu',
      );
      expect(
        serviceDataDirectory(
          environment: {'FETU_SERVICE_DIR': '/tmp/x'},
          operatingSystem: 'linux',
        ),
        '/tmp/x',
      );
    });
  });

  group('ServiceVpnChannel', () {
    const config = '{"inbounds":[{"type":"tun"}]}';

    test('connect отправляет конфиг с токеном и публикует статусы', () async {
      final statuses = <NativeVpnStatus>[];
      channel.statusStream.listen(statuses.add);
      await channel.connect(config);
      await Future<void>.delayed(Duration.zero);

      final request = adapter.requests.single;
      expect(request.uri.toString(), 'http://127.0.0.1:4321/v1/connect');
      expect(request.headers['Authorization'], 'Bearer tok');
      final sent = jsonDecode(adapter.bodies.single!) as Map<String, dynamic>;
      final tun = ((sent['config'] as Map)['inbounds'] as List).single as Map;
      expect(tun['interface_name'], 'FetuVPN');
      expect(tun['route_address'], contains('0.0.0.0/1'));
      // Служба сама ставит Clash API: клиент его не шлёт.
      expect((sent['config'] as Map).containsKey('experimental'), isFalse);
      expect(statuses, [NativeVpnStatus.connecting, NativeVpnStatus.connected]);
    });

    test('служба недоступна → VPN_CORE_UNAVAILABLE и статус error', () async {
      current = null;
      await expectLater(
        channel.connect(config),
        throwsA(
          isA<VpnChannelException>()
              .having((e) => e.code, 'code', 'VPN_CORE_UNAVAILABLE'),
        ),
      );
      expect(await channel.getStatus(), NativeVpnStatus.error);
      expect(adapter.requests, isEmpty);
    });

    test('обрыв соединения со службой → VPN_CORE_UNAVAILABLE', () async {
      adapter.unreachable = true;
      await expectLater(
        channel.connect(config),
        throwsA(
          isA<VpnChannelException>()
              .having((e) => e.code, 'code', 'VPN_CORE_UNAVAILABLE'),
        ),
      );
    });

    test('коды ошибок службы переводятся в коды канала', () async {
      final expected = {
        'invalid_config': 'INVALID_CONFIG',
        'core_not_found': 'VPN_CORE_UNAVAILABLE',
        'already_connected': 'ALREADY_CONNECTED',
        'start_failed': 'CORE_START_FAILED',
        'unauthorized': 'VPN_CORE_UNAVAILABLE',
      };
      for (final entry in expected.entries) {
        adapter
          ..status = 400
          ..reply = {'error': entry.key};
        await expectLater(
          channel.connect(config),
          throwsA(
            isA<VpnChannelException>()
                .having((e) => e.code, 'code', entry.value),
          ),
          reason: entry.key,
        );
      }
    });

    test('невалидный JSON не уходит в службу', () async {
      await expectLater(
        channel.connect('not json'),
        throwsA(
          isA<VpnChannelException>()
              .having((e) => e.code, 'code', 'INVALID_CONFIG'),
        ),
      );
      expect(adapter.requests, isEmpty);
    });

    test('reloadConfig не публикует disconnected', () async {
      final statuses = <NativeVpnStatus>[];
      channel.statusStream.listen(statuses.add);
      await channel.connect(config);
      statuses.clear();
      await channel.reloadConfig(config);
      await Future<void>.delayed(Duration.zero);
      expect(adapter.requests.last.uri.path, '/v1/reload');
      expect(statuses, isNot(contains(NativeVpnStatus.disconnected)));
    });

    test('disconnect при недоступной службе завершается без ошибки', () async {
      await channel.connect(config);
      adapter.unreachable = true;
      await channel.disconnect();
      expect(await channel.getStatus(), NativeVpnStatus.disconnected);
    });

    test('isVpnAvailable: нужна служба с ядром', () async {
      adapter.reply = {'version': '1', 'core': true};
      expect(await channel.isVpnAvailable(), isTrue);
      adapter.reply = {'version': '1', 'core': false};
      expect(await channel.isVpnAvailable(), isFalse);
      current = null;
      expect(await channel.isVpnAvailable(), isFalse);
    });

    test('метрики считают скорость по счётчикам службы', () async {
      var step = 0;
      adapter.reply = {'status': 'connected'};
      await channel.connect(config);
      // Опрос идёт по таймеру: подменяем ответ на счётчики.
      adapter.reply = {
        'status': 'connected',
        'downloadBytes': 1000,
        'uploadBytes': 100,
      };
      final first = channel.metricsStream.first;
      await first.timeout(const Duration(seconds: 3));
      adapter.reply = {
        'status': 'connected',
        'downloadBytes': 5000 + (step++),
        'uploadBytes': 900,
      };
      final second =
          await channel.metricsStream.first.timeout(const Duration(seconds: 3));
      expect(second.downloadBytes, greaterThan(1000));
      expect(second.downloadSpeed, greaterThan(0));
    });

    test('неожиданная остановка ядра даёт error и событие', () async {
      final errors = <String>[];
      channel.errorStream.listen(errors.add);
      await channel.connect(config);
      adapter.reply = {'status': 'error', 'error': 'core_exited'};
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      expect(errors, ['core_exited']);
      expect(await channel.getStatus(), NativeVpnStatus.error);
    });

    test('внешний disconnect службы останавливает поллер и публикует статус',
        () async {
      final statuses = <NativeVpnStatus>[];
      channel.statusStream.listen(statuses.add);
      await channel.connect(config);
      statuses.clear();

      adapter.reply = {'status': 'disconnected'};
      await Future<void>.delayed(const Duration(milliseconds: 1400));
      expect(statuses, contains(NativeVpnStatus.disconnected));
      expect(await channel.getStatus(), NativeVpnStatus.disconnected);
    });
  });
}
