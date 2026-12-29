/// Построитель outbound `masque` для sing-box-lx.
///
/// RFC 9484 CONNECT-IP поверх HTTP/3 (QUIC) или HTTP/2 (TLS/TCP).
/// Профиль `cloudflare` — Cloudflare WARP, `standard` — собственный
/// CONNECT-IP сервер. Поддерживается закреплённым ядром без модуля.
library;

import '../../../core/utils/protocol_value_normalizer.dart';
import '../models/config_generation_exception.dart';
import '../models/server_node.dart';

/// Собирает outbound `masque`.
class SingBoxMasqueBuilder {
  const SingBoxMasqueBuilder._();

  static const Set<String> _profiles = {'cloudflare', 'standard'};
  static const Set<String> _vhttpValues = {'auto', 'h3', 'h2'};

  /// Строит outbound для узла [node] с тегом [tag].
  static Map<String, dynamic> build(ServerNode node, String tag) {
    final config = node.config;
    final port = config['port'];
    if (port is! int || port <= 0 || port > 65535) {
      throw const ConfigGenerationException(
        'MASQUE config missing valid port',
        protocol: ProtocolType.masque,
      );
    }

    final profile = (ProtocolValueNormalizer.nonEmptyString(
              config['profile'],
            ) ??
            'cloudflare')
        .toLowerCase();
    if (!_profiles.contains(profile)) {
      throw ConfigGenerationException(
        'MASQUE unknown profile: $profile',
        protocol: ProtocolType.masque,
      );
    }
    final vhttp =
        (ProtocolValueNormalizer.nonEmptyString(config['vhttp']) ?? 'auto')
            .toLowerCase();
    if (!_vhttpValues.contains(vhttp)) {
      throw ConfigGenerationException(
        'MASQUE invalid vhttp: $vhttp',
        protocol: ProtocolType.masque,
      );
    }
    if (profile == 'standard' && vhttp == 'h2') {
      throw const ConfigGenerationException(
        'MASQUE vhttp h2 is not supported for standard profile',
        protocol: ProtocolType.masque,
      );
    }

    final privateKey =
        ProtocolValueNormalizer.nonEmptyString(config['private_key']);
    final publicKey =
        ProtocolValueNormalizer.nonEmptyString(config['public_key']);
    final ip = ProtocolValueNormalizer.nonEmptyString(config['ip']);
    final ipv6 = ProtocolValueNormalizer.nonEmptyString(config['ipv6']);
    final uri = ProtocolValueNormalizer.nonEmptyString(config['uri']);
    if (ip == null && ipv6 == null) {
      throw const ConfigGenerationException(
        'MASQUE config requires ip or ipv6',
        protocol: ProtocolType.masque,
      );
    }
    if (profile == 'cloudflare') {
      if (privateKey == null || publicKey == null) {
        throw const ConfigGenerationException(
          'MASQUE cloudflare profile requires private_key and public_key',
          protocol: ProtocolType.masque,
        );
      }
    }
    if (profile == 'standard' && uri == null) {
      throw const ConfigGenerationException(
        'MASQUE standard profile requires uri',
        protocol: ProtocolType.masque,
      );
    }

    final mtu = config['mtu'];
    final h2Capable =
        vhttp == 'h2' || (vhttp == 'auto' && profile != 'standard');
    if (mtu is num && (mtu < 0 || (h2Capable && mtu > 16000))) {
      throw ConfigGenerationException(
        'MASQUE invalid mtu: $mtu',
        protocol: ProtocolType.masque,
      );
    }

    final tls = _buildTls(config);
    final idleTimeout =
        ProtocolValueNormalizer.duration(config['idle_timeout']);
    final keepAlive =
        ProtocolValueNormalizer.duration(config['keep_alive_period']);
    final networkList =
        _networkList(config['network_list'] ?? config['network']);

    return {
      'type': 'masque',
      'tag': tag,
      'server': node.address,
      'server_port': port,
      'profile': profile,
      'vhttp': vhttp,
      if (privateKey != null) 'private_key': privateKey,
      if (publicKey != null) 'public_key': publicKey,
      if (ip != null) 'ip': ip,
      if (ipv6 != null) 'ipv6': ipv6,
      if (uri != null) 'uri': uri,
      if (mtu is num) 'mtu': mtu.toInt(),
      if (idleTimeout != null) 'idle_timeout': idleTimeout,
      if (keepAlive != null) 'keep_alive_period': keepAlive,
      if (networkList != null) 'network_list': networkList,
      if (tls != null) 'tls': tls,
    };
  }

  static Map<String, dynamic>? _buildTls(Map<String, dynamic> config) {
    final sni = ProtocolValueNormalizer.nonEmptyString(
      config['tls_sni'] ?? config['sni'] ?? config['server_name'],
    );
    final insecure =
        config['tls_insecure'] == true || config['insecure'] == true;
    final disableSni = config['disable_sni'] == true;
    final fragment =
        config['tls_fragment'] == true || config['fragment'] == true;
    final fragmentDelay = ProtocolValueNormalizer.duration(
      config['fragment_fallback_delay'] ??
          config['tls_fragment_fallback_delay'],
    );
    final rawRecordFragment =
        config['tls_record_fragment'] ?? config['record_fragment'];
    final recordFragment = rawRecordFragment is bool ? rawRecordFragment : null;

    final hasAny = sni != null ||
        insecure ||
        disableSni ||
        fragment ||
        recordFragment != null;
    if (!hasAny) return null;
    return {
      'enabled': true,
      'insecure': insecure,
      if (sni != null) 'server_name': sni,
      if (disableSni) 'disable_sni': true,
      if (fragment) 'fragment': true,
      if (fragment && fragmentDelay != null)
        'fragment_fallback_delay': fragmentDelay,
      if (recordFragment != null) 'record_fragment': recordFragment,
    };
  }

  static Object? _networkList(Object? raw) {
    if (raw == null) return null;
    final normalized = ProtocolValueNormalizer.networkList(raw);
    if (normalized == null) {
      if (ProtocolValueNormalizer.stringList(raw).isEmpty) return null;
      throw const ConfigGenerationException(
        'MASQUE network_list must contain tcp or udp',
        protocol: ProtocolType.masque,
      );
    }
    return normalized;
  }
}
