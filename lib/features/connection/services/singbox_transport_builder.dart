/// Сборка блока `transport` sing-box для VLESS и VMess (ws/grpc/http/httpupgrade).
library;

import '../../../core/utils/protocol_value_normalizer.dart';

/// Строит блок `transport` из config-карты узла.
class SingBoxTransportBuilder {
  const SingBoxTransportBuilder._();

  /// Возвращает блок transport или `null` для обычного TCP.
  ///
  /// Псевдонимы: `xhttp`/`splithttp`/`h2` → `http`.
  static Map<String, dynamic>? build(Map<String, dynamic> config) {
    final raw = ProtocolValueNormalizer.nonEmptyString(config['transport'])
        ?.toLowerCase();
    if (raw == null || raw == 'tcp' || raw == 'raw') return null;
    final mapped = switch (raw) {
      'xhttp' || 'splithttp' || 'h2' => 'http',
      'http' || 'ws' || 'grpc' || 'httpupgrade' => raw,
      _ => raw,
    };
    final path = ProtocolValueNormalizer.nonEmptyString(config['path']);
    final hosts = ProtocolValueNormalizer.stringList(config['host']);
    final serviceName =
        ProtocolValueNormalizer.nonEmptyString(config['service_name']);
    return {
      'type': mapped,
      if (path != null) 'path': path,
      if (mapped == 'http' && hosts.isNotEmpty)
        'host': hosts
      else if (mapped == 'httpupgrade' && hosts.isNotEmpty)
        'host': hosts.first
      else if (mapped == 'ws' && hosts.isNotEmpty)
        'headers': {'Host': hosts.first},
      if (mapped == 'grpc' && serviceName != null) 'service_name': serviceName,
    };
  }
}
