import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fetu/core/platform/native_vpn_models.dart';
import 'package:fetu/core/platform/windows/windows_core_lease.dart';
import 'package:fetu/core/platform/windows/windows_core_process.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group(
    'WindowsCoreLease',
    () {
      const abcSha256 =
          'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
      const emptySha256 =
          'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';
      late Directory directory;
      late File core;
      late File cronet;
      late String cronetSha256;

      setUp(() async {
        directory = await Directory.systemTemp.createTemp('Fetu core lease ');
        core = File('${directory.path}\\sing-box.exe');
        cronet = File('${directory.path}\\libcronet.dll');
        await core.writeAsString('abc');
        final contents = Uint8List.fromList(
          List<int>.generate(140000, (index) => index % 251),
        );
        await cronet.writeAsBytes(contents);
        cronetSha256 = sha256.convert(contents).toString();
      });

      tearDown(() async {
        await directory.delete(recursive: true);
      });

      Future<WindowsCoreLease> acquire({String executableHash = abcSha256}) =>
          WindowsCoreLease.acquireForTesting(
            core.path.replaceAll(r'\', '/'),
            executableSha256: executableHash,
            cronetSha256: cronetSha256,
          );

      test('holds both verified files and releases them on close', () async {
        final lease = await acquire();
        addTearDown(lease.close);
        expect(lease.executable, startsWith(r'\\?\'));
        expect(
          Directory(File(lease.executable).parent.path).existsSync(),
          isTrue,
        );
        expect(lease.executable, endsWith(r'\sing-box.exe'));
        expect(await File(lease.executable).readAsString(), 'abc');

        for (final file in [core, cronet]) {
          await expectLater(
            file.open(mode: FileMode.append).then((handle) => handle.close()),
            throwsA(isA<FileSystemException>()),
          );
        }

        lease.close();
        lease.close();
        for (final file in [core, cronet]) {
          await (await file.open(mode: FileMode.append)).close();
        }
      });

      test('normalizes a long path within the DOS launch limit', () async {
        final padding = ''.padLeft(230 - directory.path.length, 'a');
        final nested = await Directory('${directory.path}\\$padding').create();
        core = await core.copy('${nested.path}\\sing-box.exe');
        cronet = await cronet.copy('${nested.path}\\libcronet.dll');

        final lease = await acquire();
        addTearDown(lease.close);
        expect(lease.executable, endsWith('$padding\\sing-box.exe'));
      });

      test('rejects an oversized DLL before checking hashes', () async {
        final handle = await cronet.open(mode: FileMode.append);
        try {
          await handle.truncate(32 * 1024 * 1024 + 1);
        } finally {
          await handle.close();
        }

        await expectLater(
          acquire(executableHash: emptySha256),
          throwsA(
            isA<FileSystemException>().having(
              (error) => error.message,
              'message',
              'Windows core files exceed size limit',
            ),
          ),
        );
      });

      test('rejects a wrong executable hash and releases both files', () async {
        await expectLater(
          acquire(executableHash: emptySha256),
          throwsA(
            isA<FileSystemException>().having(
              (error) => error.message,
              'message',
              'Unexpected SHA-256 for sing-box.exe',
            ),
          ),
        );
        for (final file in [core, cronet]) {
          await (await file.open(mode: FileMode.append)).close();
        }
      });

      test('rejects a wrong DLL hash and releases both files', () async {
        cronetSha256 = emptySha256;
        await expectLater(
          acquire(),
          throwsA(
            isA<FileSystemException>().having(
              (error) => error.message,
              'message',
              'Unexpected SHA-256 for libcronet.dll',
            ),
          ),
        );
        for (final file in [core, cronet]) {
          await (await file.open(mode: FileMode.append)).close();
        }
      });

      test('rejects synthetic files with the production pins', () async {
        await expectLater(
          WindowsCoreLease.acquire(core.path),
          throwsA(
            isA<FileSystemException>().having(
              (error) => error.message,
              'message',
              'Unexpected SHA-256 for sing-box.exe',
            ),
          ),
        );
      });
      test('start and checkConfig reject untrusted Windows core files',
          () async {
        final integrityError = throwsA(
          isA<VpnChannelException>().having(
            (error) => error.code,
            'code',
            'VPN_CORE_INTEGRITY_FAILED',
          ),
        );
        await expectLater(
          SystemCoreProcess.start(core.path, []),
          integrityError,
        );
        await expectLater(
          SystemCoreProcess.checkConfig(core.path, '{}'),
          integrityError,
        );
      });
    },
    skip: !Platform.isWindows,
  );
}
