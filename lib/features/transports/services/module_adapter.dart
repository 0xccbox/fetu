/// Адаптер конкретного внешнего модуля: нормализация, проверка и запуск.
library;

import '../../../core/transports/transport_module_runtime.dart';

/// Описание модуля для [ModuleTransportController].
abstract interface class ModuleAdapter {
  /// Стабильный идентификатор модуля (`olcrtc`, `stormdns`).
  String get moduleId;

  /// Разрешено ли сырое поле конфига (каноническое имя или алиас).
  bool isAllowedField(String key);

  /// Приводит параметры узла к каноническим полям allowlist.
  Map<String, dynamic> normalize(Map<String, dynamic> config);

  /// Проверяет параметры; бросает `invalidConfig`.
  void validate(Map<String, dynamic> config);

  /// Собирает команду запуска и приватные файлы конфигурации.
  TransportModuleLaunchSpec buildLaunch(
    TransportModuleContext context,
    String executable,
  );
}
