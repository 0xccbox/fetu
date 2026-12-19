import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:fetu/core/constants/app_constants.dart';
import 'package:fetu/core/constants/settings_constants.dart';
import 'package:fetu/core/constants/update_trust_constants.dart';
import 'package:fetu/features/settings/services/app_update_checker.dart';
import 'package:fetu/features/settings/services/signed_manifest_source.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

const _endpoint = UpdateManifestEndpoint(
  manifestUrl: 'https://github.com/0xccbox/fetu/releases/download/v1.2.0/'
      'update-manifest.json',
  signatureUrl: 'https://github.com/0xccbox/fetu/releases/download/v1.2.0/'
      'update-manifest.sig',
);

class _Key {
  _Key(this._algorithm, this._keyPair, this.publicKey);

  final Ed25519 _algorithm;
  final SimpleKeyPair _keyPair;
  final String publicKey;

  static Future<_Key> create() async {
    final algorithm = Ed25519();
    final keyPair = await algorithm.newKeyPairFromSeed(List<int>.filled(32, 7));
    final publicKey = await keyPair.extractPublicKey();
    return _Key(algorithm, keyPair, base64Encode(publicKey.bytes));
  }

  Future<List<int>> sign(List<int> bytes) async =>
      (await _algorithm.sign(bytes, keyPair: _keyPair)).bytes;
}

Uint8List _manifest({
  String version = '1.2.0',
  String releasedAt = '2026-12-19T10:00:00Z',
  String? notesUrl,
}) {
  final asset = <String, Object?>{
    'platform': 'android',
    'arch': 'arm64',
    'file': 'Fetu-v$version-android-arm64.apk',
    'sha256': List<String>.filled(64, 'a').join(),
    'size': 1234,
    'urls': <String>[
      'https://github.com/0xccbox/fetu/releases/download/'
          'v$version/Fetu-v$version-android-arm64.apk',
    ],
  };
  return Uint8List.fromList(
    utf8.encode(
      jsonEncode(<String, Object?>{
        'schema': UpdateTrustConstants.manifestSchema,
        'version': version,
        'released_at': releasedAt,
        'notes_url': notesUrl ??
            'https://github.com/0xccbox/fetu/releases/tag/v$version',
        'assets': [asset],
      }),
    ),
  );
}

Future<SignedManifestSource> _signedSource(
  _Key key, {
  String version = '1.2.0',
  String releasedAt = '2026-12-19T10:00:00Z',
  String? notesUrl,
}) async {
  final manifest = _manifest(
    version: version,
    releasedAt: releasedAt,
    notesUrl: notesUrl,
  );
  final signature = await key.sign(manifest);
  return SignedManifestSource(
    fetchBytes: (url, _) async {
      if (url == _endpoint.manifestUrl) return manifest;
      if (url == _endpoint.signatureUrl) {
        return Uint8List.fromList(signature);
      }
      return null;
    },
    endpoints: const [_endpoint],
    publicKeysBase64: [key.publicKey],
  );
}

