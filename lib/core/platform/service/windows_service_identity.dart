/// Проверяет локальный адрес службы через сведения ядра Windows о процессе.
library;

import 'dart:ffi' as ffi;

import 'package:ffi/ffi.dart';

/// FOLDERID_ProgramData ({62AB5D82-FDC1-4DC3-A9DD-070D1D495D97}) в том виде,
/// в каком его принимает `SHGetKnownFolderPath`: поля Data1..Data3 хранятся
/// в little-endian. Ошибка в одном байте ломает поиск службы на Windows.
const List<int> folderIdProgramDataBytes = <int>[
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
];

/// Системный ProgramData из Windows Known Folders, независимо от окружения.
String? windowsProgramDataDirectory() {
  final shell32 = ffi.DynamicLibrary.open('shell32.dll');
  final folderPath = shell32.lookupFunction<
      ffi.Int32 Function(
        ffi.Pointer<ffi.Uint8>,
        ffi.Uint32,
        ffi.IntPtr,
        ffi.Pointer<ffi.Pointer<Utf16>>,
      ),
      int Function(
        ffi.Pointer<ffi.Uint8>,
        int,
        int,
        ffi.Pointer<ffi.Pointer<Utf16>>,
      )>('SHGetKnownFolderPath');
  final free = ffi.DynamicLibrary.open('ole32.dll').lookupFunction<
      ffi.Void Function(ffi.Pointer<ffi.Void>),
      void Function(ffi.Pointer<ffi.Void>)>('CoTaskMemFree');
  final folder = calloc<ffi.Uint8>(16);
  final result = calloc<ffi.Pointer<Utf16>>();
  folder.asTypedList(16).setAll(0, folderIdProgramDataBytes);
  try {
    return folderPath(folder, 0, 0, result) == 0 && result.value != ffi.nullptr
        ? result.value.toDartString()
        : null;
  } finally {
    free(result.value.cast());
    calloc.free(result);
    calloc.free(folder);
  }
}

/// Проверяет, что loopback-порт слушает зарегистрированная Windows-служба Fetu.
bool isWindowsFetuServicePort(int port) {
  final pid = _runningServiceProcess();
  return pid != 0 && windowsProcessOwnsLoopbackListener(port, pid);
}

int _runningServiceProcess() {
  final scm = ffi.DynamicLibrary.open('advapi32.dll');
  final openManager = scm.lookupFunction<
      ffi.IntPtr Function(ffi.Pointer<Utf16>, ffi.Pointer<Utf16>, ffi.Uint32),
      int Function(ffi.Pointer<Utf16>, ffi.Pointer<Utf16>, int)>(
    'OpenSCManagerW',
  );
  final openService = scm.lookupFunction<
      ffi.IntPtr Function(ffi.IntPtr, ffi.Pointer<Utf16>, ffi.Uint32),
      int Function(int, ffi.Pointer<Utf16>, int)>('OpenServiceW');
  final close =
      scm.lookupFunction<ffi.Int32 Function(ffi.IntPtr), int Function(int)>(
    'CloseServiceHandle',
  );
  final query = scm.lookupFunction<
      ffi.Int32 Function(
        ffi.IntPtr,
        ffi.Int32,
        ffi.Pointer<ffi.Uint32>,
        ffi.Uint32,
        ffi.Pointer<ffi.Uint32>,
      ),
      int Function(
        int,
        int,
        ffi.Pointer<ffi.Uint32>,
        int,
        ffi.Pointer<ffi.Uint32>,
      )>('QueryServiceStatusEx');
  const connect = 0x0001;
  const queryStatus = 0x0004;
  const running = 4;
  const statusProcessInfo = 0;
  const statusWords = 9;
  final manager = openManager(ffi.nullptr, ffi.nullptr, connect);
  if (manager == 0) return 0;
  final name = 'FetuVpnService'.toNativeUtf16();
  final status = calloc<ffi.Uint32>(statusWords);
  final needed = calloc<ffi.Uint32>();
  final service = openService(manager, name, queryStatus);
  try {
    if (service == 0 ||
        query(service, statusProcessInfo, status, statusWords * 4, needed) ==
            0 ||
        status[1] != running) {
      return 0;
    }
    return status[7];
  } finally {
    if (service != 0) close(service);
    close(manager);
    calloc.free(name);
    calloc.free(status);
    calloc.free(needed);
  }
}

/// Checks the kernel's recorded owner of a Windows IPv4 loopback listener.
bool windowsProcessOwnsLoopbackListener(int port, int pid) {
  final table = ffi.DynamicLibrary.open('iphlpapi.dll').lookupFunction<
      ffi.Uint32 Function(
        ffi.Pointer<ffi.Uint32>,
        ffi.Pointer<ffi.Uint32>,
        ffi.Int32,
        ffi.Uint32,
        ffi.Int32,
        ffi.Uint32,
      ),
      int Function(
        ffi.Pointer<ffi.Uint32>,
        ffi.Pointer<ffi.Uint32>,
        int,
        int,
        int,
        int,
      )>('GetExtendedTcpTable');
  const addressFamilyIpv4 = 2;
  const tcpTableOwnerPidListener = 3;
  const bufferTooSmall = 122;
  const rowWords = 6;
  const maxTableBytes = 4 * 1024 * 1024;
  const loopback = 0x0100007f;
  final size = calloc<ffi.Uint32>();
  try {
    if (table(
          ffi.nullptr,
          size,
          0,
          addressFamilyIpv4,
          tcpTableOwnerPidListener,
          0,
        ) !=
        bufferTooSmall) {
      return false;
    }
    final bytes = size.value;
    if (bytes < 4 || bytes > maxTableBytes) return false;
    final rows = calloc<ffi.Uint32>((bytes + 3) ~/ 4);
    try {
      if (table(
            rows,
            size,
            0,
            addressFamilyIpv4,
            tcpTableOwnerPidListener,
            0,
          ) !=
          0) {
        return false;
      }
      final count = rows[0];
      if (count > (bytes - 4) ~/ (rowWords * 4)) return false;
      final networkPort = ((port & 0xff) << 8) | (port >> 8);
      for (var i = 0; i < count; i++) {
        final offset = 1 + i * rowWords;
        if (rows[offset + 1] == loopback &&
            rows[offset + 2] & 0xffff == networkPort &&
            rows[offset + 5] == pid) {
          return true;
        }
      }
      return false;
    } finally {
      calloc.free(rows);
    }
  } finally {
    calloc.free(size);
  }
}
