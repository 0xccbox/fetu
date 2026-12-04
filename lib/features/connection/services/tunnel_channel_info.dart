/// Возможности набора каналов узла: поддерживаемые протоколы и TCP-порт.
library;

import '../models/server_node.dart';
import 'singbox_config_generator.dart';

/// Читает из набора кандидатов то, что умеет собрать генератор sing-box.
///
/// Чистый слой без состояния: используется сервисом подключения и failover
/// для выбора протокола и canary-проверки живого TCP-канала.
abstract final class TunnelChannelInfo {
  /// Протоколы кандидатов, которые поддерживаются генератором конфигурации.
  static List<ProtocolType> available(List<ServerNode> candidates) => [
        for (final node in candidates)
          if (SingBoxConfigGenerator.canGenerate(node)) node.protocol,
      ];

  /// Порт первого доступного TCP-канала (для canary-проверки) или `null`.
  static int? canaryTcpPort(List<ServerNode> candidates) {
    for (final node in candidates) {
      if (node.protocol.isTcp && SingBoxConfigGenerator.canGenerate(node)) {
        final port = node.config['port'] ?? node.config['server_port'];
        if (port is int && port > 0) return port;
      }
    }
    return null;
  }
}
