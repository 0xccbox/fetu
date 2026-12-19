import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:fetu/core/constants/update_trust_constants.dart';
import 'package:fetu/features/settings/services/signed_manifest_source.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestKey {
  _TestKey(this._algorithm, this._keyPair, this.publicKeyBase64);

  final Ed25519 _algorithm;
  final SimpleKeyPair _keyPair;
  final String publicKeyBase64;

  static Future<_TestKey> generate(int seedByte) async {
    final algorithm = Ed25519();
    final keyPair =
        await algorithm.newKeyPairFromSeed(List<int>.filled(32, seedByte));
    final publicKey = await keyPair.extractPublicKey();
    return _TestKey(algorithm, keyPair, base64Encode(publicKey.bytes));
  }

  Future<List<int>> sign(List<int> bytes) async {
    final signature = await _algorithm.sign(bytes, keyPair: _keyPair);
    return signature.bytes;
  }
}

const _endpoint = UpdateManifestEndpoint(
  manifestUrl: 'https://github.com/0xccbox/fetu/releases/download/v1.2.0/'
      'update-manifest.json',
  signatureUrl: 'https://github.com/0xccbox/fetu/releases/download/v1.2.0/'
      'update-manifest.sig',
);

Uint8List _manifest({
  String version = '1.2.0',
  String releasedAt = '2026-12-19T10:00:00Z',
  int schema = UpdateTrustConstants.manifestSchema,
  String? assetUrl,
}) {
  final asset = <String, Object?>{
    'platform': 'android',
    'arch': 'arm64',
    'file': 'Fetu-v$version-android-arm64.apk',
    'sha256': List<String>.filled(64, 'a').join(),
    'size': 1234,
    'urls': <String>[
      assetUrl ??
          'https://github.com/0xccbox/fetu/releases/download/'
              'v$version/Fetu-v$version-android-arm64.apk',
    ],
  };
  return Uint8List.fromList(
    utf8.encode(
      jsonEncode(<String, Object?>{
        'schema': schema,
        'version': version,
        'released_at': releasedAt,
        'notes_url': 'https://github.com/0xccbox/fetu/releases/tag/v$version',
        'assets': [asset],
      }),
    ),
  );
}

SignedManifestSource _source({
  required Map<String, Uint8List?> files,
  required List<String> publicKeys,
  List<UpdateManifestEndpoint> endpoints = const [_endpoint],
}) =>
    SignedManifestSource(
      fetchBytes: (url, _) async => files[url],
      endpoints: endpoints,
      publicKeysBase64: publicKeys,
    );

