import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/subscription_error.dart';
import 'package:fetu/features/subscription/services/subscription_fetcher.dart';
import 'package:fetu/features/subscription/services/subscription_load_pipeline.dart';
import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:fetu/features/subscription/services/subscription_signature_verifier.dart';
import 'package:fetu/features/subscription/services/subscription_storage_codec.dart';
import 'package:fetu/features/subscription/widgets/subscription_actions.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';

class _TestKey {
  _TestKey(this._algorithm, this._keyPair, this.publicKeyBytes);

  final Ed25519 _algorithm;
  final SimpleKeyPair _keyPair;
  final List<int> publicKeyBytes;

  static Future<_TestKey> generate(int seedByte) async {
    final algorithm = Ed25519();
    final keyPair =
        await algorithm.newKeyPairFromSeed(List<int>.filled(32, seedByte));
    final publicKey = await keyPair.extractPublicKey();
    return _TestKey(algorithm, keyPair, publicKey.bytes);
  }

  String get publicKeyBase64 => base64Encode(publicKeyBytes);

  String get publicKeySpkiBase64 => base64Encode([
        0x30,
        0x2a,
        0x30,
        0x05,
        0x06,
        0x03,
        0x2b,
        0x65,
        0x70,
        0x03,
        0x21,
        0x00,
        ...publicKeyBytes,
      ]);

  Future<String> sign(String body) async {
    final signature = await _algorithm.sign(
      utf8.encode(body),
      keyPair: _keyPair,
    );
    return base64Encode(signature.bytes);
  }
}

String _signedBody(_TestKey key, {String? overrideKey}) => asJson({
      ...minimalSubscription(),
      'update': {
        'url': 'https://api.test-vpn.com/sub/user123',
        'interval': 3600,
        'signature_public_key': overrideKey ?? key.publicKeyBase64,
      },
    });

