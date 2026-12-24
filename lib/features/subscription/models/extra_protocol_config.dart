/// Сборка config-карты для протоколов совместимости (VMess, TUIC, ShadowTLS).
///
/// Выделено из [SubscriptionNode] (AGENTS.md #1): основная модель хранит
/// только фирменные протоколы, а протоколы сторонних сервисов собираются здесь.
library;

import '../../../core/utils/protocol_value_normalizer.dart';
import '../../connection/models/node_channel.dart';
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

  /// Ключи XHTTP/транспортных настроек, пробрасываемые в [SingBoxTransportBuilder].
  static const List<String> transportExtraKeys = [
    'path',
    'host',
    'service_name',
    'mode',
    'headers',
    'x_padding_bytes',
    'no_grpc_header',
    'xmux',
    'extra',
    'xhttp',
    'session_placement',
    'session_key',
    'seq_placement',
    'seq_key',
    'session_table',
    'session_length',
    'uplink_data_placement',
    'uplink_data_key',
    'uplink_chunk_size',
    'uplink_http_method',
    'x_padding_obfs_mode',
    'x_padding_key',
    'x_padding_header',
    'x_padding_placement',
    'x_padding_method',
    'sc_max_each_post_bytes',
    'sc_min_posts_interval_ms',
  ];

  /// Собирает карту параметров для [protocol] (`vmess`/`tuic`/`shadowtls`).
  static Map<String, dynamic> build(NodeProtocol protocol) {
    return switch (protocol.type) {
      'vmess' => _vmess(protocol),
      'tuic' => _tuic(protocol),
      'trojan' => _trojan(protocol),
      _ => _shadowTls(protocol),
    };
  }

  static Map<String, dynamic> _vmess(NodeProtocol protocol) {
    final c = protocol.credentials;
    final tlsEnabled = _truthy(c['tls_enabled'] ?? c['tls']);
    final normalizedTransport = NodeChannelKey.normalizeTransport(
      ProtocolValueNormalizer.nonEmptyString(c['transport']),
    );
    return <String, dynamic>{
      'port': protocol.port,
      'uuid': ProtocolValueNormalizer.nonEmptyString(c['uuid']) ?? '',
      'alter_id': _asInt(c['alter_id'] ?? c['aid']) ?? 0,
      'security': ProtocolValueNormalizer.nonEmptyString(c['security']) ??
          defaultVmessSecurity,
      if (normalizedTransport != null && normalizedTransport != 'tcp')
        'transport': normalizedTransport,
      for (final key in transportExtraKeys)
        if (c[key] case final val?) key: val,
      'tls_enabled': tlsEnabled,
      ..._tls(c),
    };
  }

  static Map<String, dynamic> _trojan(NodeProtocol protocol) {
    final c = protocol.credentials;
    final transport = NodeChannelKey.normalizeTransport(
      ProtocolValueNormalizer.nonEmptyString(c['transport']),
    );
    return <String, dynamic>{
      'port': protocol.port,
      'password': ProtocolValueNormalizer.nonEmptyString(c['password']) ?? '',
      if (transport != null && transport != 'tcp') 'transport': transport,
      for (final key in transportExtraKeys)
        if (c[key] case final val?) key: val,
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
    final delay = ProtocolValueNormalizer.duration(
      c['fragment_fallback_delay'] ?? c['tls_fragment_fallback_delay'],
    );
    final recordFragment = c['tls_record_fragment'] ?? c['record_fragment'];
    return <String, dynamic>{
      if (sni != null) 'tls_sni': sni,
      if (c['tls_insecure'] ?? c['insecure'] case final bool insecure)
        'tls_insecure': insecure,
      if (c['alpn'] case final alpn?) 'alpn': alpn,
      if (c['tls_fragment'] == true || c['fragment'] == true)
        'tls_fragment': true,
      if (delay != null) 'fragment_fallback_delay': delay,
      if (recordFragment is bool) 'tls_record_fragment': recordFragment,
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
