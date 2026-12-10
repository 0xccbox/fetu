/// Поиск `sing-box.exe` и проверка прав администратора на Windows.
library;

import 'dart:ffi' as ffi;
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../constants/windows_core_constants.dart';

/// Ищет исполняемый файл ядра.
///
/// Порядок: переменная [WindowsCoreConstants.coreOverrideEnv] (разработка),
/// `core/` рядом с `fetu.exe`, затем сам каталог `fetu.exe`.
/// Returns: путь к файлу или `null`, если ядро не найдено.
String? locateWindowsCore({
  String? overridePath,
  String? appDirectory,
  bool Function(String path)? exists,
}) {
  final fileExists = exists ?? (path) => File(path).existsSync();
  final override = overridePath ??
      (kDebugMode
          ? Platform.environment[WindowsCoreConstants.coreOverrideEnv]
          : null);
  if (override != null && override.isNotEmpty && fileExists(override)) {
    return override;
  }
  final base = appDirectory ?? File(Platform.resolvedExecutable).parent.path;
  final sep = base.contains(r'\') ? r'\' : Platform.pathSeparator;
  final candidates = [
    '$base$sep${WindowsCoreConstants.coreSubdirectory}$sep'
        '${WindowsCoreConstants.coreExecutableName}',
    '$base$sep${WindowsCoreConstants.coreExecutableName}',
  ];
  for (final candidate in candidates) {
    if (fileExists(candidate)) return candidate;
  }
  return null;
}

typedef _IsUserAnAdminNative = ffi.Int32 Function();
typedef _IsUserAnAdminDart = int Function();

/// Запущено ли приложение с правами администратора (нужны для Wintun).
bool isWindowsElevated() {
  if (!Platform.isWindows) return false;
  try {
    final lib = ffi.DynamicLibrary.open('shell32.dll');
    final isAdmin =
        lib.lookupFunction<_IsUserAnAdminNative, _IsUserAnAdminDart>(
      'IsUserAnAdmin',
    );
    return isAdmin() != 0;
  } on Object {
    return false;
  }
}
