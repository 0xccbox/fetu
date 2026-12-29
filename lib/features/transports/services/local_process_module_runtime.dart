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
import 'module_log_redactor.dart';
import 'module_process.dart';
import 'module_session.dart';
import 'module_socks_probe.dart';

export 'module_process.dart' show ModuleProcess, ModuleProcessStarter;
export 'module_socks_probe.dart' show ModulePortAllocator, ModuleSocksProbe;

part 'local_process_module_runtime_launch.dart';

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
  final Map<String, _PendingLaunch> _pendingLaunches =
      <String, _PendingLaunch>{};
  int _launchSequence = 0;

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
  }) {
    return _startModule(
      descriptor: descriptor,
      config: config,
      dnsServers: dnsServers,
      buildLaunch: buildLaunch,
    );
  }

  @override
  Future<void> stop(String moduleId) async {
    final pending = _pendingLaunches[moduleId];
    if (pending != null) {
      pending.cancelled = true;
      await pending.done.future;
    }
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
    final pendingIds = _pendingLaunches.keys.toList();
    final pending = _pendingLaunches.values.toList();
    for (final launch in pending) {
      launch.cancelled = true;
    }
    for (final launch in pending) {
      await launch.done.future;
    }
    final moduleIds = <String>{...pendingIds, ..._sessions.keys};
    for (final moduleId in moduleIds) {
      await stop(moduleId);
    }
    await _statusController.close();
  }

  void _attachLogs(ModuleSession session) {
    void onChunk(List<int> chunk) {
      session.appendLog(utf8.decode(chunk, allowMalformed: true));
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
