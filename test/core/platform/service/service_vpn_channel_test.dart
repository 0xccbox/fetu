import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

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
  StreamController<Uint8List>? sseController;
  int Function(RequestOptions options)? statusOverride;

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
    if (options.uri.path == '/v1/events' && sseController != null) {
      return ResponseBody(
        sseController!.stream,
        200,
        headers: {
          Headers.contentTypeHeader: ['text/event-stream'],
        },
      );
    }
    final code = statusOverride?.call(options) ?? status;
    return ResponseBody.fromString(
      jsonEncode(reply),
      code,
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
        r'D:\PD\FetuVpnService',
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
      expect(sent.keys, unorderedEquals(['config', 'killSwitch']));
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

    const shoesConfig = '{"chain": [{"address":"vpn.example.test:443"}], '
        '"primaryDns":{"url":"https://dns.example.test/dns-query"},'
        '"ipv6Enabled":false,"strictIsolation":false,'
        '"blockStun":true,"blockStunPorts":false}';

    test('shoes availability requires an explicit service capability',
        () async {
      adapter.reply = {'core': true};
      expect(await channel.isShoesAvailable(), isFalse);
      expect(await channel.isVpnAvailable(), isTrue);
      adapter.reply = {'core': false, 'cores': 'shoes'};
      expect(await channel.isShoesAvailable(), isFalse);
      expect(await channel.isVpnAvailable(), isFalse);
      adapter.reply = {
        'core': true,
        'cores': ['singBox'],
      };
      expect(await channel.isShoesAvailable(), isFalse);
      adapter.reply = {
        'core': true,
        'cores': ['singBox', 'shoes'],
      };
      expect(await channel.isShoesAvailable(), isTrue);
    });

    test('reports only a recognized core from the service state', () async {
      adapter.reply = {'status': 'connected'};
      expect(await channel.getActiveTunnelCore(), isNull);
      for (final core in ['shoes', 'singBox', 13, 'unknown']) {
        adapter.reply = {'status': 'connected', 'coreName': core};
        expect(
          await channel.getActiveTunnelCore(),
          core == 'shoes' || core == 'singBox' ? core : null,
        );
      }
      expect(
        adapter.requests.map((r) => r.uri.path),
        everyElement('/v1/state'),
      );
    });

    test('connect and reload transmit the original shoes JSON object',
        () async {
      await channel.connect(
        shoesConfig,
        coreName: 'shoes',
        killSwitchEnabled: true,
      );
      await channel.reloadConfig(
        shoesConfig,
        coreName: 'shoes',
        killSwitchEnabled: false,
      );
      final bodies = adapter.bodies.whereType<String>().toList();
      expect(bodies, [
        '{"config":$shoesConfig,"killSwitch":true,"coreName":"shoes"}',
        '{"config":$shoesConfig,"killSwitch":false,"coreName":"shoes"}',
      ]);
    });

    test('reload recovery and wake fallback reuse the shoes profile', () async {
      adapter.statusOverride = (opt) => switch (opt.uri.path) {
            '/v1/reload' => 409,
            '/v1/wake' => 404,
            _ => 200,
          };
      adapter.reply = {'status': 'disconnected', 'error': 'not_connected'};
      await channel.reloadConfig(shoesConfig, coreName: 'shoes');
      await channel.onSystemSuspend();
      await channel.onSystemResume();
      final commands = adapter.requests.where((r) => r.data != null).toList();
      expect(
        commands.map((r) => r.uri.path),
        ['/v1/reload', '/v1/connect', '/v1/connect'],
      );
      expect(
        commands.map((r) => r.data),
        everyElement(
          '{"config":$shoesConfig,"killSwitch":false,"coreName":"shoes"}',
        ),
      );
    });

    test('malformed or non-object shoes profiles never reach the service',
        () async {
      for (final raw in ['{"chain":', 'null', '[]', 'true', '"settings"']) {
        final invalid = isA<VpnChannelException>()
            .having((e) => e.code, 'code', ServiceErrorCodes.invalidConfig);
        await expectLater(
          channel.connect(raw, coreName: 'shoes'),
          throwsA(invalid),
        );
        await expectLater(
          channel.reloadConfig(raw, coreName: 'shoes'),
          throwsA(invalid),
        );
      }
      expect(adapter.requests, isEmpty);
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

    test('SSE /v1/events мгновенно доставляет метрики и ошибку без 1с поллинга',
        () async {
      final sse = StreamController<Uint8List>();
      adapter.sseController = sse;
      final errors = <String>[];
      final metrics = <NativeVpnMetrics>[];
      channel.errorStream.listen(errors.add);
      channel.metricsStream.listen(metrics.add);

      await channel.connect(config);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      sse.add(
        Uint8List.fromList(
          utf8.encode(
            'event: state\ndata: {"status":"connected","downloadBytes":2048,"uploadBytes":512}\n\n',
          ),
        ),
      );
      sse.add(
        Uint8List.fromList(
          utf8.encode(
            'event: state\ndata: {"status":"error","error":"core_exited"}\n\n',
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(metrics.map((m) => m.downloadBytes), contains(2048));
      expect(errors, ['core_exited']);
      await sse.close();
    });

    test('onSystemResume вызывает /v1/wake и откатывается на connect при 404',
        () async {
      await channel.connect(config);
      await channel.onSystemSuspend();
      await channel.onSystemResume();
      expect(adapter.requests.any((r) => r.uri.path == '/v1/wake'), isTrue);

      await channel.onSystemSuspend();
      adapter.statusOverride = (opt) => opt.uri.path == '/v1/wake' ? 404 : 200;
      adapter.reply = {'status': 'disconnected'};
      final beforeCount = adapter.requests.length;
      await channel.onSystemResume();
      final afterPaths =
          adapter.requests.skip(beforeCount).map((r) => r.uri.path).toList();
      expect(afterPaths, contains('/v1/connect'));
    });

    test(
        'учитывает killSwitchSupported и включает strict_route при Kill Switch',
        () async {
      adapter.reply = {
        'version': '1',
        'core': true,
        'killSwitchSupported': false,
      };
      expect(await channel.isVpnAvailable(), isTrue);
      expect(channel.supportsPostCrashKillSwitch, isFalse);

      adapter.reply = {'status': 'connected'};
      await channel.connect(config, killSwitchEnabled: true);
      final connectBody = jsonDecode(
        adapter.bodies.last!,
      ) as Map<String, dynamic>;
      final tun = ((connectBody['config'] as Map)['inbounds'] as List).single
          as Map<String, dynamic>;
      expect(tun['strict_route'], isTrue);
    });

    test(
        'холодный старт getStatus синхронизирует supportsPostCrashKillSwitch и killSwitch после рестарта',
        () async {
      // Без предварительного вызова isVpnAvailable() getStatus() и reloadConfig()
      // обязаны подхватить Kill Switch от запущенной службы и не сбрасывать WFP.
      adapter.reply = {
        'status': 'connected',
        'killSwitchSupported': true,
        'killSwitchEnabled': true,
        'killSwitchActive': true,
      };
      expect(await channel.getStatus(), NativeVpnStatus.connected);
      expect(channel.supportsPostCrashKillSwitch, isTrue);

      await channel.reloadConfig(config);
      final reloadBody =
          jsonDecode(adapter.bodies.last!) as Map<String, dynamic>;
      final tun = ((reloadBody['config'] as Map)['inbounds'] as List).single
          as Map<String, dynamic>;
      expect(tun['strict_route'], isTrue);

      // Сбой при connect/reload сбрасывает reachability при VPN_CORE_UNAVAILABLE, но не на 200.
      expect(channel.supportsPostCrashKillSwitch, isTrue);
    });
  });
}
