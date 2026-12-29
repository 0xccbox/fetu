/// Локальный супервизор внешних модулей-транспортов (desktop sidecar).
///
/// Запускает процесс модуля на loopback-порту, пишет приватные файлы
/// конфигурации, ждёт SOCKS5-готовности в пределах `startupBudget` и отдаёт
/// редактированный хвост логов. Платформенная интеграция Android/Go-службы
/// использует тот же контракт [TransportModuleRuntime].
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../../core/platform/platform_capabilities.dart';
import '../../../core/transports/transport_descriptor.dart';
import '../../../core/transports/transport_module_runtime.dart';
import 'module_config_guard.dart';
import 'module_process.dart';
import 'module_session.dart';
import 'module_socks_probe.dart';

export 'module_process.dart' show ModuleProcess, ModuleProcessStarter;
export 'module_socks_probe.dart' show ModulePortAllocator, ModuleSocksProbe;

/// Desktop-реализация [TransportModuleRuntime] через дочерние процессы.
class LocalProcessModuleRuntime implements TransportModuleRuntime {
  LocalProcessModuleRuntime({
    Directory? workRoot,
    ModuleProcessStarter? processStarter,
    ModulePortAllocator? portAllocator,
    ModuleSocksProbe? socksProbe,
    this.pollInterval = const Duration(milliseconds: 250),
    this.maxLogBytes = 16384,
  })  : _workRoot = workRoot,
        _processStarter = processStarter ?? startOsModuleProcess,
        _portAllocator = portAllocator ?? allocateLoopbackPort,
        _socksProbe = socksProbe ?? probeSocks5;

  final Directory? _workRoot;
  final ModuleProcessStarter _processStarter;
  final ModulePortAllocator _portAllocator;
  final ModuleSocksProbe _socksProbe;

  /// Интервал между попытками готовности.
  final Duration pollInterval;

  /// Максимальный размер хвоста логов в символах.
  final int maxLogBytes;

  final Map<String, ModuleSession> _sessions = <String, ModuleSession>{};
  final Map<String, TransportModuleStatus> _statuses =
      <String, TransportModuleStatus>{};
  final StreamController<TransportModuleStatus> _statusController =
      StreamController<TransportModuleStatus>.broadcast();
  bool _disposed = false;

  @override
  TransportModuleStatus statusOf(String moduleId) =>
      _statuses[moduleId] ??
      TransportModuleStatus(
        moduleId: moduleId,
        state: TransportModuleState.stopped,
      );

