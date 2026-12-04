/// Сборка config-карты для протоколов совместимости (VMess, TUIC, ShadowTLS).
///
/// Выделено из [SubscriptionNode] (AGENTS.md #1): основная модель хранит
/// только фирменные протоколы, а протоколы сторонних сервисов собираются здесь.
library;

import '../../../core/utils/protocol_value_normalizer.dart';
import 'node_protocol.dart';

/// Строит карту параметров для генератора sing-box.
class ExtraProtocolConfig {
  const ExtraProtocolConfig._();

  /// Версия ShadowTLS по умолчанию (v3 — актуальная и самая стойкая).
  static const int defaultShadowTlsVersion = 3;

  /// Метод шифрования Shadowsocks внутри ShadowTLS по умолчанию.
  static const String defaultShadowTlsMethod = 'aes-128-gcm';

  /// Алгоритм шифрования VMess по умолчанию.
  static const String defaultVmessSecurity = 'auto';

  /// Алгоритм управления перегрузкой TUIC по умолчанию.
  static const String defaultTuicCongestion = 'bbr';

  /// Режим UDP-релея TUIC по умолчанию.
  static const String defaultTuicUdpRelay = 'native';

  /// Собирает карту параметров для [protocol] (`vmess`/`tuic`/`shadowtls`).
  static Map<String, dynamic> build(NodeProtocol protocol) {
    return switch (protocol.type) {
      'vmess' => _vmess(protocol),
      'tuic' => _tuic(protocol),
      _ => _shadowTls(protocol),
    };
  }

  static Map<String, dynamic> _vmess(NodeProtocol protocol) {
    final c = protocol.credentials;
    final tlsEnabled = _truthy(c['tls_enabled'] ?? c['tls']);
    return <String, dynamic>{
      'port': protocol.port,
      'uuid': ProtocolValueNormalizer.nonEmptyString(c['uuid']) ?? '',
      'alter_id': _asInt(c['alter_id'] ?? c['aid']) ?? 0,
      'security': ProtocolValueNormalizer.nonEmptyString(c['security']) ??
          defaultVmessSecurity,
      if (c['transport'] != null) 'transport': c['transport'],
      if (c['path'] != null) 'path': c['path'],
      if (c['host'] != null) 'host': c['host'],
      if (c['service_name'] != null) 'service_name': c['service_name'],
      'tls_enabled': tlsEnabled,
      ..._tls(c),
    };
  }

  static Map<String, dynamic> _tuic(NodeProtocol protocol) {
    final c = protocol.credentials;
    return <String, dynamic>{
      'port': protocol.port,
      'uuid': ProtocolValueNormalizer.nonEmptyString(c['uuid']) ?? '',
      'password': ProtocolValueNormalizer.nonEmptyString(c['password']) ?? '',
      'congestion_control':
          ProtocolValueNormalizer.nonEmptyString(c['congestion_control']) ??
              defaultTuicCongestion,
      'udp_relay_mode':
          ProtocolValueNormalizer.nonEmptyString(c['udp_relay_mode']) ??
              defaultTuicUdpRelay,
      if (_truthy(c['zero_rtt_handshake'])) 'zero_rtt_handshake': true,
      ..._tls(c),
    };
  }

  static Map<String, dynamic> _shadowTls(NodeProtocol protocol) {
    final c = protocol.credentials;
    return <String, dynamic>{
      'port': protocol.port,
      'method': ProtocolValueNormalizer.nonEmptyString(c['method']) ??
          defaultShadowTlsMethod,
      'password': ProtocolValueNormalizer.nonEmptyString(c['password']) ?? '',
      'shadowtls_password':
          ProtocolValueNormalizer.nonEmptyString(c['shadowtls_password']) ?? '',
      'shadowtls_version':
          _asInt(c['shadowtls_version']) ?? defaultShadowTlsVersion,
      ..._tls(c),
    };
  }

  /// Общие TLS-поля (SNI, insecure, ALPN, uTLS-отпечаток).
  static Map<String, dynamic> _tls(Map<String, dynamic> c) {
    final sni = ProtocolValueNormalizer.nonEmptyString(
      c['tls_sni'] ?? c['sni'] ?? c['server_name'],
    );
    final fingerprint = ProtocolValueNormalizer.nonEmptyString(
      c['utls_fingerprint'] ?? c['fp'],
    );
    return <String, dynamic>{
      if (sni != null) 'tls_sni': sni,
      if (c['tls_insecure'] ?? c['insecure'] case final bool insecure)
        'tls_insecure': insecure,
      if (c['alpn'] case final alpn?) 'alpn': alpn,
      if (fingerprint != null) 'utls_fingerprint': fingerprint,
    };
  }

  static bool _truthy(Object? value) {
    if (value is bool) return value;
    if (value is String) {
      final v = value.trim().toLowerCase();
      return v == 'true' || v == '1' || v == 'tls';
    }
    return false;
  }

  static int? _asInt(Object? value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }
}
