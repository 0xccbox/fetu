import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:fetu/features/subscription/models/cabinet_api_config.dart';
import 'package:fetu/features/subscription/services/cabinet_api_client.dart';
import 'package:flutter_test/flutter_test.dart';

Response<String> _resp(int status, Object? body) => Response<String>(
      requestOptions: RequestOptions(),
      statusCode: status,
      data: body == null ? '' : jsonEncode(body),
    );

void main() {
  const subUrl = 'https://sub.myvpn.example/sub/tok_ABCDEFGH12345678';
  final config = CabinetApiConfig.fromJson({
    'base_url': 'https://api.myvpn.example/cabinet/v1',
    'capabilities': [
      'devices.list',
      'devices.rename',
      'devices.remove',
      'devices.issue',
    ],
  })!;

  group('CabinetApiClient.create', () {
    test('токен берётся из последнего сегмента ссылки подписки', () {
      expect(
        CabinetApiClient.tokenFromUrl(subUrl),
        'tok_ABCDEFGH12345678',
      );
      expect(
        CabinetApiClient.tokenFromUrl('https://a.example/x?token=abcdefgh1'),
        'abcdefgh1',
      );
      expect(CabinetApiClient.tokenFromUrl('https://a.example/short'), isNull);
    });

    test('API на чужом домене не создаётся (токен не утечёт)', () {
      final evil = CabinetApiConfig.fromJson({
        'base_url': 'https://evil.example.com/v1',
        'capabilities': ['devices.list'],
      })!;
      expect(
        CabinetApiClient.create(config: evil, subscriptionUrl: subUrl),
        isNull,
      );
    });

    test('без https или без токена клиента нет', () {
      expect(
        CabinetApiConfig.fromJson({
          'base_url': 'http://api.myvpn.example/v1',
          'capabilities': ['devices.list'],
        }),
        isNull,
      );
      expect(
        CabinetApiClient.create(config: config, subscriptionUrl: null),
        isNull,
      );
    });
  });

  group('CabinetApiClient вызовы', () {
    late List<
        ({
          String method,
          Uri url,
          Map<String, String> headers,
          Object? body
        })> calls;
    late Response<String> Function() next;

    CabinetApiClient client() => CabinetApiClient.create(
          config: config,
          subscriptionUrl: subUrl,
          http: (method, url, headers, body) async {
            calls.add((method: method, url: url, headers: headers, body: body));
            return next();
          },
        )!;

    setUp(() => calls = []);

    test('список устройств: Bearer, путь, разбор и лимиты', () async {
      next = () => _resp(200, {
            'limit': 5,
            'devices': [
              {'id': 7, 'name': 'Pixel', 'kind': 'phone', 'current': true},
              {'id': 'a/../b', 'name': 'bad'},
              {'id': 'tv1', 'name': 'TV', 'kind': 'tv'},
            ],
          });
      final result = await client().listDevices();
      expect(calls.single.method, 'GET');
      expect(
        calls.single.url.toString(),
        'https://api.myvpn.example/cabinet/v1/devices',
      );
      expect(
        calls.single.headers['Authorization'],
        'Bearer tok_ABCDEFGH12345678',
      );
      expect(result.limit, 5);
      expect(result.devices.map((d) => d.id), ['7', 'tv1']);
      expect(result.devices.first.isCurrent, isTrue);
    });

    test('переименование и удаление идут на правильные пути', () async {
      next = () => _resp(200, {'ok': true});
      await client().renameDevice('7', '  Новый \u202E телефон ');
      await client().removeDevice('7');
      expect(calls[0].method, 'PATCH');
      expect(calls[0].url.path, '/cabinet/v1/devices/7');
      expect(
        (calls[0].body! as Map)['name'],
        'Новый  телефон'.replaceAll('  ', ' '),
      );
      expect(calls[1].method, 'DELETE');
    });

    test('небезопасный id устройства отвергается до запроса', () async {
      next = () => _resp(200, {});
      await expectLater(
        client().removeDevice('../admin'),
        throwsA(
          isA<CabinetApiException>().having(
            (e) => e.failure,
            'failure',
            CabinetApiFailure.invalidResponse,
          ),
        ),
      );
      expect(calls, isEmpty);
    });

    test('issue: ссылка должна вести на домен подписки', () async {
      next = () => _resp(200, {
            'subscription_url': 'https://sub.myvpn.example/sub/new_key_123456',
          });
      expect(
        await client().issueDevice(name: 'TV', idempotencyKey: 'k1'),
        'https://sub.myvpn.example/sub/new_key_123456',
      );
      next = () => _resp(200, {'subscription_url': 'https://evil.com/sub/x'});
      await expectLater(
        client().issueDevice(name: 'TV', idempotencyKey: 'k2'),
        throwsA(isA<CabinetApiException>()),
      );
    });

    test('коды ошибок', () async {
      Future<CabinetApiFailure> failure(Response<String> r) async {
        next = () => r;
        try {
          await client().listDevices();
        } on CabinetApiException catch (e) {
          return e.failure;
        }
        fail('ожидалась ошибка');
      }

      expect(await failure(_resp(401, null)), CabinetApiFailure.notAllowed);
      expect(await failure(_resp(404, null)), CabinetApiFailure.notFound);
      expect(await failure(_resp(429, null)), CabinetApiFailure.rateLimited);
      expect(await failure(_resp(302, null)), CabinetApiFailure.unavailable);
      expect(
        await failure(_resp(409, {'error': 'no_free_slot'})),
        CabinetApiFailure.noFreeSlot,
      );
    });

    test('слишком большой ответ отвергается', () async {
      next = () => Response<String>(
            requestOptions: RequestOptions(),
            statusCode: 200,
            data: '{"devices":[],"pad":"${'x' * (300 * 1024)}"}',
          );
      await expectLater(
        client().listDevices(),
        throwsA(isA<CabinetApiException>()),
      );
    });

    test('сетевая ошибка → unavailable', () async {
      final c = CabinetApiClient.create(
        config: config,
        subscriptionUrl: subUrl,
        http: (_, __, ___, ____) async =>
            throw DioException(requestOptions: RequestOptions()),
      )!;
      await expectLater(
        c.listDevices(),
        throwsA(
          isA<CabinetApiException>().having(
            (e) => e.failure,
            'failure',
            CabinetApiFailure.unavailable,
          ),
        ),
      );
    });
  });
}
