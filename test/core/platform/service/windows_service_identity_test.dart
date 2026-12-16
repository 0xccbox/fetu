import 'dart:io';

import 'package:fetu/core/platform/service/windows_service_identity.dart';
import 'package:flutter_test/flutter_test.dart';

/// Регрессия: ошибка в байте GUID ProgramData приводила к тому, что
/// приложение не находило `service.json` и показывало «нужна установка
/// для всех пользователей» даже после установки службы.
void main() {
  test('FOLDERID_ProgramData совпадает с KnownFolders.h', () {
    // {62AB5D82-FDC1-4DC3-A9DD-070D1D495D97}, Data1..Data3 little-endian.
    expect(
      folderIdProgramDataBytes,
      const <int>[
        0x82,
        0x5d,
        0xab,
        0x62,
        0xc1,
        0xfd,
        0xc3,
        0x4d,
        0xa9,
        0xdd,
        0x07,
        0x0d,
        0x1d,
        0x49,
        0x5d,
        0x97,
      ],
    );
  });

  test(
    'windowsProgramDataDirectory возвращает системный ProgramData',
    () {
      final fromNative = windowsProgramDataDirectory();
      expect(fromNative, isNotNull);
      expect(
        fromNative!.replaceAll('/', r'\').toLowerCase(),
        Platform.environment['ProgramData']!
            .replaceAll('/', r'\')
            .toLowerCase(),
      );
    },
    skip: Platform.isWindows ? false : 'только Windows',
  );
}
