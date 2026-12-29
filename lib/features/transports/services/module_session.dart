/// Состояние одной сессии внешнего модуля в супервизоре.
library;

import 'dart:async';
import 'dart:io';

import '../../../core/transports/transport_descriptor.dart';
import '../../../core/transports/transport_module_runtime.dart';
import 'module_log_redactor.dart';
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
    required this.logRedactor,
    required this.launchSequence,
  });

  final String moduleId;
  final TransportDescriptor descriptor;
  final Map<String, dynamic> config;
  final TransportModuleEndpoint endpoint;
  final ModuleProcess process;
  final Directory workDir;
  final ModuleLogRedactor logRedactor;
  final int launchSequence;
  final List<StreamSubscription<List<int>>> subscriptions =
      <StreamSubscription<List<int>>>[];

  TransportModuleState state = TransportModuleState.starting;
  bool ready = false;
  bool stopping = false;
  int? exitCode;
  TransportModuleException? startError;

  /// Безопасный (отредактированный) хвост лога.
  String get logTail => logRedactor.tail;

  /// Добавляет фрагмент лога в потоковый редактор секретов.
  void appendLog(String text) => logRedactor.append(text);
}
