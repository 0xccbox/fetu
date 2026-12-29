/// Постоянная метка «полный сброс приложения ещё не завершён» (аудит A68).
///
/// Хранится отдельным файлом в каталоге поддержки, а не в Hive или защищённом
/// хранилище: эти хранилища стираются во время сброса, и метка исчезла бы
/// вместе с ними. Если процесс прервался между шагами, следующий запуск
/// увидит метку и дозавершит сброс до чтения пользовательских данных.
library;

import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Файловая метка незавершённого полного сброса.
class PendingResetMarker {
  /// Создаёт метку; [directoryProvider] подменяется в тестах.
  PendingResetMarker({
    Future<Directory?> Function()? directoryProvider,
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  final Future<Directory?> Function() _directoryProvider;

  static const String _fileName = 'fetu_reset_pending';

  Future<File?> _file() async {
    try {
      final directory = await _directoryProvider();
      if (directory == null) return null;
      return File('${directory.path}${Platform.pathSeparator}$_fileName');
    } on Object {
      return null;
    }
  }

  /// Осталась ли метка от прерванного сброса.
  Future<bool> isPending() async {
    final file = await _file();
    return file != null && await file.exists();
  }

  /// Ставит метку «сброс в процессе» до удаления данных.
  Future<void> markPending() async {
    final file = await _file();
    if (file == null) {
      throw const FileSystemException('Reset marker directory unavailable');
    }
    await file.parent.create(recursive: true);
    await file.writeAsString('reset', flush: true);
  }

  /// Убирает метку только после успешного завершения всех шагов сброса.
  Future<void> clear() async {
    final file = await _file();
    if (file != null && await file.exists()) {
      await file.delete();
    }
  }
}
