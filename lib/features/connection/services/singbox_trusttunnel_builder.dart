/// Построитель outbound `trusttunnel` для sing-box-lx.
///
/// Протокол AdGuard VPN: HTTP/2 поверх TLS или HTTP/3 поверх QUIC,
/// CONNECT + Basic Auth. Поддерживается закреплённым ядром без отдельного
/// модуля.
library;

import '../../../core/utils/protocol_value_normalizer.dart';
import '../models/config_generation_exception.dart';
import '../models/server_node.dart';
import 'singbox_tls_builder.dart';

/// Собирает outbound `trusttunnel`.
class SingBoxTrustTunnelBuilder {
  const SingBoxTrustTunnelBuilder._();

  static const Set<String> _allowedCongestion = {'bbr', 'cubic', 'reno'};

  /// Строит outbound для узла [node] с тегом [tag].
  static Map<String, dynamic> build(ServerNode node, String tag) {
    final config = node.config;
    final port = config['port'];
    final username = ProtocolValueNormalizer.nonEmptyString(config['username']);
    final password = ProtocolValueNormalizer.nonEmptyString(config['password']);
    if (port is! int || port <= 0 || port > 65535) {
      throw const ConfigGenerationException(
        'TrustTunnel config missing valid port',
        protocol: ProtocolType.trusttunnel,
      );
    }
    if (username == null || password == null) {
      throw const ConfigGenerationException(
        'TrustTunnel config requires username and password',
        protocol: ProtocolType.trusttunnel,
      );
    }

    final quic = config['quic'] == true;
    final rawSni = ProtocolValueNormalizer.nonEmptyString(
      config['tls_sni'] ?? config['sni'] ?? config['server_name'],
    );
    if (rawSni == null && _isIpLiteral(node.address)) {
      throw const ConfigGenerationException(
        'TrustTunnel with IP server requires tls_sni/server_name',
        protocol: ProtocolType.trusttunnel,
      );
    }
    final sni = rawSni ?? node.address;

    final congestionRaw = ProtocolValueNormalizer.nonEmptyString(
      config['quic_congestion_control'] ?? config['quic-congestion-control'],
    )?.toLowerCase();
    if (congestionRaw != null && !_allowedCongestion.contains(congestionRaw)) {
      throw ConfigGenerationException(
        'TrustTunnel unsupported quic_congestion_control: $congestionRaw',
        protocol: ProtocolType.trusttunnel,
      );
    }

    final fingerprint = _resolveFingerprint(config, quic: quic);
    final fragment =
        config['tls_fragment'] == true || config['fragment'] == true;
    final fragmentDelay = ProtocolValueNormalizer.duration(
      config['fragment_fallback_delay'] ??
          config['tls_fragment_fallback_delay'],
    );
    final rawRecordFragment =
        config['tls_record_fragment'] ?? config['record_fragment'];
    final recordFragment = rawRecordFragment is bool ? rawRecordFragment : null;
    final alpn = ProtocolValueNormalizer.stringList(config['alpn']);
    final ech = SingBoxTlsBuilder.buildEch(config);
    final certificate = _inlineCertificate(config);
    final certificatePath =
        ProtocolValueNormalizer.nonEmptyString(config['certificate_path']);

    final tls = <String, dynamic>{
      'enabled': true,
      'insecure': config['tls_insecure'] == true || config['insecure'] == true,
      if (sni.isNotEmpty) 'server_name': sni,
      if (config['disable_sni'] == true) 'disable_sni': true,
      if (alpn.isNotEmpty) 'alpn': alpn,
      if (fingerprint != null)
        'utls': {'enabled': true, 'fingerprint': fingerprint},
      if (fragment) 'fragment': true,
      if (fragment && fragmentDelay != null)
        'fragment_fallback_delay': fragmentDelay,
      if (recordFragment != null) 'record_fragment': recordFragment,
      if (ech != null) 'ech': ech,
      if (certificate != null) 'certificate': certificate,
      if (certificatePath != null) 'certificate_path': certificatePath,
    };

    final network = _network(config['network']);
    final idleTimeout =
        ProtocolValueNormalizer.duration(config['idle_timeout']);
    return {
      'type': 'trusttunnel',
      'tag': tag,
      'server': node.address,
      'server_port': port,
      'username': username,
      'password': password,
      if (network != null) 'network': network,
      if (quic) 'quic': true,
      if (quic && congestionRaw != null)
        'quic_congestion_control': congestionRaw,
      if (config['health_check'] == true) 'health_check': true,
      if (idleTimeout != null) 'idle_timeout': idleTimeout,
      'tls': tls,
    };
  }

  static String? _resolveFingerprint(
    Map<String, dynamic> config, {
    required bool quic,
  }) {
    // uTLS несовместим с QUIC в ядре: для HTTP/3 отпечаток задаёт quic-go.
    if (quic) return null;
    final explicit = ProtocolValueNormalizer.nonEmptyString(
      config['utls_fingerprint'] ?? config['fp'],
    );
    if (explicit != null) {
      return explicit.toLowerCase() == 'none' ? null : explicit;
    }
    return 'chrome';
  }

  static Object? _network(Object? raw) {
    if (raw == null) return null;
    final normalized = ProtocolValueNormalizer.networkList(raw);
    if (normalized == null) {
      if (ProtocolValueNormalizer.stringList(raw).isEmpty) return null;
      throw const ConfigGenerationException(
        'TrustTunnel network must be tcp or udp',
        protocol: ProtocolType.trusttunnel,
      );
    }
    return normalized;
  }

  static Object? _inlineCertificate(Map<String, dynamic> config) {
    final raw = config['certificate'];
    if (raw is List) {
      final values = ProtocolValueNormalizer.stringList(raw);
      return values.isEmpty ? null : values;
    }
    if (raw is String && raw.trim().isNotEmpty) return [raw.trim()];
    return null;
  }

  static bool _isIpLiteral(String value) {
    final trimmed = value.replaceAll(RegExp(r'^\[|\]$'), '');
    if (RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(trimmed)) return true;
    return trimmed.contains(':');
  }
}
