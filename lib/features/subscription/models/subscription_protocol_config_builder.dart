/// Сборка config-карты протоколов узла в формате [SingBoxConfigGenerator].
///
/// Выделено из [SubscriptionNode] для соблюдения SRP и лимита строк (AGENTS.md #1).
library;

import '../../../core/utils/protocol_value_normalizer.dart';
import '../../connection/models/node_channel.dart';
import 'extra_protocol_config.dart';
import 'module_protocol_config_builder.dart';
import 'node_protocol.dart';

/// Преобразует [NodeProtocol] подписки в карту параметров для ядра.
abstract final class SubscriptionProtocolConfigBuilder {
  const SubscriptionProtocolConfigBuilder._();

  /// Собирает config-карту в формате [SingBoxConfigGenerator].
  static Map<String, dynamic> build(NodeProtocol protocol) {
    final c = protocol.credentials;
    final obfs = protocol.obfuscation;
    final built = switch (NodeProtocol.normalizeType(protocol.type)) {
      'shadowsocks' => {
          'server_port': protocol.port,
          'method': c['method'] as String? ?? '2022-blake3-aes-256-gcm',
          'password': c['password'] as String? ?? '',
          if (c['plugin'] != null) 'plugin': c['plugin'],
          if (c['plugin_opts'] != null) 'plugin_opts': c['plugin_opts'],
        },
      'hysteria2' => _buildHysteria2(protocol, c, obfs),
      'vless' => _buildVless(protocol, c, obfs),
      'anytls' || 'any-tls' => _buildAnyTls(protocol, c, obfs),
      'trusttunnel' => _buildTrustTunnel(protocol, c),
      'masque' => _buildMasque(protocol, c),
      'olcrtc' => ModuleProtocolConfigBuilder.buildOlcRtc(c),
      'stormdns' => ModuleProtocolConfigBuilder.buildStormDns(c),
      'vmess' ||
      'tuic' ||
      'trojan' ||
      'shadowtls' ||
      'shadow-tls' =>
        ExtraProtocolConfig.build(protocol),
      'amneziawg' ||
      'amnezia-wg' ||
      'wireguard' =>
        _buildWireGuard(protocol, c),
      _ => _buildGeneric(protocol, c),
    };
    for (final key in _passthroughKeys) {
      if (c[key] case final value?) built[key] = value;
    }
    return built;
  }

  static const List<String> _passthroughKeys = [
    'ech',
    'ech_config',
    'ech_config_path',
    'ech_query_server_name',
    'multiplex',
    'mux',
  ];

  static Map<String, dynamic> _buildHysteria2(
    NodeProtocol protocol,
    Map<String, dynamic> c,
    Map<String, dynamic> obfs,
  ) {
    final obfsPassword =
        ProtocolValueNormalizer.nonEmptyString(obfs['password']);
    final serverPorts = c['server_ports'] ?? c['ports'] ?? c['mport'];
    final hopInterval = ProtocolValueNormalizer.duration(c['hop_interval']);
    final sni = ProtocolValueNormalizer.nonEmptyString(
      c['tls_sni'] ?? c['sni'] ?? c['server_name'],
    );
    return <String, dynamic>{
      'port': protocol.port,
      'password': ProtocolValueNormalizer.nonEmptyString(c['password']) ?? '',
      if (c['up_mbps'] is int) 'up_mbps': c['up_mbps'],
      if (c['down_mbps'] is int) 'down_mbps': c['down_mbps'],
      if (serverPorts != null) 'server_ports': serverPorts,
      if (hopInterval != null) 'hop_interval': hopInterval,
      if (c['alpn'] case final alpn?) 'alpn': alpn,
      if (sni != null) 'tls_sni': sni,
      if (c['tls_insecure'] ?? c['insecure'] case final bool ins)
        'tls_insecure': ins,
      if ((obfs['type'] == 'salamander' || obfs['type'] == 'obfs') &&
          obfsPassword != null)
        'obfs': {
          'type': 'salamander',
          'password': obfsPassword,
        },
    };
  }

