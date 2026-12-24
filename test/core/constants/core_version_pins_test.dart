import 'dart:convert';
import 'dart:io';

import 'package:fetu/core/constants/protocol_constants.dart';
import 'package:flutter_test/flutter_test.dart';

/// Проверяет, что версия и контрольные суммы сетевого ядра не разошлись
/// между Dart-константами, установщиками и релизными скриптами.
void main() {
  const version = '1.14.10-lx.60';
  const commit = '441a445bf73c86437e190bf23faeeafc1b4316a4';
  const aarHash =
      '86673a2eadf79781387d6a496e479bb5b88872fc787a95ae81c4b5445245c59d';
  const windowsExeHash =
      '9b1f56877db5c05b67687180cd06b13c91e1545176fe4e4e2f1445468f1e9fcc';
  const cronetHash =
      '605af9efeb8daeab3926f6c3f34e0f075edf31645e2952be2e2a5dca13a97fc2';
  const platformHashes = <String, String>{
    'windows-amd64':
        '659fd316198ea4dd140f15d3960988a87a4d574b5ab3a4c69a6c8cd946c43c6f',
    'windows-arm64':
        'bb98a578d5917189dd65567c601d87ce5680e6815a775246de23ed92410b4fa5',
    'linux-amd64':
        '0ae6374b201a45af9c45b95afd43692174aafcd97c0bf3a69adf5969324825ed',
    'linux-arm64':
        'c8ebc5d022588281d6745e7834a80823a95c4e4c7d839a738a409712727a3ed7',
    'darwin-amd64':
        'ed8ab2e2c76b62966d506738ab207e92e1a96a64110119d2112e5d8e170030b4',
    'darwin-arm64':
        '4312a92badb1f5be7ff88c491c030ce974992296fa38f8ebb9d7fdfc8da7cb1b',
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
