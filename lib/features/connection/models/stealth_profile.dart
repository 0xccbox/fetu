/// Автоматическая лестница стелса при DPI-блокировке TLS-канала.
///
/// Уровень 0 — параметры из подписки/подсказки, 1 — фрагментация TLS и
/// записей, 2 — дополнительно смена отпечатка uTLS. Применяется только к
/// TLS-протоколам, которые поддерживают эти опции в ядре.
library;

import 'server_node.dart';

/// Уровни автоматического стелса.
abstract final class StealthProfile {
  /// Максимальный автоматический уровень.
  static const int maxLevel = 2;

  /// Поддерживает ли протокол фрагментацию и отпечаток uTLS.
  static bool supports(ProtocolType protocol) => switch (protocol) {
        ProtocolType.vless ||
        ProtocolType.vlessReality ||
        ProtocolType.vmess ||
        ProtocolType.anytls ||
        ProtocolType.shadowTls ||
        ProtocolType.trojan ||
        ProtocolType.trusttunnel ||
        ProtocolType.masque =>
          true,
        _ => false,
      };

  /// Применяет уровень [level] к конфигу узла (создаёт копию [ServerNode]).
  static ServerNode apply(ServerNode node, int level) {
    if (level <= 0 || !supports(node.protocol)) return node;
    final config = Map<String, dynamic>.from(node.config);
    config['tls_fragment'] = true;
    config['tls_record_fragment'] = true;
    if (level >= 2) {
      final current =
          (config['utls_fingerprint'] ?? '').toString().trim().toLowerCase();
      if (current != 'firefox') config['utls_fingerprint'] = 'firefox';
    }
    return ServerNode(
      id: node.id,
      name: node.name,
      countryCode: node.countryCode,
      address: node.address,
      protocol: node.protocol,
      config: config,
      channelKey: node.channelKey,
      entryId: node.entryId,
    );
  }
}
