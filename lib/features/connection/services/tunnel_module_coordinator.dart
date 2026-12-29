/// Связка подключения с внешними модулями OlcRTC/StormDNS.
///
/// Запускает нужный sidecar до генерации конфига `sing-box`, отдаёт его
/// loopback-эндпоинт и DNS-окружение, останавливает неиспользуемые модули
/// после успешного переключения и считает бюджет старта для watchdog.
library;

import '../../../core/transports/stormdns_config.dart';
import '../../../core/transports/transport_descriptor.dart';
import '../../../core/transports/transport_module_controller.dart';
import '../../../core/transports/transport_module_runtime.dart';
import '../../../core/transports/transport_registry.dart';
import '../models/config_generation_exception.dart';
import '../models/server_node.dart';

/// Подготовленные модули для пары выходной узел + каскадный релей.
class TunnelModulePreparation {
  /// Создаёт подготовку.
  const TunnelModulePreparation({
    this.endpoints = const {},
    this.dnsServersByModule = const {},
  });

  /// Эндпоинты запущенных модулей (`moduleId → loopback SOCKS5`).
  final Map<String, TransportModuleEndpoint> endpoints;

  /// DNS-серверы, переданные модулям (для bypass-правил `sing-box`).
  final Map<String, List<String>> dnsServersByModule;

  /// Нет ли среди узлов модульных транспортов.
  bool get isEmpty => endpoints.isEmpty;
}

/// Координирует запуск/остановку внешних модулей для слоя подключения.
class TunnelModuleCoordinator {
  /// Создаёт координатор над контроллером модулей.
  TunnelModuleCoordinator({
    required TransportModuleController controller,
    List<String> defaultDnsServers = const ['1.1.1.1', '8.8.8.8', '9.9.9.9'],
  })  : _controller = controller,
        _defaultDnsServers = List.unmodifiable(defaultDnsServers);

  final TransportModuleController _controller;
  final List<String> _defaultDnsServers;

  /// Базовый контроллер (для подписки на статусы в сервисе).
  TransportModuleController get controller => _controller;

  /// Запускает модули, необходимые для [exitNode] и [relayNode].
  Future<TunnelModulePreparation> preparePair(
    ServerNode? exitNode,
    ServerNode? relayNode,
  ) async {
    if (exitNode != null && exitNode.isModuleTransport && relayNode != null) {
      throw ConfigGenerationException(
        'Module transport cannot be used as cascaded exit',
        protocol: exitNode.protocol,
        failure: ConfigGenerationFailure.unsupportedProtocol,
      );
    }
    final endpoints = <String, TransportModuleEndpoint>{};
    final dnsByModule = <String, List<String>>{};
    for (final node in [exitNode, relayNode]) {
      if (node == null || !node.isModuleTransport) continue;
      final descriptor = node.protocol.transportDescriptor;
      final moduleId = descriptor.moduleId ?? descriptor.id;
      final dns = dnsServersForNode(node);
      try {
        final endpoint = await _controller.ensureStarted(
          descriptor: descriptor,
          config: node.config,
          dnsServers: dns,
        );
        endpoints[moduleId] = endpoint;
        dnsByModule[moduleId] = dns;
      } on TransportModuleException catch (error) {
        throw ConfigGenerationException(
          '${node.protocol.displayName} module failed: ${error.message}',
          protocol: node.protocol,
          failure: ConfigGenerationFailure.other,
        );
      }
    }
    if (endpoints.isEmpty) return const TunnelModulePreparation();
    return TunnelModulePreparation(
      endpoints: Map.unmodifiable(endpoints),
      dnsServersByModule: Map.unmodifiable(dnsByModule),
    );
  }

  /// DNS-серверы, которые получит модуль узла [node].
  List<String> dnsServersForNode(ServerNode node) {
    if (!node.isModuleTransport) return const <String>[];
    final config = node.config;
    if (node.protocol == ProtocolType.stormdns) {
      final raw = config['resolvers'];
      if (raw is List && raw.isNotEmpty) {
        final normalized = StormDnsConfig.normalize(config);
        final list = normalized['resolvers'];
        if (list is List && list.isNotEmpty) {
          return List.unmodifiable(list.map((e) => '$e'));
        }
      }
      return _defaultDnsServers;
    }
    final single = config['dns_server'];
    if (single is String && single.trim().isNotEmpty) {
      return List.unmodifiable([single.trim()]);
    }
    final servers = config['dns_servers'];
    if (servers is List && servers.isNotEmpty) {
      return List.unmodifiable(servers.map((e) => '$e'));
    }
    return _defaultDnsServers;
  }

  /// Максимальный бюджет старта среди модульных узлов (или `null`).
  Duration? maxStartupBudget(Iterable<ServerNode?> nodes) {
    Duration? max;
    for (final node in nodes) {
      if (node == null || !node.isModuleTransport) continue;
      final budget = node.protocol.transportDescriptor.lifecycle.startupBudget;
      if (max == null || budget > max) max = budget;
    }
    return max;
  }

  /// Останавливает все модули, не входящие в [usedNodes].
  Future<void> stopUnused(Iterable<ServerNode?> usedNodes) async {
    final used = <String>{};
    for (final node in usedNodes) {
      if (node == null || !node.isModuleTransport) continue;
      final descriptor = node.protocol.transportDescriptor;
      used.add(descriptor.moduleId ?? descriptor.id);
    }
    for (final descriptor in TransportRegistry.all) {
      if (descriptor.backend != TransportBackend.module) continue;
      final id = descriptor.moduleId ?? descriptor.id;
      if (used.contains(id)) continue;
      try {
        await _controller.stop(id);
      } catch (_) {
        // Модуль уже остановлен или упал — не мешает успешному переключению.
      }
    }
  }

  /// Останавливает все внешние модули.
  Future<void> stopAll() => _controller.stopAll();
}
