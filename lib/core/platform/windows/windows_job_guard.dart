/// Job Object Windows: завершает `sing-box.exe` вместе с приложением.
library;

import 'dart:ffi' as ffi;
import 'dart:io';

import 'package:ffi/ffi.dart';

import '../../constants/windows_core_constants.dart';

typedef _CreateJobNative = ffi.IntPtr Function(
  ffi.Pointer<ffi.Void>,
  ffi.Pointer<Utf16>,
);
typedef _CreateJobDart = int Function(
  ffi.Pointer<ffi.Void>,
  ffi.Pointer<Utf16>,
);
typedef _SetInfoNative = ffi.Int32 Function(
  ffi.IntPtr,
  ffi.Int32,
  ffi.Pointer<ffi.Void>,
  ffi.Uint32,
);
typedef _SetInfoDart = int Function(
  int,
  int,
  ffi.Pointer<ffi.Void>,
  int,
);
typedef _OpenProcessNative = ffi.IntPtr Function(
  ffi.Uint32,
  ffi.Int32,
  ffi.Uint32,
);
typedef _OpenProcessDart = int Function(int, int, int);
typedef _AssignNative = ffi.Int32 Function(ffi.IntPtr, ffi.IntPtr);
typedef _AssignDart = int Function(int, int);
typedef _CloseNative = ffi.Int32 Function(ffi.IntPtr);
typedef _CloseDart = int Function(int);

/// Привязывает дочерние процессы к Job Object с `KILL_ON_JOB_CLOSE`.
///
/// Если приложение падает или закрыто без отключения, Windows сама завершает
/// ядро, и TUN-маршруты не остаются в системе. Все ошибки FFI не фатальны:
/// привязка — страховка, а не основной механизм остановки.
class WindowsJobGuard {
  int _job = 0;
  bool _failed = false;

  /// Привязывает процесс с [pid] к заданию. Returns: удалось ли.
  bool attach(int pid) {
    if (!Platform.isWindows || _failed) return false;
    try {
      final kernel = ffi.DynamicLibrary.open('kernel32.dll');
      final openProcess =
          kernel.lookupFunction<_OpenProcessNative, _OpenProcessDart>(
        'OpenProcess',
      );
      final assign = kernel.lookupFunction<_AssignNative, _AssignDart>(
        'AssignProcessToJobObject',
      );
      final close = kernel.lookupFunction<_CloseNative, _CloseDart>(
        'CloseHandle',
      );
      if (_job == 0 && !_createJob(kernel, close)) {
        _failed = true;
        return false;
      }
      final process = openProcess(
        WindowsCoreConstants.processJobAccess,
        0,
        pid,
      );
      if (process == 0) return false;
      final ok = assign(_job, process) != 0;
      close(process);
      return ok;
    } on Object {
      _failed = true;
      return false;
    }
  }

  bool _createJob(ffi.DynamicLibrary kernel, _CloseDart close) {
    final create = kernel.lookupFunction<_CreateJobNative, _CreateJobDart>(
      'CreateJobObjectW',
    );
    final setInfo = kernel.lookupFunction<_SetInfoNative, _SetInfoDart>(
      'SetInformationJobObject',
    );
    final job = create(ffi.nullptr, ffi.nullptr);
    if (job == 0) return false;
    final info = calloc<ffi.Uint8>(WindowsCoreConstants.jobExtendedLimitSize);
    try {
      info.cast<ffi.Uint32>()[WindowsCoreConstants.jobLimitFlagsIndex] =
          WindowsCoreConstants.jobKillOnClose;
      final ok = setInfo(
        job,
        WindowsCoreConstants.jobExtendedLimitClass,
        info.cast<ffi.Void>(),
        WindowsCoreConstants.jobExtendedLimitSize,
      );
      if (ok == 0) {
        close(job);
        return false;
      }
      _job = job;
      return true;
    } finally {
      calloc.free(info);
    }
  }
}
