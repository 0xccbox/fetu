/// Запуск `sing-box.exe` как дочернего процесса (абстракция для тестов).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../diagnostics/core_event_log.dart';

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

/// Опциональный источник обезличенных кодов предупреждений ядра (без адресов/PII).
abstract interface class CoreProcessLogSource {
  /// Поток классифицированных ошибок ядра (`core_warn:...`).
  Stream<String> get sanitizedErrors;
}

/// Опциональный источник санитизированных warn/error строк ядра для диагностики.
abstract interface class CoreProcessLogLines {
  /// Поток обезличенных строк предупреждений и ошибок ядра.
  Stream<String> get sanitizedLogLines;
}

/// Запускает процесс ядра: [executable] с аргументами [arguments].
typedef CoreProcessStarter = Future<CoreProcess> Function(
  String executable,
  List<String> arguments,
);

/// Проверяет валидность [config] через `sing-box check -c stdin` без запуска TUN.
typedef CoreConfigChecker = Future<bool> Function(
  String executable,
  String config,
);

/// Обёртка над [Process] с классификацией критических сбоев без утечки данных.
///
/// Вывод ядра не сохраняется и не логируется: он может содержать
/// адреса назначения (AGENTS.md, правило 16).
class SystemCoreProcess
    implements CoreProcess, CoreProcessLogSource, CoreProcessLogLines {
  final Process _process;
  final StreamController<String> _errors = StreamController<String>.broadcast();
  final StreamController<String> _logLines =
      StreamController<String>.broadcast();

  SystemCoreProcess._(this._process);

  /// Проверяет конфигурацию на совместимость с ядром через stdin (правило 33).
  static Future<bool> checkConfig(String executable, String config) async {
    try {
      final process = await Process.start(executable, const [
        'check',
        '-c',
        'stdin',
      ]);
      unawaited(process.stdout.drain<void>().catchError((Object _) {}));
      unawaited(process.stderr.drain<void>().catchError((Object _) {}));
      process.stdin.add(utf8.encode(config));
      await process.stdin.flush();
      await process.stdin.close();
      return await process.exitCode == 0;
    } on Object {
      return false;
    }
  }

  /// Стартует процесс без окна консоли.
  static Future<CoreProcess> start(
    String executable,
    List<String> arguments,
  ) async {
    final process = await Process.start(executable, arguments);
    final wrapper = SystemCoreProcess._(process);
    wrapper._drainAndClassify(process.stdout);
    wrapper._drainAndClassify(process.stderr);
    unawaited(
      process.exitCode.whenComplete(() {
        if (!wrapper._errors.isClosed) wrapper._errors.close();
        if (!wrapper._logLines.isClosed) wrapper._logLines.close();
      }),
    );
    return wrapper;
  }

  /// Классифицирует строку лога в обезличенный код (без сохранения самого текста).
  static String? classifyLogLine(String line) {
    final lower = line.toLowerCase();
    final isWarnOrError = lower.contains('error') ||
        lower.contains('fatal') ||
        lower.contains('warn');
    if (!isWarnOrError) return null;
    if (lower.contains('i/o timeout') ||
        lower.contains('handshake timeout') ||
        lower.contains('context deadline exceeded') ||
        lower.contains('timeout')) {
      return 'core_warn:handshake_timeout';
    }
    if (lower.contains('tls') ||
        lower.contains('certificate') ||
        lower.contains('x509') ||
        lower.contains('reality')) {
      return 'core_warn:tls_error';
    }
    if (lower.contains('authentication') ||
        lower.contains('unauthorized') ||
        lower.contains('bad password') ||
        lower.contains('invalid uuid')) {
      return 'core_warn:auth_failed';
    }
    if (lower.contains('connection reset') ||
        lower.contains('broken pipe') ||
        lower.contains('eof') ||
        lower.contains('connection refused')) {
      return 'core_warn:connection_reset';
    }
    if (lower.contains('network is unreachable') ||
        lower.contains('no route to host') ||
        lower.contains('unreachable')) {
      return 'core_warn:network_unreachable';
    }
    if (lower.contains('route') ||
        lower.contains('tun') ||
        lower.contains('wintun')) {
      return 'core_warn:route_failed';
    }
    return null;
  }

  void _drainAndClassify(Stream<List<int>> stream) {
    unawaited(
      stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            (line) {
              final code = classifyLogLine(line);
              if (code != null && !_errors.isClosed) {
                _errors.add(code);
              }
              final level = CoreLogSanitizer.detectLevel(line);
              if (level != CoreLogLevel.info && !_logLines.isClosed) {
                final clean = CoreLogSanitizer.sanitize(line);
                if (clean.isNotEmpty) _logLines.add(clean);
              }
            },
            onError: (Object _) {},
            cancelOnError: false,
          )
          .asFuture<void>()
          .catchError((Object _) {}),
    );
  }

  @override
  Stream<String> get sanitizedErrors => _errors.stream;

  @override
  Stream<String> get sanitizedLogLines => _logLines.stream;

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