void main() {
  late _TestKey keyA;
  late _TestKey keyB;

  setUpAll(() async {
    keyA = await _TestKey.generate(1);
    keyB = await _TestKey.generate(2);
  });

  Future<Map<String, Uint8List?>> filesFor(
    Uint8List manifest,
    _TestKey key, {
    UpdateManifestEndpoint endpoint = _endpoint,
    List<int>? signature,
  }) async =>
      {
        endpoint.manifestUrl: manifest,
        endpoint.signatureUrl: Uint8List.fromList(
          signature ?? await key.sign(manifest),
        ),
      };

  group('SignedManifestSource', () {
    test('принимает манифест с верной подписью', () async {
      final manifest = _manifest();
      final source = _source(
        files: await filesFor(manifest, keyA),
        publicKeys: [keyA.publicKeyBase64],
      );

      final result = await source.fetchLatest(currentVersion: '1.1.0');

      expect(result, isNotNull);
      expect(result!.version, '1.2.0');
      expect(result.releasedAt, DateTime.utc(2026, 12, 19, 10));
      expect(result.assets, hasLength(1));
      expect(result.assets.single.size, 1234);
    });

    test('подмена байт после подписи отклоняется', () async {
      final manifest = _manifest();
      final files = await filesFor(manifest, keyA);
      final tampered = Uint8List.fromList(manifest)..[manifest.length - 2] ^= 1;
      files[_endpoint.manifestUrl] = tampered;
      final source = _source(
        files: files,
        publicKeys: [keyA.publicKeyBase64],
      );

      expect(await source.fetchLatest(currentVersion: '1.1.0'), isNull);
    });

    test('подпись чужим ключом отклоняется', () async {
      final manifest = _manifest();
      final source = _source(
        files: await filesFor(manifest, keyA),
        publicKeys: [keyB.publicKeyBase64],
      );

      expect(await source.fetchLatest(currentVersion: '1.1.0'), isNull);
    });

    test('подпись запасным ключом принимается (ротация)', () async {
      final manifest = _manifest();
      final source = _source(
        files: await filesFor(manifest, keyB),
        publicKeys: [keyA.publicKeyBase64, keyB.publicKeyBase64],
      );

      final result = await source.fetchLatest(currentVersion: '1.1.0');
      expect(result, isNotNull);
      expect(result!.version, '1.2.0');
    });

    test('неподдерживаемая схема отклоняется', () async {
      final manifest =
          _manifest(schema: UpdateTrustConstants.manifestSchema + 1);
      final source = _source(
        files: await filesFor(manifest, keyA),
        publicKeys: [keyA.publicKeyBase64],
      );

      expect(await source.fetchLatest(currentVersion: '1.1.0'), isNull);
    });

    test('версия ниже установленной отвергается как откат', () async {
      final manifest = _manifest(version: '1.0.0');
      final source = _source(
        files: await filesFor(manifest, keyA),
        publicKeys: [keyA.publicKeyBase64],
      );

      expect(await source.fetchLatest(currentVersion: '1.2.0'), isNull);
    });

    test('released_at старше уже виденного отвергается', () async {
      final manifest = _manifest();
      final source = _source(
        files: await filesFor(manifest, keyA),
        publicKeys: [keyA.publicKeyBase64],
      );

      final result = await source.fetchLatest(
        currentVersion: '1.1.0',
        lastSeenReleasedAt: DateTime.utc(2026, 12, 20),
      );
      expect(result, isNull);
    });

    test('релиз в другие сутки не считается откатом', () async {
      final manifest = _manifest();
      final source = _source(
        files: await filesFor(manifest, keyA),
        publicKeys: [keyA.publicKeyBase64],
      );

      final result = await source.fetchLatest(
        currentVersion: '1.1.0',
        lastSeenReleasedAt: DateTime.utc(2026, 12, 18),
      );
      expect(result, isNotNull);
    });

    test('чужая ссылка в assets отклоняется любой', () async {
      for (final url in <String>[
        'https://evil.example/Fetu.apk',
        'http://github.com/0xccbox/fetu/releases/download/v1.2.0/Fetu.apk',
        'https://github.com/another/repo/releases/download/v1.2.0/Fetu.apk',
        'https://cdn.jsdelivr.net/gh/another/repo@main/Fetu.apk',
      ]) {
        final manifest = _manifest(assetUrl: url);
        final source = _source(
          files: await filesFor(manifest, keyA),
          publicKeys: [keyA.publicKeyBase64],
        );
        expect(
          await source.fetchLatest(currentVersion: '1.1.0'),
          isNull,
          reason: url,
        );
      }
    });

    test('ссылка jsDelivr на свой репозиторий допускается', () async {
      final manifest = _manifest(
        assetUrl:
            'https://cdn.jsdelivr.net/gh/0xccbox/fetu@main/Fetu-v1.2.0.apk',
      );
      final source = _source(
        files: await filesFor(manifest, keyA),
        publicKeys: [keyA.publicKeyBase64],
      );

      expect(await source.fetchLatest(currentVersion: '1.1.0'), isNotNull);
    });

    test('переполнение размера отклоняется до проверки подписи', () async {
      final huge = Uint8List(UpdateTrustConstants.maxManifestBytes + 1);
      var signatureFetched = false;
      final source = SignedManifestSource(
        fetchBytes: (url, _) async {
          if (url == _endpoint.signatureUrl) {
            signatureFetched = true;
            return Uint8List(64);
          }
          return huge;
        },
        endpoints: const [_endpoint],
        publicKeysBase64: [keyA.publicKeyBase64],
      );

      expect(await source.fetchLatest(currentVersion: '1.1.0'), isNull);
      expect(signatureFetched, isFalse);
    });

    test('оба источника недоступны — null', () async {
      const second = UpdateManifestEndpoint(
        manifestUrl: 'https://cdn.jsdelivr.net/gh/0xccbox/fetu@update-feed/'
            'update-manifest.json',
        signatureUrl: 'https://cdn.jsdelivr.net/gh/0xccbox/fetu@update-feed/'
            'update-manifest.sig',
      );
      final source = _source(
        files: const <String, Uint8List?>{},
        publicKeys: [keyA.publicKeyBase64],
        endpoints: const [_endpoint, second],
      );

      expect(await source.fetchLatest(currentVersion: '1.1.0'), isNull);
    });

    test('второй источник подхватывает, если первый сломан', () async {
      const second = UpdateManifestEndpoint(
        manifestUrl: 'https://cdn.jsdelivr.net/gh/0xccbox/fetu@update-feed/'
            'update-manifest.json',
        signatureUrl: 'https://cdn.jsdelivr.net/gh/0xccbox/fetu@update-feed/'
            'update-manifest.sig',
      );
      final manifest = _manifest();
      final source = _source(
        files: await filesFor(manifest, keyA, endpoint: second),
        publicKeys: [keyA.publicKeyBase64],
        endpoints: const [_endpoint, second],
      );

      expect(await source.fetchLatest(currentVersion: '1.1.0'), isNotNull);
    });

    test('подпись неверной длины отклоняется', () async {
      final manifest = _manifest();
      final source = _source(
        files: await filesFor(
          manifest,
          keyA,
          signature: List<int>.filled(63, 1),
        ),
        publicKeys: [keyA.publicKeyBase64],
      );

      expect(await source.fetchLatest(currentVersion: '1.1.0'), isNull);
    });

    test('released_at не в UTC отклоняется', () async {
      final manifest = _manifest(releasedAt: '2026-12-19T10:00:00+03:00');
      final source = _source(
        files: await filesFor(manifest, keyA),
        publicKeys: [keyA.publicKeyBase64],
      );

      expect(await source.fetchLatest(currentVersion: '1.1.0'), isNull);
    });
  });

  group('UpdateTrustConstants.isAllowedAssetUrl', () {
    test('пропускает только официальные HTTPS-адреса', () {
      expect(
        UpdateTrustConstants.isAllowedAssetUrl(
          'https://github.com/0xccbox/fetu/releases/download/v1.2.0/Fetu.apk',
        ),
        isTrue,
      );
      expect(
        UpdateTrustConstants.isAllowedAssetUrl(
          'https://cdn.jsdelivr.net/gh/0xccbox/fetu@update-feed/Fetu.apk',
        ),
        isTrue,
      );
      expect(
        UpdateTrustConstants.isAllowedAssetUrl(
          'https://github.com/0xccbox/fetu/releases/download/v1.2.0/'
          'Fetu.apk?download=1',
        ),
        isFalse,
      );
      expect(
        UpdateTrustConstants.isAllowedAssetUrl(
          'https://user@github.com/0xccbox/fetu/releases/download/v1/Fetu.apk',
        ),
        isFalse,
      );
      expect(
        UpdateTrustConstants.isAllowedAssetUrl(
          'https://github.com/0xccbox/fetu/releases/download/',
        ),
        isFalse,
      );
      expect(
        UpdateTrustConstants.isAllowedAssetUrl(
          'https://evil.example/0xccbox/fetu/releases/download/v1/Fetu.apk',
        ),
        isFalse,
      );
    });
  });
}
