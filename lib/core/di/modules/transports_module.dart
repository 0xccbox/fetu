import 'dart:async';

import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/transports/transport_module_controller.dart';
import 'package:fetu/features/transports/services/local_process_module_runtime.dart';
import 'package:fetu/features/transports/services/module_transport_controller.dart';

/// Регистрирует менеджер внешних модулей OlcRTC/StormDNS.
void registerTransportModules() {
  sl.registerLazySingleton<TransportModuleController>(
    () => ModuleTransportController(runtime: LocalProcessModuleRuntime()),
    dispose: (controller) => unawaited(controller.dispose()),
  );
}