SignedManifestSource _noManifest() => SignedManifestSource(
      fetchBytes: (_, __) async => null,
      endpoints: const [_endpoint],
      publicKeysBase64: const [],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Key key;
  setUpAll(() async {
    key = await _Key.create();
  });

  test('подписанный манифест новее установленной версии', () async {
    final checker = AppUpdateChecker(
      currentVersionProvider: () => '1.1.0',
      signedManifestSource: await _signedSource(key),
      fetchJson: (_) async => throw StateError('legacy must not be used'),
    );

    final result = await checker.checkLatest();

    expect(result.status, AppUpdateStatus.available);
    expect(result.source, AppUpdateCheckSource.signedManifest);
    expect(result.latestVersion, '1.2.0');
    expect(result.manifest, isNotNull);
    expect(
      result.releaseUrl,
      'https://github.com/0xccbox/fetu/releases/tag/v1.2.0',
    );
  });

  test('подписанный манифест совпадает с установленной версией', () async {
    final checker = AppUpdateChecker(
      currentVersionProvider: () => '1.2.0',
      signedManifestSource: await _signedSource(key),
      fetchJson: (_) async => throw StateError('legacy must not be used'),
    );

    final result = await checker.checkLatest();

    expect(result.status, AppUpdateStatus.upToDate);
    expect(result.source, AppUpdateCheckSource.signedManifest);
  });

  test('при сбое подписи остаётся старый путь: версия и страница', () async {
    final checker = AppUpdateChecker(
      currentVersionProvider: () => '1.1.0',
      signedManifestSource: _noManifest(),
      fetchJson: (_) async => <String, Object?>{
        'tag_name': 'v1.3.0',
        'html_url': 'https://github.com/0xccbox/fetu/releases/tag/v1.3.0',
      },
    );

    final result = await checker.checkLatest();

    expect(result.status, AppUpdateStatus.available);
    expect(result.source, AppUpdateCheckSource.releasePageFallback);
    expect(result.latestVersion, '1.3.0');
    expect(result.manifest, isNull);
  });

  test('без подписи и без новой версии — error, а не «обновлений нет»',
      () async {
    final checker = AppUpdateChecker(
      currentVersionProvider: () => '1.2.0',
      signedManifestSource: _noManifest(),
      fetchJson: (_) async => <String, Object?>{'tag_name': 'v1.2.0'},
    );

    final result = await checker.checkLatest();

    expect(result.status, AppUpdateStatus.error);
    expect(result.source, AppUpdateCheckSource.none);
  });

  test('без подписи и без сети — error', () async {
    final checker = AppUpdateChecker(
      currentVersionProvider: () => '1.2.0',
      signedManifestSource: _noManifest(),
      fetchJson: (_) async => throw StateError('offline'),
    );

    final result = await checker.checkLatest();
    expect(result.status, AppUpdateStatus.error);
  });

  test('версия манифеста ниже установленной — откат, не «обновление»',
      () async {
    final checker = AppUpdateChecker(
      currentVersionProvider: () => '1.3.0',
      signedManifestSource: await _signedSource(key, version: '1.2.0'),
      fetchJson: (_) async => throw StateError('legacy must not be used'),
    );

    final result = await checker.checkLatest();

    expect(result.status, AppUpdateStatus.error);
  });

  test('released_at запоминается между проверками и защищает от отката',
      () async {
    final storage = TestStorage();
    final first = AppUpdateChecker(
      currentVersionProvider: () => '1.1.0',
      signedManifestSource: await _signedSource(key),
      storage: storage,
      fetchJson: (_) async => throw StateError('legacy must not be used'),
    );
    expect((await first.checkLatest()).status, AppUpdateStatus.available);
    expect(
      await storage.read(
        key: SettingsConstants.updateSeenReleasedAtStorageKey,
      ),
      DateTime.utc(2026, 12, 19, 10).toIso8601String(),
    );

    final second = AppUpdateChecker(
      currentVersionProvider: () => '1.2.0',
      signedManifestSource: await _signedSource(
        key,
        version: '1.3.0',
        releasedAt: '2026-12-01T00:00:00Z',
      ),
      storage: storage,
      fetchJson: (_) async => throw StateError('legacy must not be used'),
    );
    final result = await second.checkLatest();
    expect(result.status, AppUpdateStatus.error);
  });

  test('недоверенная notes_url заменяется официальной страницей релизов',
      () async {
    final checker = AppUpdateChecker(
      currentVersionProvider: () => '1.1.0',
      signedManifestSource: await _signedSource(
        key,
        notesUrl: 'https://evil.example/release',
      ),
      fetchJson: (_) async => throw StateError('legacy must not be used'),
    );

    final result = await checker.checkLatest();

    expect(result.status, AppUpdateStatus.available);
    expect(result.releaseUrl, AppConstants.latestReleaseWebUrl);
  });
}
