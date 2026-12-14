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
  static List<ProtocolType> available(List<ServerNode> candidates) => [
        for (final node in candidates)
          if (TunnelConfigComposer.canGenerate(node)) node.protocol,
      ];

  /// Порт первого доступного TCP-канала (для canary-проверки) или `null`.
  static int? canaryTcpPort(List<ServerNode> candidates) {
    for (final node in candidates) {
      if (node.protocol.isTcp && TunnelConfigComposer.canGenerate(node)) {
        final port = node.config['port'] ?? node.config['server_port'];
        if (port is int && port > 0) return port;
      }
    }
    return null;
  }
}
