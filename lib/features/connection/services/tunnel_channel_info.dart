/// Возможности набора каналов узла: поддерживаемые протоколы и TCP-порт.
library;

import '../models/server_node.dart';
import 'tunnel_config_composer.dart';

/// Читает из набора кандидатов то, что умеет собрать генератор единого ядра.
///
/// Чистый слой без состояния: используется сервисом подключения и failover
/// для выбора протокола и canary-проверки живого TCP-канала.
abstract final class TunnelChannelInfo {
  /// Протоколы кандидатов, которые поддерживаются генератором конфигурации.
  static List<ProtocolType> available(List<ServerNode> candidates) {
    final seen = <ProtocolType>{};
    return [
      for (final node in candidates)
        if (TunnelConfigComposer.canGenerate(node) && seen.add(node.protocol))
          node.protocol,
    ];
  }

  /// Кандидаты каналов без повторов (протокол + транспорт + дверь).
  static List<ServerNode> availableCandidates(List<ServerNode> candidates) {
    final seen = <String>{};
    return [
      for (final node in candidates)
        if (TunnelConfigComposer.canGenerate(node) &&
            seen.add(node.candidateKey))
          node,
    ];
  }

  /// Порт первого доступного TCP-канала (для canary-проверки) или `null`.
  static int? canaryTcpPort(List<ServerNode> candidates) {
    final target = canaryTcpTarget(candidates);
    final port = target?.config['port'] ?? target?.config['server_port'];
    return port is int && port > 0 ? port : null;
  }

  /// Первый доступный TCP-кандидат (хост и порт) для canary-проверки.
  static ServerNode? canaryTcpTarget(List<ServerNode> candidates) {
    for (final node in candidates) {
      if (node.protocol.isTcp && TunnelConfigComposer.canGenerate(node)) {
        final port = node.config['port'] ?? node.config['server_port'];
        if (port is int && port > 0 && node.address.isNotEmpty) return node;
      }
    }
    return null;
  }
}
