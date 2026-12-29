/// Сборка конфигурации внешних модулей OlcRTC и StormDNS из credentials.
library;

import '../../../core/transports/olcrtc_config.dart';
import '../../../core/transports/stormdns_config.dart';

/// Нормализует параметры модульных протоколов в канонические поля.
abstract final class ModuleProtocolConfigBuilder {
  const ModuleProtocolConfigBuilder._();

  /// Конфиг OlcRTC: провайдер, транспорт, комната, ключ и параметры полосы.
  static Map<String, dynamic> buildOlcRtc(Map<String, dynamic> credentials) {
    final normalized = OlcRtcConfig.normalize(credentials);
    normalized.removeWhere((_, value) => value == null);
    if (normalized['udp'] == false) normalized.remove('udp');
    if (normalized['debug'] == false) normalized.remove('debug');
    return normalized;
  }

  /// Конфиг StormDNS: домены, метод шифрования, ключ и резолверы.
  static Map<String, dynamic> buildStormDns(Map<String, dynamic> credentials) {
    final normalized = StormDnsConfig.normalize(credentials);
    normalized.removeWhere((_, value) => value == null);
    return normalized;
  }
}
