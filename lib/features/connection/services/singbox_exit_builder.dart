/// Сборка outbound-записей и endpoint-ов для основного и закреплённых выходов.
///
/// Вынесено из `SingBoxConfigGenerator`, чтобы основной генератор не рос выше
/// лимита архитектуры: здесь только «какие соединения открыть в ядре».
library;

import '../../../core/transports/transport_module_runtime.dart';
import '../models/config_generation_exception.dart';
import '../models/pinned_exit.dart';
import '../models/server_node.dart';
import 'singbox_config_generator.dart';
import 'singbox_module_builder.dart';
import 'singbox_wireguard_builder.dart';

/// Строит `outbounds[]` и `endpoints[]` для основного узла, релея и закреплённых.
abstract final class SingBoxExitBuilder {
  /// Проверяет, можно ли построить валидный конфиг для [node] и [relayNode].
  ///
  /// Собирает только исходящие: `ConfigGenerationException` возникает именно
  /// здесь, а DNS и маршруты на ответ не влияют.
  static bool canGenerate(ServerNode node, {ServerNode? relayNode}) {
    try {
      if (node.isModuleTransport) {
        if (relayNode != null) return false;
        SingBoxModuleBuilder.validateNode(node);
        return true;
      }
      if (relayNode != null) {
        if (relayNode.isModuleTransport) {
          SingBoxModuleBuilder.validateNode(relayNode);
        } else {
          SingBoxConfigGenerator.buildProxyOutbounds(relayNode, tag: 'relay');
        }
      }
      final detourTag = relayNode != null ? 'relay' : null;
      if (node.protocol.isEndpoint) {
        SingBoxWireGuardBuilder.buildEndpoint(
          node,
          tag: 'proxy',
          detour: detourTag,
        );
      } else {
        SingBoxConfigGenerator.buildProxyOutbounds(
          node,
          tag: 'proxy',
          detour: detourTag,
        );
      }
      return true;
    } on ConfigGenerationException {
      return false;
    }
  }

  /// Собирает соединения для конфигурации.
  ///
  /// [node] — основной узел (`tag: proxy`), [relayNode] — входной каскад
  /// (`tag: relay`), [pinnedExits] — уже отфильтрованные поддерживаемые выходы.
  static ({
    List<Map<String, dynamic>> outbounds,
    List<Map<String, dynamic>> endpoints,
  }) build({
    required ServerNode node,
    ServerNode? relayNode,
    List<PinnedExit> pinnedExits = const <PinnedExit>[],
    Map<String, TransportModuleEndpoint> moduleEndpoints = const {},
  }) {
    final endpoints = <Map<String, dynamic>>[];
    final outbounds = <Map<String, dynamic>>[];

    if (relayNode != null) {
      outbounds.addAll(
        SingBoxConfigGenerator.buildProxyOutbounds(
          relayNode,
          tag: 'relay',
          moduleEndpoints: moduleEndpoints,
        ),
      );
    }

    final detourTag = relayNode != null ? 'relay' : null;
    _addNode(
      node,
      tag: 'proxy',
      detour: detourTag,
      outbounds: outbounds,
      endpoints: endpoints,
      moduleEndpoints: moduleEndpoints,
    );

    for (final exit in pinnedExits) {
      // Закреплённый выход подключается напрямую к своему узлу: релей
      // основного каскада к нему не относится и может быть несовместим.
      _addNode(
        exit.node,
        tag: exit.tag,
        detour: null,
        outbounds: outbounds,
        endpoints: endpoints,
        moduleEndpoints: moduleEndpoints,
      );
    }
    return (outbounds: outbounds, endpoints: endpoints);
  }

  static void _addNode(
    ServerNode node, {
    required String tag,
    required String? detour,
    required List<Map<String, dynamic>> outbounds,
    required List<Map<String, dynamic>> endpoints,
    required Map<String, TransportModuleEndpoint> moduleEndpoints,
  }) {
    if (node.protocol.isEndpoint) {
      endpoints.add(
        SingBoxWireGuardBuilder.buildEndpoint(
          node,
          tag: tag,
          detour: detour,
        ),
      );
      return;
    }
    outbounds.addAll(
      SingBoxConfigGenerator.buildProxyOutbounds(
        node,
        tag: tag,
        detour: detour,
        moduleEndpoints: moduleEndpoints,
      ),
    );
  }
}
