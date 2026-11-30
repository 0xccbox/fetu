/// Запуск `sing-box.exe` как дочернего процесса (абстракция для тестов).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Запущенный процесс ядра.
abstract interface class CoreProcess {
  /// Идентификатор процесса ОС.
  int get pid;

  /// Завершается кодом выхода, когда процесс остановлен.
  Future<int> get exitCode;

  /// Передаёт конфигурацию в stdin и закрывает его (EOF).
  ///
  /// Конфиг не попадает на диск (AGENTS.md, правило 33).
  Future<void> writeConfig(String config);

  /// Принудительно завершает процесс.
  void kill();
}

/// Запускает процесс ядра: [executable] с аргументами [arguments].
typedef CoreProcessStarter = Future<CoreProcess> Function(
  String executable,
  List<String> arguments,
);

/// Обёртка над [Process] с обязательным сливом stdout/stderr.
///
/// Вывод ядра не сохраняется и не логируется: он может содержать
/// адреса назначения (AGENTS.md, правило 16). Слив нужен, чтобы заполнение
/// канала не заблокировало ядро.
class SystemCoreProcess implements CoreProcess {
  final Process _process;

  SystemCoreProcess._(this._process);

  /// Стартует процесс без окна консоли.
  static Future<CoreProcess> start(
    String executable,
    List<String> arguments,
  ) async {
    final process = await Process.start(executable, arguments);
    unawaited(process.stdout.drain<void>().catchError((Object _) {}));
    unawaited(process.stderr.drain<void>().catchError((Object _) {}));
    return SystemCoreProcess._(process);
  }

  @override
  int get pid => _process.pid;

  @override
  Future<int> get exitCode => _process.exitCode;

  @override
  Future<void> writeConfig(String config) async {
    _process.stdin.add(utf8.encode(config));
    await _process.stdin.flush();
    await _process.stdin.close();
  }

  @override
  void kill() {
    _process.kill();
  }
}
