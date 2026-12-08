/// Сборка блока `transport` sing-box для VLESS и VMess (ws/grpc/http/httpupgrade).
library;

import '../../../core/utils/protocol_value_normalizer.dart';

/// Строит блок `transport` из config-карты узла.
class SingBoxTransportBuilder {
  const SingBoxTransportBuilder._();

  /// Транспорты Xray, которых нет в ядре sing-box 1.14.x.
  ///
  /// `xhttp`/`splithttp` — собственный транспорт Xray (stream-up/packet-up,
  /// XMUX). В sing-box его нет (PR #4326 и #3879 закрыты без слияния), а
  /// штатный `http` — это обычный HTTP/2, несовместимый с XHTTP-сервером.
  /// Подмена одного другим давала узел, который молча не соединяется.
  static const Set<String> unsupportedTransports = {'xhttp', 'splithttp'};

  /// `true`, если транспорт узла не поддерживается ядром sing-box.
  ///
  /// Такой узел остаётся в подписке, но генерация конфига для него
  /// запрещена: failover пропускает канал (правило 9 — ничего не навязываем).
  static bool isUnsupported(Map<String, dynamic> config) {
    final raw = ProtocolValueNormalizer.nonEmptyString(config['transport'])
        ?.toLowerCase();
    return raw != null && unsupportedTransports.contains(raw);
  }

  /// Возвращает блок transport или `null` для обычного TCP.
  ///
  /// Псевдоним: `h2` → `http` (в sing-box `http` — это HTTP/2).
  /// Для [unsupportedTransports] вызывающий обязан проверить [isUnsupported]
  /// заранее.
  static Map<String, dynamic>? build(Map<String, dynamic> config) {
    final raw = ProtocolValueNormalizer.nonEmptyString(config['transport'])
        ?.toLowerCase();
    if (raw == null || raw == 'tcp' || raw == 'raw') return null;
    final mapped = switch (raw) {
      'h2' => 'http',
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