  static Map<String, dynamic> _buildVless(
    NodeProtocol protocol,
    Map<String, dynamic> c,
    Map<String, dynamic> obfs,
  ) {
    final normalizedTransport = NodeChannelKey.normalizeTransport(
      ProtocolValueNormalizer.nonEmptyString(c['transport']),
    );
    final isRawTcp =
        normalizedTransport == null || normalizedTransport == 'tcp';
    final encryption = ProtocolValueNormalizer.nonEmptyString(c['encryption']);
    final hasEncryption =
        encryption != null && encryption.toLowerCase() != 'none';
    final explicitFp = ProtocolValueNormalizer.nonEmptyString(
      c['utls_fingerprint'] ?? c['fp'],
    );
    final fingerprint = explicitFp ??
        ((obfs['randomize_tls_fingerprint'] == true ||
                protocol.reality.isNotEmpty)
            ? 'chrome'
            : null);
    final rawFlow = ProtocolValueNormalizer.nonEmptyString(c['flow']);
    final hasExplicitFlow = c.containsKey('flow');
    final effectiveFlow = hasExplicitFlow
        ? (rawFlow != null && rawFlow.toLowerCase() != 'none' ? rawFlow : '')
        : (protocol.reality.isNotEmpty && isRawTcp ? 'xtls-rprx-vision' : null);
    final sni = ProtocolValueNormalizer.nonEmptyString(
      protocol.reality['server_name'] ??
          c['tls_sni'] ??
          c['sni'] ??
          c['server_name'],
    );
    final fragmentDelay = ProtocolValueNormalizer.duration(
      c['fragment_fallback_delay'] ?? c['tls_fragment_fallback_delay'],
    );
    final recordFragment = c['tls_record_fragment'] ?? c['record_fragment'];
    return <String, dynamic>{
      'port': protocol.port,
      'uuid': ProtocolValueNormalizer.nonEmptyString(c['uuid']) ?? '',
      if (hasEncryption) 'encryption': encryption,
      if ((isRawTcp || hasEncryption) && effectiveFlow != null)
        'flow': effectiveFlow,
      if (!isRawTcp) 'transport': normalizedTransport,
      for (final key in ExtraProtocolConfig.transportExtraKeys)
        if (c[key] case final val?) key: val,
      if (protocol.reality.isNotEmpty) 'reality': protocol.reality,
      if (sni != null) 'tls_sni': sni,
      if (c['tls_insecure'] ?? c['insecure'] case final bool ins)
        'tls_insecure': ins,
      if (c['alpn'] case final alpn?) 'alpn': alpn,
      if (c['tls_fragment'] == true ||
          c['fragment'] == true ||
          (obfs['sni_fragmentation'] is Map &&
              (obfs['sni_fragmentation'] as Map)['enabled'] == true))
        'tls_fragment': true,
      if (fragmentDelay != null) 'fragment_fallback_delay': fragmentDelay,
      if (recordFragment is bool) 'tls_record_fragment': recordFragment,
      if (fingerprint != null) 'utls_fingerprint': fingerprint,
    };
  }

  static Map<String, dynamic> _buildAnyTls(
    NodeProtocol protocol,
    Map<String, dynamic> c,
    Map<String, dynamic> obfs,
  ) {
    final explicitFp = ProtocolValueNormalizer.nonEmptyString(
      c['utls_fingerprint'] ?? c['fp'],
    );
    final fingerprint = explicitFp ??
        (obfs['randomize_tls_fingerprint'] == true ? 'chrome' : null);
    final sni = ProtocolValueNormalizer.nonEmptyString(
      c['tls_sni'] ?? c['sni'] ?? c['server_name'],
    );
    final checkInterval = ProtocolValueNormalizer.duration(
      c['idle_session_check_interval'],
    );
    final idleTimeout = ProtocolValueNormalizer.duration(
      c['idle_session_timeout'],
    );
    return <String, dynamic>{
      'port': protocol.port,
      'password': ProtocolValueNormalizer.nonEmptyString(c['password']) ?? '',
      if (sni != null) 'tls_sni': sni,
      if (c['tls_insecure'] ?? c['insecure'] case final bool ins)
        'tls_insecure': ins,
      if (c['alpn'] case final alpn?) 'alpn': alpn,
      if (fingerprint != null) 'utls_fingerprint': fingerprint,
      if (checkInterval != null) 'idle_session_check_interval': checkInterval,
      if (idleTimeout != null) 'idle_session_timeout': idleTimeout,
      if (c['min_idle_session'] case final int minIdle)
        'min_idle_session': minIdle,
    };
  }

