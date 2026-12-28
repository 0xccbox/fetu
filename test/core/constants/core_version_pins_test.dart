import 'dart:convert';
import 'dart:io';

import 'package:fetu/core/constants/protocol_constants.dart';
import 'package:flutter_test/flutter_test.dart';

/// Проверяет, что версия и контрольные суммы сетевого ядра не разошлись
/// между Dart-константами, установщиками и релизными скриптами.
void main() {
  const version = '1.14.11-lx.62';
  const commit = '20478fd52b92d6334bb3988a8ac1e2a13686100f';
  const aarHash =
      '69d122d8a1d601c7ccc78a0ccaa2c0b37a1c6022710b089b4a168db59f55c02f';
  const windowsExeHash =
      '8f7d207f6ab211fe8c0a9b3dc563af4e7911822c01b4027db6202c7021865f23';
  const cronetHash =
      '605af9efeb8daeab3926f6c3f34e0f075edf31645e2952be2e2a5dca13a97fc2';
  const platformHashes = <String, String>{
    'windows-amd64':
        'a4ed08af83c293c1c2b6a735a89030f81a023461f6108538e17ccd64b6ffe900',
    'windows-arm64':
        '909eaee079230f216f1ebd53d7007e22f2bb4de36c4e558ca87e01c0b611b49b',
    'linux-amd64':
        '29db62f4869367ae1efad0dba46925475d4d76bd02ba8325a3ecc92d18afbbb8',
    'linux-arm64':
        'b360bf9c53ed05ee8a61f90e211d1ed745268029be48e16d8585ac3d1487a7f1',
    'darwin-amd64':
        '7b1671b0a94162ca058b38d3c6de4dad2547f734e48b90ec5b4297b33b1ffbe3',
    'darwin-arm64':
        '1f9d63fe170b1eb44578c1ec7b245d48fb9af9f7c9748d102f704e02c0958696',
  };

  String read(String path) => File(path).readAsStringSync();

  test('версия и хеши ядра синхронизированы между платформами', () {
    expect(ProtocolConstants.singBoxVersion, version);
    expect(read('android/libbox.version').trim(), 'v$version');

    final fetchAndroid = read('tools/fetch_android_libbox.ps1');
    expect(fetchAndroid, contains("[string]\$Version = '$version'"));
    expect(fetchAndroid, contains("'$version' = '$aarHash'"));

    final fetchAndroidSh = read('tools/fetch_android_libbox.sh');
    expect(fetchAndroidSh, contains('VERSION="$version"'));
    expect(fetchAndroidSh, contains('HASH="$aarHash"'));

    final libboxSnapshot = jsonDecode(read('tools/libbox_api_snapshot.json'))
        as Map<String, dynamic>;
    expect(libboxSnapshot['core_version'], version);
    expect(libboxSnapshot['aar_sha256'], aarHash);
    expect(
      (libboxSnapshot['required_abis'] as Map<String, dynamic>).keys.toSet(),
      {'arm64-v8a', 'armeabi-v7a', 'x86', 'x86_64'},
    );

    final desktopPs = read('tools/fetch_singbox_desktop.ps1');
    expect(desktopPs, contains("[string]\$Version = '$version'"));
    expect(desktopPs, contains("-ne '$version'"));
    expect(desktopPs, contains("-eq '$version'"));
    for (final entry in platformHashes.entries) {
      expect(desktopPs, contains(entry.value), reason: entry.key);
    }
    expect(desktopPs, contains("'sing-box.exe' = '$windowsExeHash'"));
    expect(desktopPs, contains("'libcronet.dll' = '$cronetHash'"));

    final desktopSh = read('tools/fetch_singbox_desktop.sh');
    expect(desktopSh, contains('VERSION="$version"'));
    for (final entry in platformHashes.entries.where(
      (entry) => !entry.key.startsWith('windows'),
    )) {
      expect(desktopSh, contains('HASH="${entry.value}"'), reason: entry.key);
    }

    final windowsPs = read('tools/fetch_singbox_windows.ps1');
    expect(windowsPs, contains("[string]\$Version = '$version'"));

    final buildAndroid = read('tools/build_android_libbox.ps1');
    expect(buildAndroid, contains("\$version = '$version'"));
    expect(buildAndroid, contains("\$commit = '$commit'"));

    final buildIos = read('tools/build_ios_libbox.sh');
    expect(buildIos, contains('SING_BOX_REF:-$commit'));
    expect(buildIos, contains('SING_BOX_VERSION:-$version'));

    for (final path in const [
      'service/core_security_windows.go',
      'lib/core/platform/windows/windows_core_lease.dart',
      'tools/install_service_windows.ps1',
    ]) {
      final text = read(path);
      expect(text, contains(windowsExeHash), reason: path);
      expect(text, contains(cronetHash), reason: path);
    }

    expect(
      read('.github/workflows/release.yml'),
      contains('sing-box-lx v$version'),
    );
    expect(
      read('.github/scripts/render_release_notes.py'),
      contains('CORE_VERSION = "v$version"'),
    );
    expect(
      read('service/clash_ready_test.go'),
      contains('sing-box $version'),
    );
    for (final path in const [
      'README.md',
      'README.ru.md',
      'service/README.md',
      'ios/README.md',
    ]) {
      expect(read(path), contains('v$version'), reason: path);
    }
  });

  test('закреплённые хеши релиза имеют формат SHA-256', () {
    for (final hash in <String>[
      aarHash,
      windowsExeHash,
      cronetHash,
      ...platformHashes.values,
    ]) {
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(hash), isTrue, reason: hash);
    }
  });
}
