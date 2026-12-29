part of 'local_process_module_runtime.dart';

class _PendingLaunch {
  _PendingLaunch(this.sequence);

  final int sequence;
  bool cancelled = false;
  final Completer<void> done = Completer<void>();
}

extension _LocalProcessModuleRuntimeLaunch on LocalProcessModuleRuntime {
  Future<TransportModuleEndpoint> _startModule({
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
    final moduleId = descriptor.id;
    final sequence = ++_launchSequence;
    while (true) {
      if (_disposed) {
        throw const TransportModuleException(
          TransportModuleErrorCode.stopped,
          'Module runtime is disposed',
        );
      }
      final pending = _pendingLaunches[moduleId];
      if (pending != null) {
        if (pending.sequence > sequence) {
          throw TransportModuleException(
            TransportModuleErrorCode.stopped,
            'Module $moduleId launch superseded',
          );
        }
        pending.cancelled = true;
        await pending.done.future;
        continue;
      }
      final existing = _sessions[moduleId];
      if (existing != null) {
        if (existing.launchSequence > sequence) {
          throw TransportModuleException(
            TransportModuleErrorCode.stopped,
            'Module $moduleId launch superseded',
          );
        }
        await stop(moduleId);
        continue;
      }
      final launch = _PendingLaunch(sequence);
      _pendingLaunches[moduleId] = launch;
      return _runLaunch(
        launch: launch,
        moduleId: moduleId,
        descriptor: descriptor,
        config: config,
        sanitized: sanitized,
        dnsServers: dnsServers,
        buildLaunch: buildLaunch,
      );
    }
  }

  Future<TransportModuleEndpoint> _runLaunch({
    required _PendingLaunch launch,
    required String moduleId,
    required TransportDescriptor descriptor,
    required Map<String, dynamic> config,
    required Map<String, dynamic> sanitized,
    required List<String> dnsServers,
    required TransportModuleLaunchBuilder buildLaunch,
  }) async {
    Directory? workDir;
    ModuleSession? session;
    try {
      _emit(
        TransportModuleStatus(
          moduleId: moduleId,
          state: TransportModuleState.starting,
        ),
      );
      _ensureLaunchActive(launch, moduleId);
      final int port;
      try {
        port = await _portAllocator();
      } catch (error) {
        _ensureLaunchActive(launch, moduleId);
        throw TransportModuleException(
          TransportModuleErrorCode.portUnavailable,
          'Could not allocate loopback port for $moduleId',
          cause: error,
        );
      }
      _ensureLaunchActive(launch, moduleId);
      final endpoint = TransportModuleEndpoint(host: '127.0.0.1', port: port);
      if (!endpoint.isValid) {
        throw TransportModuleException(
          TransportModuleErrorCode.portUnavailable,
          'Invalid loopback endpoint $endpoint',
        );
      }

      workDir = await _createWorkDir(moduleId);
      _ensureLaunchActive(launch, moduleId);
      final context = TransportModuleContext(
        moduleId: moduleId,
        endpoint: endpoint,
        workDir: workDir.path,
        dnsServers: List.unmodifiable(dnsServers),
        config: sanitized,
      );
      final spec = buildLaunch(context);
      await _writeConfigFiles(workDir, spec.files);
      _ensureLaunchActive(launch, moduleId);
      final process = await _processStarter(spec, workDir.path);
      final created = ModuleSession(
        moduleId: moduleId,
        descriptor: descriptor,
        config: Map<String, dynamic>.unmodifiable(config),
        endpoint: endpoint,
        process: process,
        workDir: workDir,
        logRedactor: ModuleLogRedactor(
          secrets: ModuleConfigGuard.secretValues(descriptor, config),
          maxChars: maxLogBytes,
        ),
        launchSequence: launch.sequence,
      );
      session = created;
      _ensureLaunchActive(launch, moduleId);
      _sessions[moduleId] = created;
      _pendingLaunches.remove(moduleId);
      _attachLogs(created);
      _emit(
        TransportModuleStatus(
          moduleId: moduleId,
          state: TransportModuleState.warming,
          endpoint: endpoint,
          pid: process.pid,
        ),
      );

      unawaited(_monitorExit(created));
      await _waitUntilReady(created);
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
      if (launch.cancelled || _disposed) {
        throw TransportModuleException(
          TransportModuleErrorCode.stopped,
          'Module $moduleId launch cancelled',
        );
      }
      final isMissing = error is ProcessException;
      final code = isMissing
          ? TransportModuleErrorCode.executableMissing
          : TransportModuleErrorCode.processExited;
      final message = isMissing
          ? 'Executable for $moduleId not found'
          : 'Failed to start module $moduleId';
      _fail(moduleId, code, message, session: failedSession, cause: error);
      throw TransportModuleException(code, message, cause: error);
    } finally {
      if (identical(_pendingLaunches[moduleId], launch)) {
        _pendingLaunches.remove(moduleId);
      }
      if (!launch.done.isCompleted) launch.done.complete();
    }
  }

  void _ensureLaunchActive(_PendingLaunch launch, String moduleId) {
    if (_disposed || launch.cancelled) {
      throw TransportModuleException(
        TransportModuleErrorCode.stopped,
        'Module $moduleId launch cancelled',
      );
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
}