  static Map<String, dynamic> _buildTrustTunnel(
    NodeProtocol protocol,
    Map<String, dynamic> c,
  ) {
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
    final rawNetwork = c['network'];
    final quic = c['quic'] == true ||
        c['upstream_protocol'] == 2 ||
        '${c['upstream_protocol'] ?? ''}'.toLowerCase() == 'http3';
    return <String, dynamic>{
      'port': protocol.port,
      'username': ProtocolValueNormalizer.nonEmptyString(c['username']) ?? '',
      'password': ProtocolValueNormalizer.nonEmptyString(c['password']) ?? '',
      if (sni != null) 'tls_sni': sni,
      if (c['tls_insecure'] ?? c['insecure'] case final bool insecure)
        'tls_insecure': insecure,
      if (quic) 'quic': true,
      if (quic && c['quic_congestion_control'] != null)
        'quic_congestion_control': c['quic_congestion_control'],
      if (c['health_check'] == true) 'health_check': true,
      if (ProtocolValueNormalizer.duration(c['idle_timeout']) case final idle?)
        'idle_timeout': idle,
      if (rawNetwork is String && rawNetwork.trim().isNotEmpty)
        'network': rawNetwork.trim()
      else if (rawNetwork is List && rawNetwork.isNotEmpty)
        'network': rawNetwork,
      if (c['alpn'] case final alpn?) 'alpn': alpn,
      if (fingerprint != null) 'utls_fingerprint': fingerprint,
      if (c['tls_fragment'] == true ||
          c['fragment'] == true ||
          c['anti_dpi'] == true)
        'tls_fragment': true,
      if (delay != null) 'fragment_fallback_delay': delay,
      if (recordFragment is bool) 'tls_record_fragment': recordFragment,
      if (c['certificate'] case final cert?) 'certificate': cert,
      if (c['certificate_path'] case final certPath?)
        'certificate_path': certPath,
      if (c['disable_sni'] == true) 'disable_sni': true,
    };
  }

  static Map<String, dynamic> _buildMasque(
    NodeProtocol protocol,
    Map<String, dynamic> c,
  ) {
    final sni = ProtocolValueNormalizer.nonEmptyString(
      c['tls_sni'] ?? c['sni'] ?? c['server_name'],
    );
    final delay = ProtocolValueNormalizer.duration(
      c['fragment_fallback_delay'] ?? c['tls_fragment_fallback_delay'],
    );
    final recordFragment = c['tls_record_fragment'] ?? c['record_fragment'];
    final rawNetworkList = c['network_list'] ?? c['network'];
    final idle = ProtocolValueNormalizer.duration(c['idle_timeout']);
    final keepAlive = ProtocolValueNormalizer.duration(c['keep_alive_period']);
    return <String, dynamic>{
      'port': protocol.port,
      if (ProtocolValueNormalizer.nonEmptyString(c['profile'])
          case final profile?)
        'profile': profile.toLowerCase(),
      if (ProtocolValueNormalizer.nonEmptyString(c['vhttp']) case final vhttp?)
        'vhttp': vhttp.toLowerCase(),
      if (ProtocolValueNormalizer.nonEmptyString(c['private_key'])
          case final key?)
        'private_key': key,
      if (ProtocolValueNormalizer.nonEmptyString(c['public_key'])
          case final key?)
        'public_key': key,
      if (ProtocolValueNormalizer.nonEmptyString(c['ip']) case final ip?)
        'ip': ip,
      if (ProtocolValueNormalizer.nonEmptyString(c['ipv6']) case final ipv6?)
        'ipv6': ipv6,
      if (ProtocolValueNormalizer.nonEmptyString(c['uri']) case final uri?)
        'uri': uri,
      if (c['mtu'] case final num mtu) 'mtu': mtu.toInt(),
      if (idle != null) 'idle_timeout': idle,
      if (keepAlive != null) 'keep_alive_period': keepAlive,
      if (rawNetworkList is String && rawNetworkList.trim().isNotEmpty)
        'network_list': rawNetworkList.trim()
      else if (rawNetworkList is List && rawNetworkList.isNotEmpty)
        'network_list': rawNetworkList,
      if (sni != null) 'tls_sni': sni,
      if (c['tls_insecure'] ?? c['insecure'] case final bool insecure)
        'tls_insecure': insecure,
      if (c['disable_sni'] == true) 'disable_sni': true,
      if (c['tls_fragment'] == true || c['fragment'] == true)
        'tls_fragment': true,
      if (delay != null) 'fragment_fallback_delay': delay,
      if (recordFragment is bool) 'tls_record_fragment': recordFragment,
    };
  }

