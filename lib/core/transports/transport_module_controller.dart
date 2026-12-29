/// Контракт менеджера внешних модулей-транспортов для слоя подключения.
///
/// Реализация живёт в `features/transports/services/` и знает адаптеры
/// конкретных модулей (OlcRTC, StormDNS), расположение исполняемых файлов и
/// DNS-окружение. Слой подключения работает только с этим контрактом.
library;

import 'transport_descriptor.dart';
import 'transport_module_runtime.dart';

/// Запускает/останавливает внешние модули и отдаёт их loopback-эндпоинты.
abstract interface class TransportModuleController {
  /// Готовый loopback-эндпоинт модуля [moduleId], если он запущен.
  TransportModuleEndpoint? endpointFor(String moduleId);

  /// Текущий статус модуля [moduleId].
  TransportModuleStatus statusOf(String moduleId);

  /// Поток статусов всех модулей (для контроля падений и прогрева).
  Stream<TransportModuleStatus> get statuses;

  /// Запускает модуль [descriptor] с разрешённым [config].
  ///
  /// Повторный вызов с тем же конфигом и DNS-окружением переиспользует
  /// работающий процесс; при изменении параметров модуль перезапускается.
  Future<TransportModuleEndpoint> ensureStarted({
    required TransportDescriptor descriptor,
    required Map<String, dynamic> config,
    required List<String> dnsServers,
  });

  /// Останавливает модуль [moduleId] (идемпотентно).
  Future<void> stop(String moduleId);

  /// Останавливает все модули.
  Future<void> stopAll();

  /// Освобождает ресурсы контроллера и рантайма.
  Future<void> dispose();
}