void main() {
  late _TestKey keyA;
  late _TestKey keyB;

  setUpAll(() async {
    keyA = await _TestKey.generate(1);
    keyB = await _TestKey.generate(2);
  });

  group('SubscriptionSignatureVerifier', () {
    test('легаси-подписка без ключа и подписи проходит', () async {
      final body = asJson(minimalSubscription());
      expect(
        await SubscriptionSignatureVerifier.verify(
          body: body,
          signatureBase64: null,
        ),
        isFalse,
      );
    });

    test('заголовок подписи без ключа отклоняется', () async {
      final body = asJson(minimalSubscription());
      await expectLater(
        SubscriptionSignatureVerifier.verify(
          body: body,
          signatureBase64: await keyA.sign(body),
        ),
        throwsA(
          isA<SubscriptionParseException>().having(
            (error) => error.kind,
            'kind',
            SubscriptionParseErrorKind.signature,
          ),
        ),
      );
    });

    test('первое получение ключа проверяет подпись (TOFU)', () async {
      final body = _signedBody(keyA);
      expect(
        await SubscriptionSignatureVerifier.verify(
          body: body,
          signatureBase64: await keyA.sign(body),
          offeredPublicKeyBase64: keyA.publicKeyBase64,
        ),
        isTrue,
      );
    });

    test('невалидная подпись при первом получении отклоняется', () async {
      final body = _signedBody(keyA);
      await expectLater(
        SubscriptionSignatureVerifier.verify(
          body: body,
          signatureBase64: await keyB.sign(body),
          offeredPublicKeyBase64: keyA.publicKeyBase64,
        ),
        throwsA(isA<SubscriptionParseException>()),
      );
    });

    test('закреплённый ключ требует подпись на каждом обновлении', () async {
      final body = _signedBody(keyA);
      await expectLater(
        SubscriptionSignatureVerifier.verify(
          body: body,
          signatureBase64: null,
          trustedPublicKeyBase64: keyA.publicKeyBase64,
          offeredPublicKeyBase64: keyA.publicKeyBase64,
        ),
        throwsA(
          isA<SubscriptionParseException>().having(
            (error) => error.kind,
            'kind',
            SubscriptionParseErrorKind.signatureMissing,
          ),
        ),
      );
    });

    test(
        'отсутствие обязательной подписи даёт подсказку переимпортировать '
        'подписку (A48)', () async {
      const error = SubscriptionParseException(
        'no signature',
        SubscriptionParseErrorKind.signatureMissing,
      );
      expect(
        SubscriptionStorageCodec.mapParseError(error.kind),
        SubscriptionError.signatureRequired,
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('ru'));
      expect(
        subscriptionErrorMessage(l10n, SubscriptionError.signatureRequired),
        contains('Переимпортируйте'),
      );
    });

    test('закреплённый ключ отклоняет подпись чужим ключом', () async {
      final body = _signedBody(keyA);
      await expectLater(
        SubscriptionSignatureVerifier.verify(
          body: body,
          signatureBase64: await keyB.sign(body),
          trustedPublicKeyBase64: keyA.publicKeyBase64,
          offeredPublicKeyBase64: keyA.publicKeyBase64,
        ),
        throwsA(isA<SubscriptionParseException>()),
      );
    });

    test('ротация ключа принимается только с подписью старым ключом', () async {
      final body = _signedBody(keyB, overrideKey: keyB.publicKeyBase64);
      expect(
        await SubscriptionSignatureVerifier.verify(
          body: body,
          signatureBase64: await keyA.sign(body),
          trustedPublicKeyBase64: keyA.publicKeyBase64,
          offeredPublicKeyBase64: keyB.publicKeyBase64,
        ),
        isTrue,
      );

      await expectLater(
        SubscriptionSignatureVerifier.verify(
          body: body,
          signatureBase64: await keyB.sign(body),
          trustedPublicKeyBase64: keyA.publicKeyBase64,
          offeredPublicKeyBase64: keyB.publicKeyBase64,
        ),
        throwsA(isA<SubscriptionParseException>()),
      );
    });

    test('поддерживает публичный ключ Ed25519 в формате SPKI DER', () async {
      final body = _signedBody(
        keyA,
        overrideKey: keyA.publicKeySpkiBase64,
      );
      expect(
        await SubscriptionSignatureVerifier.verify(
          body: body,
          signatureBase64: await keyA.sign(body),
          offeredPublicKeyBase64: keyA.publicKeySpkiBase64,
        ),
        isTrue,
      );
    });

    test('битый предложенный ключ отклоняется даже при доверенном старом',
        () async {
      final body = asJson({
        ...minimalSubscription(),
        'update': {'signature_public_key': 'not-a-key'},
      });
      await expectLater(
        SubscriptionSignatureVerifier.verify(
          body: body,
          signatureBase64: await keyA.sign(body),
          trustedPublicKeyBase64: keyA.publicKeyBase64,
          offeredPublicKeyBase64: 'not-a-key',
        ),
        throwsA(isA<SubscriptionParseException>()),
      );
    });

    test('закреплённый ключ проверяет подпись без повторного ключа в теле',
        () async {
      final body = asJson(minimalSubscription());
      expect(
        await SubscriptionSignatureVerifier.verify(
          body: body,
          signatureBase64: await keyA.sign(body),
          trustedPublicKeyBase64: keyA.publicKeyBase64,
        ),
        isTrue,
      );
      await expectLater(
        SubscriptionSignatureVerifier.verify(
          body: body,
          signatureBase64: await keyB.sign(body),
          trustedPublicKeyBase64: keyA.publicKeyBase64,
        ),
        throwsA(isA<SubscriptionParseException>()),
      );
      await expectLater(
        SubscriptionSignatureVerifier.verify(
          body: body,
          signatureBase64: null,
          trustedPublicKeyBase64: keyA.publicKeyBase64,
        ),
        throwsA(isA<SubscriptionParseException>()),
      );
    });
  });

  group('SubscriptionLoadPipeline — подпись', () {
    test('первое получение сохраняет ключ в модели подписки', () async {
      final body = _signedBody(keyA);
      final loaded = await SubscriptionLoadPipeline.parse(
        SubscriptionLoadPipeline.rawResult(
          body,
          signature: await keyA.sign(body),
        ),
        url: null,
      );
      expect(
        loaded.subscription.update?.signaturePublicKey,
        keyA.publicKeyBase64,
      );
    });

    test('подмена тела после подписи даёт SubscriptionError.signature',
        () async {
      final body = _signedBody(keyA);
      final signature = await keyA.sign(body);
      final tampered = body.replaceFirst('Test VPN', 'Fake VPN');
      await expectLater(
        SubscriptionLoadPipeline.parse(
          SubscriptionLoadPipeline.rawResult(tampered, signature: signature),
          url: null,
        ),
        throwsA(
          isA<SubscriptionParseException>().having(
            (error) => error.kind,
            'kind',
            SubscriptionParseErrorKind.signature,
          ),
        ),
      );
      final error = await SubscriptionLoadPipeline.parse(
        SubscriptionLoadPipeline.rawResult(tampered, signature: signature),
        url: null,
      ).then<Object?>((_) => null, onError: (Object error) => error);
      expect(
        SubscriptionLoadPipeline.describeError(error!).code,
        SubscriptionError.signature,
      );
    });

    test('обновление проверяется закреплённым ключом', () async {
      final body = _signedBody(keyB);
      final loaded = await SubscriptionLoadPipeline.parse(
        SubscriptionLoadPipeline.rawResult(
          body,
          signature: await keyA.sign(body),
        ),
        url: null,
        trustedSignaturePublicKey: keyA.publicKeyBase64,
      );
      expect(
        loaded.subscription.update?.signaturePublicKey,
        keyB.publicKeyBase64,
      );

      await expectLater(
        SubscriptionLoadPipeline.parse(
          SubscriptionLoadPipeline.rawResult(body),
          url: null,
          trustedSignaturePublicKey: keyA.publicKeyBase64,
        ),
        throwsA(isA<SubscriptionParseException>()),
      );
    });

    test('ключ без подписи не закрепляется (совместимость импорта)', () async {
      final body = _signedBody(keyA);
      final loaded = await SubscriptionLoadPipeline.parse(
        SubscriptionLoadPipeline.rawResult(body),
        url: null,
      );
      expect(loaded.subscription.update?.signaturePublicKey, isNull);
    });

    test('подписанная подписка принимает междоменные зеркала', () async {
      final body = asJson({
        ...minimalSubscription(),
        'update': {
          'url': 'https://api.test-vpn.com/sub/user123',
          'fallback_urls': [
            'https://mirror.test-vpn.net/sub/user123',
            'https://api.test-vpn.com/sub/backup',
          ],
          'signature_public_key': keyA.publicKeyBase64,
        },
      });
      final signed = await SubscriptionLoadPipeline.parse(
        SubscriptionLoadPipeline.rawResult(
          body,
          signature: await keyA.sign(body),
        ),
        url: 'https://api.test-vpn.com/sub/user123',
      );
      expect(
        signed.fallbackUrls,
        [
          'https://mirror.test-vpn.net/sub/user123',
          'https://api.test-vpn.com/sub/backup',
        ],
      );

      final unsignedBody = asJson({
        ...minimalSubscription(),
        'update': {
          'url': 'https://api.test-vpn.com/sub/user123',
          'fallback_urls': ['https://mirror.test-vpn.net/sub/user123'],
        },
      });
      final unsigned = await SubscriptionLoadPipeline.parse(
        SubscriptionLoadPipeline.rawResult(unsignedBody),
        url: 'https://api.test-vpn.com/sub/user123',
      );
      expect(unsigned.fallbackUrls, isEmpty);
    });

    test('закреплённый ключ сохраняется, если новое тело его не содержит',
        () async {
      final body = asJson({
        ...minimalSubscription(),
        'update': {'url': 'https://api.test-vpn.com/sub/user123'},
      });
      final loaded = await SubscriptionLoadPipeline.parse(
        SubscriptionLoadPipeline.rawResult(
          body,
          signature: await keyA.sign(body),
        ),
        url: 'https://api.test-vpn.com/sub/user123',
        trustedSignaturePublicKey: keyA.publicKeyBase64,
      );
      expect(
        loaded.subscription.update?.signaturePublicKey,
        keyA.publicKeyBase64,
      );
      expect(loaded.canPersistRaw, isTrue);

      const uriBody = 'hysteria2://pw@vpn.example.com:8443#Node';
      final sent = await SubscriptionLoadPipeline.parse(
        SubscriptionLoadPipeline.rawResult(
          uriBody,
          signature: await keyA.sign(uriBody),
        ),
        url: 'https://api.test-vpn.com/sub/user123',
        trustedSignaturePublicKey: keyA.publicKeyBase64,
      );
      expect(
        sent.subscription.update?.signaturePublicKey,
        keyA.publicKeyBase64,
      );
      expect(sent.canPersistRaw, isTrue);
      expect(
        await SubscriptionLoadPipeline.parse(
          SubscriptionLoadPipeline.rawResult(uriBody),
          url: 'https://api.test-vpn.com/sub/user123',
          trustedSignaturePublicKey: keyA.publicKeyBase64,
        ).then<Object?>((_) => null, onError: (Object error) => error),
        isA<SubscriptionParseException>(),
      );
    });

    test('пустой update.signature_public_key не затирает закреплённый ключ',
        () async {
      for (final blank in ['', '   ']) {
        final body = asJson({
          ...minimalSubscription(),
          'update': {
            'url': 'https://api.test-vpn.com/sub/user123',
            'signature_public_key': blank,
          },
        });
        final loaded = await SubscriptionLoadPipeline.parse(
          SubscriptionLoadPipeline.rawResult(
            body,
            signature: await keyA.sign(body),
          ),
          url: 'https://api.test-vpn.com/sub/user123',
          trustedSignaturePublicKey: keyA.publicKeyBase64,
        );
        expect(
          loaded.subscription.update?.signaturePublicKey,
          keyA.publicKeyBase64,
        );
        expect(loaded.canPersistRaw, isTrue);
      }

      final padded = asJson({
        ...minimalSubscription(),
        'update': {
          'url': 'https://api.test-vpn.com/sub/user123',
          'signature_public_key': ' ${keyA.publicKeyBase64} ',
        },
      });
      final normalized = await SubscriptionLoadPipeline.parse(
        SubscriptionLoadPipeline.rawResult(
          padded,
          signature: await keyA.sign(padded),
        ),
        url: 'https://api.test-vpn.com/sub/user123',
      );
      expect(
        normalized.subscription.update?.signaturePublicKey,
        keyA.publicKeyBase64,
      );
    });

    test('закреплённый ключ переживает сохранение URI-ответа и рестарт',
        () async {
      final jsonBody = _signedBody(keyA);
      var responseBody = jsonBody;
      var responseSignature = await keyA.sign(jsonBody);
      final httpFetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        httpGet: (url, _) async => Response<String>(
          requestOptions: RequestOptions(path: url),
          statusCode: 200,
          data: responseBody,
          headers: Headers.fromMap({
            SubscriptionSignatureVerifier.signatureHeaderName: [
              responseSignature,
            ],
          }),
        ),
      );
      final storage = TestStorage();
      final first = SubscriptionController(
        storage: storage,
        httpFetcher: httpFetcher,
      );
      await first.addFromUrl('https://api.test-vpn.com/sub/user123');
      expect(first.errorCode, isNull);
      expect(
        first.subscription?.update?.signaturePublicKey,
        keyA.publicKeyBase64,
      );

      final blankKeyBody = asJson({
        ...minimalSubscription(),
        'update': {
          'url': 'https://api.test-vpn.com/sub/user123',
          'signature_public_key': '   ',
        },
      });
      responseBody = blankKeyBody;
      responseSignature = await keyA.sign(blankKeyBody);
      await first.refresh();
      expect(first.errorCode, isNull);
      expect(
        first.subscription?.update?.signaturePublicKey,
        keyA.publicKeyBase64,
      );

      const uriBody = 'hysteria2://pw@vpn.example.com:8443#Node';
      responseBody = uriBody;
      responseSignature = await keyA.sign(uriBody);
      await first.refresh();
      expect(first.errorCode, isNull);
      expect(first.nodes, hasLength(1));
      expect(
        first.subscription?.update?.signaturePublicKey,
        keyA.publicKeyBase64,
      );
      first.dispose();

      final second = SubscriptionController(
        storage: storage,
        fetcher: (_) async => throw StateError('network'),
      );
      addTearDown(second.dispose);
      await second.initialize();
      expect(second.errorCode, isNull);
      expect(second.nodes, hasLength(1));
      expect(
        second.subscription?.update?.signaturePublicKey,
        keyA.publicKeyBase64,
      );
    });
  });

  test('HTTP-загрузчик читает X-Fetu-Signature без потери регистра заголовков',
      () async {
    final body = _signedBody(keyA);
    final signature = await keyA.sign(body);
    final fetcher = SubscriptionHttpFetcher(
      httpGet: (url, _) async => Response<String>(
        requestOptions: RequestOptions(path: url),
        statusCode: 200,
        data: body,
        headers: Headers.fromMap({
          SubscriptionSignatureVerifier.signatureHeaderName: [signature],
        }),
      ),
    );
    final result = await fetcher.fetch('https://sub.example.com/u/token');
    expect(result.signature, signature);
  });
}