  static Map<String, dynamic> _buildWireGuard(
    NodeProtocol protocol,
    Map<String, dynamic> c,
  ) =>
      {
        'port': protocol.port,
        if (c['private_key'] ?? c['client_private_key'] case final pk?)
          'private_key': pk,
        if (c['peer_public_key'] ?? c['server_public_key'] case final pub?)
          'peer_public_key': pub,
        if (c['pre_shared_key'] case final psk?) 'pre_shared_key': psk,
        if (c['local_address'] ?? c['local_addresses'] case final addr?)
          'local_address': addr,
        if (c['mtu'] case final mtu?) 'mtu': mtu,
        if (c['reserved'] case final res?) 'reserved': res,
        if (c['persistent_keepalive_interval'] ?? c['keepalive']
            case final keepalive?)
          'persistent_keepalive_interval': keepalive,
        for (final awgKey in const [
          'listen_port',
          'udp_timeout',
          'workers',
          'jc',
          'jmin',
          'jmax',
          's1',
          's2',
          's3',
          's4',
          'h1',
          'h2',
          'h3',
          'h4',
          'i1',
          'i2',
          'i3',
          'i4',
          'i5',
          'id',
          'ip',
          'ib',
          'header_protection_key',
          'content_padding_addition',
          'rekey_after_time',
          'rekey_timeout',
          'reject_after_time',
          'keepalive_timeout',
          'max_handshake_attempts',
          'random_trailers',
          'disable_cookies',
        ])
          if (c[awgKey] case final val?) awgKey: val,
      };

  static Map<String, dynamic> _buildGeneric(
    NodeProtocol protocol,
    Map<String, dynamic> c,
  ) {
    final udpOverTcp = ProtocolValueNormalizer.naiveUdpOverTcp(
      c['udp_over_tcp'] ?? c['udp-over-tcp'] ?? c['uot'],
      version: c['udp_over_tcp_version'] ??
          c['udp-over-tcp-version'] ??
          c['uot_version'],
    );
    final extraHeaders = ProtocolValueNormalizer.httpHeaders(
      c['extra_headers'] ?? c['extra-headers'],
    );
    final congestion = ProtocolValueNormalizer.naiveQuicCongestionControl(
      c['quic_congestion_control'] ?? c['quic-congestion-control'],
    );
    return {
      'port': protocol.port,
      if (c['username'] != null) 'username': c['username'],
      if (c['password'] != null) 'password': c['password'],
      if (c['insecure_concurrency'] != null)
        'insecure_concurrency': c['insecure_concurrency'],
      if (c['quic'] != null) 'quic': c['quic'],
      if (congestion != null) 'quic_congestion_control': congestion,
      if (udpOverTcp != null) 'udp_over_tcp': udpOverTcp,
      if (extraHeaders != null) 'extra_headers': extraHeaders,
      if (c['tls_sni'] ?? c['sni'] ?? c['server_name'] case final sni?)
        'tls_sni': sni,
      if (c['tls_insecure'] ?? c['insecure'] case final bool ins)
        'tls_insecure': ins,
      if (ProtocolValueNormalizer.nonEmptyString(
        c['utls_fingerprint'] ?? c['fp'],
      )
          case final fp?)
        'utls_fingerprint': fp,
      if (c['tls_fragment'] == true || c['fragment'] == true)
        'tls_fragment': true,
      if (ProtocolValueNormalizer.duration(
        c['fragment_fallback_delay'] ?? c['tls_fragment_fallback_delay'],
      )
          case final delay?)
        'fragment_fallback_delay': delay,
      if ((c['tls_record_fragment'] ?? c['record_fragment']) case final bool rf)
        'tls_record_fragment': rf,
    };
  }
}
