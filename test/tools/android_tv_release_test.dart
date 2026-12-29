import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fetu/core/constants/update_trust_constants.dart';
import 'package:fetu/features/settings/models/update_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  group('Android TV: релизный APK для 32-битного ARM', () {
    test('Gradle выбирает ABI упаковываемого APK из target-platform Flutter',
        () {
      final gradle = _read('android/app/build.gradle');

      expect(gradle, contains("'android-arm'  : 'armeabi-v7a'"));
      expect(gradle, contains("'android-arm64': 'arm64-v8a'"));
      expect(gradle, contains("project.findProperty('target-platform')"));
      expect(gradle, contains('ndk.abiFilters.addAll(releaseAbis)'));
      expect(gradle, isNot(contains("ndk.abiFilters.add('arm64-v8a')")));
      // AAB для Google Play удерживается в arm64-v8a даже без флага Flutter.
      expect(gradle, contains('def buildingBundle'));
      expect(gradle, contains("releaseAbis = ['arm64-v8a']"));
      expect(gradle, contains('releaseAbis = requestedReleaseAbis.findAll'));
      // Для прямых release-APK включены сжатие нативных библиотек и подписи v1+v2+v3
      // (совместимость со старыми Android TV / Xiaomi на Android 9 и малым объёмом памяти).
      expect(gradle, contains('enableV1Signing = true'));
      expect(gradle, contains('enableV2Signing = true'));
      expect(gradle, contains('enableV3Signing = true'));
      expect(gradle, contains('useLegacyPackaging = true'));
    });

    test('Gradle-проверка ядра знает ELF32 для armeabi-v7a и 16 КБ для arm64',
        () {
      final gate = _read('android/gradle/verify_tunnel_cores.gradle');

      expect(gate, contains("'arm64-v8a'  : [2, 183, 16L * 1024]"));
      expect(gate, contains("'armeabi-v7a': [1, 40, 4L * 1024]"));
      expect(gate, contains('verifyLibboxForAbi'));
    });

    test('релиз собирает универсальный TV-APK, проверяет его и отдаёт /tv/',
        () {
      final workflow = _read('.github/workflows/release.yml');

      expect(workflow, contains('--target-platform android-arm,android-arm64'));
      expect(workflow, contains(r'Fetu-${RELEASE_TAG}-android-tv.apk'));
      expect(
        workflow,
        contains('("android", "arm64+armeabi-v7a", "Fetu-android-tv.apk")'),
      );
      // В релизе остаётся один APK на платформу: стабильное имя готовится до
      // манифеста, контрольных сумм и заметок, без дублирующей versioned-копии.
      expect(
        workflow.indexOf('Prepare stable download aliases'),
        lessThan(workflow.indexOf('Generate update manifest and checksums')),
      );
      expect(workflow, isNot(contains('versioned copy')));
      // AAB для Google Play остаётся только arm64-v8a.
      expect(workflow, contains('--target-platform android-arm64'));
      expect(workflow, contains('android-arm64.apk" "arm64-v8a"'));
      expect(workflow, contains('android-tv.apk" "arm64-v8a,armeabi-v7a"'));
      expect(workflow, contains('-ExpectedAbis "arm64-v8a"'));

      final aliases = _read('.github/scripts/prepare_stable_aliases.sh');
      expect(
        aliases,
        contains(r'"Fetu-${tag}-android-tv.apk:Fetu-android-tv.apk"'),
      );
      expect(aliases, contains(r'mv -f -- "${assets_dir}/${source_name}"'));
      expect(
        aliases,
        contains(r'sha256sum "$stable_name" > "${stable_name}.sha256"'),
      );

      final verifier = _read('.github/scripts/verify_android_release.ps1');
      expect(
        verifier,
        contains(r"$allowedApkAbis = @('arm64-v8a', 'armeabi-v7a')"),
      );
      expect(verifier, contains(r'[string[]]$ExpectedAbis'));
      expect(verifier, contains(r'$wantedAbis'));
      expect(verifier, contains(r"foreach ($scheme in @('v1', 'v2', 'v3'))"));
      expect(verifier, contains('extractNativeLibs'));
      expect(verifier, contains('libolcrtc.so'));
      expect(verifier, contains('libstormdns.so'));
      for (final library in ['libbox.so', 'libflutter.so', 'libapp.so']) {
        expect(verifier, contains(library));
      }
      expect(
        _read('tools/build_release.ps1'),
        contains("-ExpectedAbis 'arm64-v8a,armeabi-v7a'"),
      );

      final tvPage = _read('site/tv/index.html');
      expect(tvPage, contains('Fetu-android-tv.apk'));
      expect(tvPage, isNot(contains('Fetu-android-arm64.apk')));
      expect(_read('site/app.js'), contains('androidTv'));
      expect(_read('site/app.js'), contains(r'/-android-tv\.apk$/i'));
    });

    test('манифест обновлений принимает универсальную ARM-запись', () {
      Map<String, Object?> asset(String arch, String suffix) => {
            'platform': 'android',
            'arch': arch,
            'file': 'Fetu-v1.8.2-android-$suffix.apk',
            'sha256':
                List<String>.filled(64, suffix == 'arm64' ? 'a' : 'b').join(),
            'size': 456,
            'urls': [
              'https://github.com/0xccbox/fetu/releases/download/'
                  'v1.8.2/Fetu-v1.8.2-android-$suffix.apk',
            ],
          };
      final manifest = <String, Object?>{
        'schema': UpdateTrustConstants.manifestSchema,
        'version': '1.8.2',
        'released_at': '2026-12-22T10:00:00Z',
        'notes_url': 'https://github.com/0xccbox/fetu/releases/tag/v1.8.2',
        'assets': [
          asset('arm64', 'arm64'),
          asset('arm64+armeabi-v7a', 'tv'),
        ],
      };

      final parsed = UpdateManifest.tryParse(
        Uint8List.fromList(utf8.encode(jsonEncode(manifest))),
      );

      expect(parsed, isNotNull);
      expect(parsed!.assets, hasLength(2));
      expect(parsed.assets.last.arch, 'arm64+armeabi-v7a');
      expect(parsed.assets.last.file, 'Fetu-v1.8.2-android-tv.apk');
    });
  });
}
