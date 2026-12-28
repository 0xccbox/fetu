import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:fetu/features/subscription/services/device_key_issuer.dart';
import 'package:flutter_test/flutter_test.dart';

Response<dynamic> _reply(int status, Object body) => Response<dynamic>(
      requestOptions: RequestOptions(path: '/'),
      statusCode: status,
      data: body,
    );

void main() {
  const link = 'https://sub.example.com/sub/hk_abcdefghijklmnopqrstuvwxyz0123';

  group('OwnKeyRef', () {
    test('разбирает ключ hk_ и отбрасывает чужие ссылки', () {
      final own = OwnKeyRef.tryParse(link)!;
      expect(own.origin, 'https://sub.example.com');
      expect(own.token, 'hk_abcdefghijklmnopqrstuvwxyz0123');
      expect(
        OwnKeyRef.tryParse(
          'http://sub.example.com/sub/hk_abcdefghijklmnopqrstuvwxyz',
        ),
        isNull,
      );
      expect(
        OwnKeyRef.tryParse('https://other.example/sub/some-provider-token'),
        isNull,
      );
      expect(OwnKeyRef.tryParse('https://other.example/profile'), isNull);
      expect(OwnKeyRef.tryParse('not a url'), isNull);
    });

    test('сохраняет нестандартный порт', () {
      final own = OwnKeyRef.tryParse(
        'https://h.example:8443/sub/hk_abcdefghijklmnopqrstuv',
      )!;
      expect(own.origin, 'https://h.example:8443');
    });
  });

  group('DeviceKeyIssuer', () {
    test('выдаёт новую ссылку на том же домене и шлёт Bearer своего ключа',
        () async {
      String? seenUrl;
      Map<String, dynamic>? seenBody;
      Map<String, String>? seenHeaders;
      final issuer = DeviceKeyIssuer(
        post: (url, body, headers) async {
          seenUrl = url;
          seenBody = body;
          seenHeaders = headers;
          return _reply(
            200,
            <String, dynamic>{
              'key': {'id': 7, 'alias': 'TV'},
              'subscription_path': '/sub/hk_newkey0000000000000000',
              'devices_used': 2,
              'device_limit': 6,
            },
          );
        },
      );
      final issued = await issuer.issue(
        own: OwnKeyRef.tryParse(link)!,
        idempotencyKey: 'abc',
        deviceName: 'TV',
      );
      expect(
        issued.url,
        'https://sub.example.com/sub/hk_newkey0000000000000000',
      );
      expect(issued.deviceLimit, 6);
      expect(seenUrl, 'https://sub.example.com/family/tv/issue');
      expect(
        seenHeaders!['Authorization'],
        'Bearer hk_abcdefghijklmnopqrstuvwxyz0123',
      );
      expect(seenBody!['idempotency_key'], 'abc');
      expect(seenBody!.containsKey('replace_key_id'), isFalse);
    });

    test('нет мест — возвращает список для замены (даже если тело — строка)',
        () async {
      final issuer = DeviceKeyIssuer(
        post: (_, __, ___) async => _reply(
          409,
          jsonEncode(<String, dynamic>{
            'error': 'no_free_slot',
            'devices_used': 6,
            'device_limit': 6,
            'replaceable': [
              {'id': 3, 'alias': 'Мама'},
              {'id': 4, 'alias': ''},
            ],
          }),
        ),
      );
      try {
        await issuer.issue(own: OwnKeyRef.tryParse(link)!, idempotencyKey: 'k');
        fail('должно было бросить');
      } on DeviceKeyIssueException catch (e) {
        expect(e.failure, DeviceKeyIssueFailure.noFreeSlot);
        expect(e.replaceable.map((d) => d.id), [3, 4]);
        expect(e.replaceable.first.alias, 'Мама');
        expect(e.replaceable.last.alias, '#4');
      }
    });

    test('403/401 — notAllowed, сетевая ошибка и мусорный ответ — unavailable',
        () async {
      Future<DeviceKeyIssueFailure> failure(DeviceKeyPost post) async {
        try {
          await DeviceKeyIssuer(post: post)
              .issue(own: OwnKeyRef.tryParse(link)!, idempotencyKey: 'k');
        } on DeviceKeyIssueException catch (e) {
          return e.failure;
        }
        fail('должно было бросить');
      }

      expect(
        await failure((_, __, ___) async => _reply(403, 'no')),
        DeviceKeyIssueFailure.notAllowed,
      );
      expect(
        await failure((_, __, ___) async => _reply(401, 'no')),
        DeviceKeyIssueFailure.notAllowed,
      );
      expect(
        await failure(
          (u, __, ___) async => throw DioException(
            requestOptions: RequestOptions(path: u),
            type: DioExceptionType.connectionError,
          ),
        ),
        DeviceKeyIssueFailure.unavailable,
      );
      // Даже с 200 чужой путь не принимаем.
      expect(
        await failure(
          (_, __, ___) async => _reply(
            200,
            <String, dynamic>{'subscription_path': 'http://evil/x'},
          ),
        ),
        DeviceKeyIssueFailure.unavailable,
      );
    });

    test('subscription_path с query или fragment отклоняется (A62)', () async {
      for (final bad in [
        '/sub/hk_newkey0000000000000000?x=1',
        '/sub/hk_newkey0000000000000000#frag',
        'https://evil.example/sub/hk_newkey0000000000000000',
      ]) {
        final issuer = DeviceKeyIssuer(
          post: (_, __, ___) async => _reply(
            200,
            <String, dynamic>{'subscription_path': bad},
          ),
        );
        try {
          await issuer.issue(
            own: OwnKeyRef.tryParse(link)!,
            idempotencyKey: 'k',
          );
          fail('должно было бросить: $bad');
        } on DeviceKeyIssueException catch (e) {
          expect(e.failure, DeviceKeyIssueFailure.unavailable, reason: bad);
        }
      }
    });

    test('ключ идемпотентности случайный и непустой', () {
      final a = DeviceKeyIssuer.newIdempotencyKey();
      final b = DeviceKeyIssuer.newIdempotencyKey();
      expect(a.length, 24);
      expect(a, isNot(b));
    });
  });
}