  @override
  Stream<TransportModuleStatus> watch(String moduleId) {
    late StreamController<TransportModuleStatus> controller;
    StreamSubscription<TransportModuleStatus>? updates;
    controller = StreamController<TransportModuleStatus>(
      onListen: () {
        controller.add(statusOf(moduleId));
        updates = _statusController.stream
            .where((status) => status.moduleId == moduleId)
            .listen(
              controller.add,
              onError: controller.addError,
              onDone: controller.close,
            );
      },
      onCancel: () async {
        await updates?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<TransportModuleEndpoint> start({
    required TransportDescriptor descriptor,
    required Map<String, dynamic> config,
    required List<String> dnsServers,
    required TransportModuleLaunchBuilder buildLaunch,
  }) async {
    if (_disposed) {
      throw const TransportModuleException(
        TransportModuleErrorCode.stopped,
        'Module runtime is disposed',
      );
    }
    if (descriptor.backend != TransportBackend.module ||
        !descriptor.supported ||
        !descriptor.isAvailableOn(PlatformCapabilities.current().kind)) {
      throw TransportModuleException(
        TransportModuleErrorCode.unsupported,
        'Module ${descriptor.id} is not supported on this platform/build',
      );
    }
    final sanitized = ModuleConfigGuard.sanitize(descriptor, config);
    await stop(descriptor.id);

    final moduleId = descriptor.id;
    _emit(
      TransportModuleStatus(
        moduleId: moduleId,
        state: TransportModuleState.starting,
      ),
    );

    final int port;
    try {
      port = await _portAllocator();
    } catch (error) {
      _fail(
        moduleId,
        TransportModuleErrorCode.portUnavailable,
        'Could not allocate loopback port',
        cause: error,
      );
      throw TransportModuleException(
        TransportModuleErrorCode.portUnavailable,
        'Could not allocate loopback port for $moduleId',
        cause: error,
      );
    }
    final endpoint = TransportModuleEndpoint(host: '127.0.0.1', port: port);
    if (!endpoint.isValid) {
      _fail(
        moduleId,
        TransportModuleErrorCode.portUnavailable,
        'Invalid loopback endpoint $endpoint',
      );
      throw TransportModuleException(
        TransportModuleErrorCode.portUnavailable,
        'Invalid loopback endpoint $endpoint',
      );
    }

    Directory? workDir;
    ModuleSession? session;
    try {
      workDir = await _createWorkDir(moduleId);
      final context = TransportModuleContext(
        moduleId: moduleId,
        endpoint: endpoint,
        workDir: workDir.path,
        dnsServers: List.unmodifiable(dnsServers),
        config: sanitized,
      );
      final spec = buildLaunch(context);
      await _writeConfigFiles(workDir, spec.files);
      final process = await _processStarter(spec, workDir.path);

      session = ModuleSession(
        moduleId: moduleId,
        descriptor: descriptor,
        config: Map<String, dynamic>.unmodifiable(config),
        endpoint: endpoint,
        process: process,
        workDir: workDir,
      );
      _sessions[moduleId] = session;
      _attachLogs(session);
      _emit(
        TransportModuleStatus(
          moduleId: moduleId,
          state: TransportModuleState.warming,
          endpoint: endpoint,
          pid: process.pid,
        ),
      );

      unawaited(_monitorExit(session));
      await _waitUntilReady(session);
      return endpoint;
    } on TransportModuleException catch (error) {
      final failedSession = session;
      await _cleanupFailed(failedSession, workDir, moduleId);
      if (error.code != TransportModuleErrorCode.stopped) {
        _fail(
          moduleId,
          error.code,
          error.message,
          session: failedSession,
          cause: error.cause,
        );
      }
      rethrow;
    } catch (error) {
      final failedSession = session;
      await _cleanupFailed(failedSession, workDir, moduleId);
      final isMissing = error is ProcessException;
      final code = isMissing
          ? TransportModuleErrorCode.executableMissing
          : TransportModuleErrorCode.processExited;
      final message = isMissing
          ? 'Executable for $moduleId not found'
          : 'Failed to start module $moduleId';
      _fail(moduleId, code, message, session: failedSession, cause: error);
      throw TransportModuleException(code, message, cause: error);
    }
  }

  Future<void> _monitorExit(ModuleSession session) async {
    final code = await session.process.exitCode;
    session.exitCode = code;
    if (session.stopping) return;
    if (!session.ready) {
      session.startError = TransportModuleException(
        TransportModuleErrorCode.processExited,
        _withLogTail(
          session,
          'Module ${session.moduleId} exited before ready (code $code)',
        ),
      );
      return;
    }
    if (session.state != TransportModuleState.failed) {
      _fail(
        session.moduleId,
        TransportModuleErrorCode.processExited,
        'Module ${session.moduleId} exited (code $code)',
        session: session,
      );
    }
  }

  Future<void> _waitUntilReady(ModuleSession session) async {
    final deadline = DateTime.now().add(
      session.descriptor.lifecycle.startupBudget,
    );
    final probeTimeout = session.descriptor.lifecycle.readyProbeTimeout;
    while (true) {
      if (session.stopping) {
        throw TransportModuleException(
          TransportModuleErrorCode.stopped,
          'Module ${session.moduleId} stopped during startup',
        );
      }
      final startError = session.startError;
      if (startError != null) throw startError;

      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) {
        throw TransportModuleException(
          TransportModuleErrorCode.startupTimeout,
          _withLogTail(
            session,
            'Module ${session.moduleId} did not become ready within '
            '${session.descriptor.lifecycle.startupBudget.inSeconds}s',
          ),
        );
      }

      final attemptTimeout =
          remaining < probeTimeout ? remaining : probeTimeout;
      try {
        await _socksProbe(session.endpoint, attemptTimeout);
      } catch (_) {
        final startErrorAfterProbe = session.startError;
        if (startErrorAfterProbe != null) throw startErrorAfterProbe;
        final wait = deadline.difference(DateTime.now());
        if (wait <= Duration.zero) continue;
        final delay = wait < pollInterval ? wait : pollInterval;
        await Future<void>.delayed(delay);
        continue;
      }
      if (session.stopping) {
        throw TransportModuleException(
          TransportModuleErrorCode.stopped,
          'Module ${session.moduleId} stopped during startup',
        );
      }
      final startErrorAfterProbe = session.startError;
      if (startErrorAfterProbe != null) throw startErrorAfterProbe;
      if (session.exitCode != null) {
        throw TransportModuleException(
          TransportModuleErrorCode.processExited,
          _withLogTail(
            session,
            'Module ${session.moduleId} exited during startup '
            '(code ${session.exitCode})',
          ),
        );
      }
      session.ready = true;
      session.state = TransportModuleState.ready;
      _emit(
        TransportModuleStatus(
          moduleId: session.moduleId,
          state: TransportModuleState.ready,
          endpoint: session.endpoint,
          pid: session.process.pid,
          logTail: session.logTail,
        ),
      );
      return;
    }
  }

  Future<void> _cleanupFailed(
    ModuleSession? session,
    Directory? workDir,
    String moduleId,
  ) async {
    if (session != null) {
      session.stopping = true;
      await _terminate(session);
      if (identical(_sessions[moduleId], session)) {
        _sessions.remove(moduleId);
      }
    }
    if (workDir != null) await _deleteDirectory(workDir);
  }

  @override
  Future<void> stop(String moduleId) async {
    final session = _sessions.remove(moduleId);
    if (session == null) {
      if (statusOf(moduleId).state != TransportModuleState.stopped) {
        _emit(
          TransportModuleStatus(
            moduleId: moduleId,
            state: TransportModuleState.stopped,
          ),
        );
      }
      return;
    }
    session.stopping = true;
    _emit(
      TransportModuleStatus(
        moduleId: moduleId,
        state: TransportModuleState.stopping,
        endpoint: session.endpoint,
        pid: session.process.pid,
        logTail: session.logTail,
      ),
    );
    await _terminate(session);
    await _deleteDirectory(session.workDir);
    _emit(
      TransportModuleStatus(
        moduleId: moduleId,
        state: TransportModuleState.stopped,
        logTail: session.logTail,
      ),
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final moduleId in _sessions.keys.toList()) {
      await stop(moduleId);
    }
    await _statusController.close();
  }

  void _attachLogs(ModuleSession session) {
    void onChunk(List<int> chunk) {
      final text = utf8.decode(chunk, allowMalformed: true);
      session.appendLog(
        ModuleConfigGuard.redact(
          session.descriptor,
          session.config,
          text,
        ),
        maxLogBytes,
      );
    }

    session.subscriptions.add(session.process.stdout.listen(onChunk));
    session.subscriptions.add(session.process.stderr.listen(onChunk));
  }

  Future<void> _terminate(ModuleSession session) async {
    for (final subscription in session.subscriptions) {
      await subscription.cancel();
    }
    session.subscriptions.clear();
    try {
      await session.process.kill().timeout(const Duration(seconds: 4));
    } catch (_) {
      // Процесс уже завершился или не отвечает — сессия всё равно закрывается.
    }
  }

  void _fail(
    String moduleId,
    TransportModuleErrorCode code,
    String message, {
    ModuleSession? session,
    Object? cause,
  }) {
    final target = session ?? _sessions[moduleId];
    final redacted = target == null
        ? message
        : ModuleConfigGuard.redact(
            target.descriptor,
            target.config,
            message,
          );
    target?.state = TransportModuleState.failed;
    _emit(
      TransportModuleStatus(
        moduleId: moduleId,
        state: TransportModuleState.failed,
        errorCode: code,
        errorMessage: redacted,
        pid: target?.process.pid,
        logTail: target?.logTail,
      ),
    );
  }

  String _withLogTail(ModuleSession session, String message) {
    final tail = session.logTail.trim();
    if (tail.isEmpty) return message;
    final lastLine = tail.split('\n').last.trim();
    if (lastLine.isEmpty) return message;
    final clipped =
        lastLine.length > 200 ? '${lastLine.substring(0, 200)}…' : lastLine;
    return '$message: $clipped';
  }

  void _emit(TransportModuleStatus status) {
    _statuses[status.moduleId] = status;
    if (!_statusController.isClosed) _statusController.add(status);
  }

  Future<Directory> _createWorkDir(String moduleId) async {
    final root = _workRoot ?? Directory.systemTemp;
    final dir = await Directory(
      '${root.path}/fetu-module-$moduleId-'
      '${DateTime.now().microsecondsSinceEpoch}',
    ).create(recursive: true);
    await _restrictPermissions(dir.path, '700');
    return dir;
  }

  Future<void> _writeConfigFiles(
    Directory workDir,
    Map<String, String> files,
  ) async {
    final rootPath = workDir.absolute.path;
    for (final entry in files.entries) {
      final name = entry.key.trim();
      if (name.isEmpty ||
          name.startsWith('/') ||
          name.startsWith('\\') ||
          name.contains('..') ||
          name.contains(':')) {
        throw TransportModuleException(
          TransportModuleErrorCode.invalidConfig,
          'Module config file name is invalid: "$name"',
        );
      }
      final file = File('$rootPath${Platform.pathSeparator}$name');
      await file.parent.create(recursive: true);
      await file.writeAsString(entry.value, flush: true);
      await _restrictPermissions(file.path, '600');
    }
  }

  Future<void> _restrictPermissions(String path, String mode) async {
    if (Platform.isWindows) return;
    try {
      await Process.run('chmod', [mode, path]);
    } catch (_) {
      // На системах без chmod полагаемся на права родительской директории.
    }
  }

  Future<void> _deleteDirectory(Directory dir) async {
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {
      // Не критично: приложение повторит очистку при следующем запуске.
    }
  }
}
