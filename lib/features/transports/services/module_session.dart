/// Состояние одной сессии внешнего модуля в супервизоре.
library;

import 'dart:async';
import 'dart:io';

import '../../../core/transports/transport_descriptor.dart';
import '../../../core/transports/transport_module_runtime.dart';
import 'module_process.dart';

/// Внутренняя сессия запущенного/запускаемого модуля.
class ModuleSession {
  ModuleSession({
    required this.moduleId,
    required this.descriptor,
    required this.config,
    required this.endpoint,
    required this.process,
    required this.workDir,
  });

  final String moduleId;
  final TransportDescriptor descriptor;
  final Map<String, dynamic> config;
  final TransportModuleEndpoint endpoint;
  final ModuleProcess process;
  final Directory workDir;
  final List<StreamSubscription<List<int>>> subscriptions =
      <StreamSubscription<List<int>>>[];
  final StringBuffer _log = StringBuffer();

  TransportModuleState state = TransportModuleState.starting;
  bool ready = false;
  bool stopping = false;
  int? exitCode;
  TransportModuleException? startError;
  String logTail = '';

  /// Добавляет фрагмент лога, оставляя ограниченный хвост.
  void appendLog(String text, int maxBytes) {
    _log.write(text);
    var combined = _log.toString();
    if (combined.length > maxBytes) {
      combined = combined.substring(combined.length - maxBytes);
      _log
        ..clear()
        ..write(combined);
    }
    logTail = combined;
  }
}
