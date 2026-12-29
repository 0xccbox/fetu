/// Абстракция процесса внешнего модуля и запуск процесса ОС.
library;

import 'dart:async';
import 'dart:io';

import '../../../core/transports/transport_module_runtime.dart';

/// Процесс модуля, используемый супервизором.
abstract interface class ModuleProcess {
  /// PID процесса.
  int get pid;

  /// Поток stdout.
  Stream<List<int>> get stdout;

  /// Поток stderr.
  Stream<List<int>> get stderr;

  /// Код завершения процесса.
  Future<int> get exitCode;

  /// Завершает процесс (SIGTERM с последующим SIGKILL на POSIX).
  Future<void> kill();
}

/// Запускает процесс по подготовленной команде.
typedef ModuleProcessStarter = Future<ModuleProcess> Function(
  TransportModuleLaunchSpec spec,
  String workDir,
);

/// Процесс ОС, обёрнутый в [ModuleProcess].
class OsModuleProcess implements ModuleProcess {
  OsModuleProcess(this._process);

  final Process _process;

  @override
  int get pid => _process.pid;

  @override
  Stream<List<int>> get stdout => _process.stdout;

  @override
  Stream<List<int>> get stderr => _process.stderr;

  @override
  Future<int> get exitCode => _process.exitCode;

  @override
  Future<void> kill() async {
    _process.kill(ProcessSignal.sigterm);
    try {
      await _process.exitCode.timeout(const Duration(seconds: 2));
    } on TimeoutException {
      _process.kill(ProcessSignal.sigkill);
    }
  }
}

/// Запускает процесс ОС из [spec] в рабочей директории [workDir].
Future<ModuleProcess> startOsModuleProcess(
  TransportModuleLaunchSpec spec,
  String workDir,
) async {
  final process = await Process.start(
    spec.executable,
    spec.arguments,
    workingDirectory: workDir,
    environment: spec.environment.isEmpty ? null : spec.environment,
  );
  try {
    await process.stdin.close();
  } catch (_) {
    // Модули не читают stdin; закрытие нужно, чтобы ошибка старта не ждала ввода.
  }
  return OsModuleProcess(process);
}
