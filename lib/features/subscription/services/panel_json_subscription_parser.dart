/// Разбор JSON-подписок панелей (sing-box S-UI / Remnawave и Xray).
library;

import '../../../core/utils/protocol_value_normalizer.dart';
import '../models/subscription.dart';
import '../models/subscription_node.dart';
import 'panel_extra_protocol_parser.dart';
import 'panel_protocol_helpers.dart';
import 'panel_wireguard_mapper.dart';
import 'panel_xray_json_parser.dart';
import 'uri_node_merger.dart';

/// Преобразует JSON-профили sing-box и Xray сторонних панелей в [Subscription].
abstract final class PanelJsonSubscriptionParser {
  const PanelJsonSubscriptionParser._();

  static const Set<String> _ignoredSingBoxTypes = {
    'direct',
    'block',
    'dns',
    'selector',
    'urltest',
    'fallback',
    'loadbalance',
  };

  /// Пробует распознать декодированный JSON как профиль sing-box или Xray.
  static Subscription? tryParseDecoded(Object? decoded) {
    if (decoded == null) return null;
    if (decoded is Map) {
      final map = PanelProtocolHelpers.asMap(decoded);
      if (map == null) return null;
      if (map.containsKey('version') && map.containsKey('nodes')) return null;

      final singBoxNodes = _tryParseSingBox(map);
      if (singBoxNodes != null) {
        return PanelProtocolHelpers.buildSubscription(
          singBoxNodes,
          allowEmpty: true,
        );
      }
      final xrayNodes = PanelXrayJsonParser.tryExtract(map);
      if (xrayNodes != null) {
        return PanelProtocolHelpers.buildSubscription(
          xrayNodes,
          allowEmpty: true,
        );
      }
      return null;
    }
    if (decoded is List) {
      final xrayNodes = PanelXrayJsonParser.tryExtract(decoded);
      if (xrayNodes != null) {
        return PanelProtocolHelpers.buildSubscription(
          xrayNodes,
          allowEmpty: true,
        );
      }
    }
    return null;
  }

  static List<SubscriptionNode>? _tryParseSingBox(Map<String, dynamic> root) {
    final rawOutbounds = root['outbounds'];
    final rawEndpoints = root['endpoints'];
    if (rawOutbounds is! List && rawEndpoints is! List) return null;

    var sawSingBoxShape = false;
    final nodes = <SubscriptionNode>[];
    if (rawOutbounds is List) {
      for (final item in rawOutbounds) {
        final out = PanelProtocolHelpers.asMap(item);
        if (out == null || !out.containsKey('type')) continue;
        sawSingBoxShape = true;
        final node = _parseSingBoxOutbound(out);
        if (node != null) nodes.add(node);
      }
    }
    if (rawEndpoints is List) {
      for (final item in rawEndpoints) {
        final ep = PanelProtocolHelpers.asMap(item);
        if (ep == null || !ep.containsKey('type')) continue;
        sawSingBoxShape = true;
        final node = PanelWireGuardMapper.fromSingBoxEndpoint(ep);
        if (node != null) nodes.add(node);
      }
    }
    return sawSingBoxShape ? nodes : null;
  }

  static SubscriptionNode? _parseSingBoxOutbound(Map<String, dynamic> out) {
    final rawType =
        ProtocolValueNormalizer.nonEmptyString(out['type'])?.toLowerCase();
    if (rawType == null || _ignoredSingBoxTypes.contains(rawType)) return null;
    if (rawType == 'wireguard' && out['peers'] is List) {
      return PanelWireGuardMapper.fromSingBoxEndpoint(out);
    }
    if (rawType == 'olcrtc' || rawType == 'stormdns') {
      final moduleName = UriNodeMerger.cleanNodeName(
        ProtocolValueNormalizer.nonEmptyString(out['tag']) ?? rawType,
      );
      return PanelExtraProtocolParser.parseModuleOutbound(
        out,
        rawType,
        name: moduleName,
      );
    }

    final host = ProtocolValueNormalizer.nonEmptyString(out['server']);
    final port = PanelProtocolHelpers.validPort(out['server_port']) ??
        _firstPortFromList(out['server_ports']);
    if (host == null || port == null) return null;
    final name = UriNodeMerger.cleanNodeName(
      ProtocolValueNormalizer.nonEmptyString(out['tag']) ?? '$host:$port',
    );
    final tls = PanelProtocolHelpers.asMap(out['tls']);

    return switch (rawType) {
      'vless' => _vless(out, name: name, host: host, port: port, tls: tls),
      'hysteria2' =>
        _hysteria2(out, name: name, host: host, port: port, tls: tls),
      'anytls' ||
      'any-tls' =>
        _anyTls(out, name: name, host: host, port: port, tls: tls),
      'trojan' => _trojan(out, name: name, host: host, port: port, tls: tls),
      'naive' => _naive(out, name: name, host: host, port: port, tls: tls),
      'trusttunnel' => PanelExtraProtocolParser.parseSingBoxTrustTunnel(
          out,
          name: name,
          host: host,
          port: port,
          tls: tls,
        ),
      'masque' => PanelExtraProtocolParser.parseSingBoxMasque(
          out,
          name: name,
          host: host,
          port: port,
          tls: tls,
        ),
      'shadowsocks' => _shadowsocks(out, name: name, host: host, port: port),
      'vmess' => _vmess(out, name: name, host: host, port: port, tls: tls),
      'tuic' => _tuic(out, name: name, host: host, port: port, tls: tls),
      'wireguard' => PanelWireGuardMapper.fromSingBoxLegacyOutbound(
          out,
          name: name,
          host: host,
          port: port,
        ),
      _ => null,
    };
  }

  static SubscriptionNode? _vless(
    Map<String, dynamic> out, {
    required String name,
    required String host,
    required int port,
    Map<String, dynamic>? tls,
  }) {
    final uuid = ProtocolValueNormalizer.nonEmptyString(out['uuid']);
    if (uuid == null) return null;
    final transportMap = PanelProtocolHelpers.asMap(out['transport']);
    final transport =
        PanelProtocolHelpers.normalizeTransport(transportMap?['type']);
    final encryption =
        ProtocolValueNormalizer.nonEmptyString(out['encryption']);
    final hasEncryption =
        encryption != null && encryption.toLowerCase() != 'none';
    final realityMap = PanelProtocolHelpers.asMap(tls?['reality']);
    final pbk = ProtocolValueNormalizer.nonEmptyString(
      realityMap?['public_key'],
    );
    final reality =
        (realityMap != null && realityMap['enabled'] != false && pbk != null)
            ? <String, dynamic>{
                'public_key': pbk,
                if (PanelProtocolHelpers.scalarString(realityMap['short_id'])
                    case final sid?)
                  'short_id': sid,
                if (ProtocolValueNormalizer.nonEmptyString(tls?['server_name'])
                    case final sni?)
                  'server_name': sni,
              }
            : const <String, dynamic>{};

    final rawFlow = ProtocolValueNormalizer.nonEmptyString(out['flow']);
    final flowDisabled = rawFlow != null && rawFlow.toLowerCase() == 'none';
    final credentials = <String, dynamic>{
      'uuid': uuid,
      if (hasEncryption) 'encryption': encryption,
      if ((transport == null || hasEncryption) && flowDisabled)
        'flow': ''
      else if ((transport == null || hasEncryption) && rawFlow != null)
        'flow': rawFlow
      else if (transport == null && reality.isNotEmpty)
        'flow': '',
      ..._tlsCreds(tls),
    };
    PanelProtocolHelpers.applyTransportFields(
      credentials,
      transport: transport,
      transportMap: transportMap,
    );

    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'vless',
      port: port,
      priority: PanelProtocolHelpers.priorityForType(
        'vless',
        hasReality: reality.isNotEmpty,
      ),
      credentials: credentials,
      reality: reality,
    );
  }

  static SubscriptionNode? _hysteria2(
    Map<String, dynamic> out, {
    required String name,
    required String host,
    required int port,
    Map<String, dynamic>? tls,
  }) {
    final password = PanelProtocolHelpers.scalarString(out['password']);
    if (password == null) return null;
    final serverPorts =
        PanelProtocolHelpers.normalizeServerPorts(out['server_ports']);
    final obfs = PanelProtocolHelpers.asMap(out['obfs']);
    final obfsType =
        ProtocolValueNormalizer.nonEmptyString(obfs?['type'])?.toLowerCase();
    final obfsPass = PanelProtocolHelpers.scalarString(obfs?['password']);
    final hop = ProtocolValueNormalizer.duration(out['hop_interval']);

    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'hysteria2',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('hysteria2'),
      credentials: {
        'password': password,
        if (PanelProtocolHelpers.parseMbps(out['up_mbps']) case final up?)
          'up_mbps': up,
        if (PanelProtocolHelpers.parseMbps(out['down_mbps']) case final down?)
          'down_mbps': down,
        if (serverPorts != null) 'server_ports': serverPorts,
        if (hop != null) 'hop_interval': hop,
        ..._tlsCreds(tls),
      },
      obfuscation: (obfsType == 'salamander' && obfsPass != null)
          ? {'type': 'salamander', 'password': obfsPass}
          : const {},
    );
  }

  static SubscriptionNode? _anyTls(
    Map<String, dynamic> out, {
    required String name,
    required String host,
    required int port,
    Map<String, dynamic>? tls,
  }) {
    final password = PanelProtocolHelpers.scalarString(out['password']);
    if (password == null) return null;
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'anytls',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('anytls'),
      credentials: {
        'password': password,
        if (ProtocolValueNormalizer.duration(out['idle_session_check_interval'])
            case final check?)
          'idle_session_check_interval': check,
        if (ProtocolValueNormalizer.duration(out['idle_session_timeout'])
            case final idle?)
          'idle_session_timeout': idle,
        if (PanelProtocolHelpers.parseInt(out['min_idle_session'])
            case final minIdle?)
          'min_idle_session': minIdle,
        ..._tlsCreds(tls),
      },
    );
  }

  static SubscriptionNode? _trojan(
    Map<String, dynamic> out, {
    required String name,
    required String host,
    required int port,
    Map<String, dynamic>? tls,
  }) {
    final password = PanelProtocolHelpers.scalarString(out['password']);
    if (password == null) return null;
    final transportMap = PanelProtocolHelpers.asMap(out['transport']);
    final transport =
        PanelProtocolHelpers.normalizeTransport(transportMap?['type']);
    final mux = PanelProtocolHelpers.asMap(out['multiplex']);
    final credentials = <String, dynamic>{
      'password': password,
      if (mux != null) 'multiplex': mux,
      ..._tlsCreds(tls),
    };
    PanelProtocolHelpers.applyTransportFields(
      credentials,
      transport: transport,
      transportMap: transportMap,
    );
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'trojan',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('trojan'),
      credentials: credentials,
    );
  }

  static SubscriptionNode? _naive(
    Map<String, dynamic> out, {
    required String name,
    required String host,
    required int port,
    Map<String, dynamic>? tls,
  }) {
    final username = PanelProtocolHelpers.scalarString(out['username']);
    final password = PanelProtocolHelpers.scalarString(out['password']);
    if (username == null || password == null) return null;
    final congestion = ProtocolValueNormalizer.naiveQuicCongestionControl(
      out['quic_congestion_control'] ?? out['quic-congestion-control'],
    );
    final udpOverTcp = ProtocolValueNormalizer.naiveUdpOverTcp(
      out['udp_over_tcp'] ?? out['udp-over-tcp'] ?? out['uot'],
      version: out['udp_over_tcp_version'] ??
          out['udp-over-tcp-version'] ??
          out['uot_version'],
    );
    final extraHeaders = ProtocolValueNormalizer.httpHeaders(
      out['extra_headers'] ?? out['extra-headers'],
    );
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'naive',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('naive'),
      credentials: {
        'username': username,
        'password': password,
        if (PanelProtocolHelpers.truthy(out['quic'])) 'quic': true,
        if (congestion != null) 'quic_congestion_control': congestion,
        if (PanelProtocolHelpers.parseInt(out['insecure_concurrency'])
            case final ic?)
          'insecure_concurrency': ic,
        if (udpOverTcp != null) 'udp_over_tcp': udpOverTcp,
        if (extraHeaders != null) 'extra_headers': extraHeaders,
        ..._tlsCreds(tls),
      },
    );
  }

  static SubscriptionNode? _shadowsocks(
    Map<String, dynamic> out, {
    required String name,
    required String host,
    required int port,
  }) {
    final method = ProtocolValueNormalizer.nonEmptyString(out['method']);
    final password = PanelProtocolHelpers.scalarString(out['password']);
    if (method == null || password == null) return null;
    final plugin = ProtocolValueNormalizer.nonEmptyString(out['plugin']);
    if (plugin != null &&
        (plugin.toLowerCase() == 'shadow-tls' ||
            plugin.toLowerCase() == 'shadowtls')) {
      return null;
    }
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'shadowsocks',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('shadowsocks'),
      credentials: {
        'method': method,
        'password': password,
        if (plugin != null) 'plugin': plugin,
        if (PanelProtocolHelpers.scalarString(out['plugin_opts'])
            case final opts?)
          'plugin_opts': opts,
      },
    );
  }

  static SubscriptionNode? _vmess(
    Map<String, dynamic> out, {
    required String name,
    required String host,
    required int port,
    Map<String, dynamic>? tls,
  }) {
    final uuid = ProtocolValueNormalizer.nonEmptyString(out['uuid']);
    if (uuid == null) return null;
    final transportMap = PanelProtocolHelpers.asMap(out['transport']);
    final transport =
        PanelProtocolHelpers.normalizeTransport(transportMap?['type']);
    final credentials = <String, dynamic>{
      'uuid': uuid,
      if (PanelProtocolHelpers.parseInt(out['alter_id']) case final aid?)
        'alter_id': aid,
      if (ProtocolValueNormalizer.nonEmptyString(out['security'])
          case final sec?)
        'security': sec,
      'tls_enabled': tls != null && tls['enabled'] != false,
      ..._tlsCreds(tls),
    };
    PanelProtocolHelpers.applyTransportFields(
      credentials,
      transport: transport,
      transportMap: transportMap,
    );
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'vmess',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('vmess'),
      credentials: credentials,
    );
  }

  static SubscriptionNode? _tuic(
    Map<String, dynamic> out, {
    required String name,
    required String host,
    required int port,
    Map<String, dynamic>? tls,
  }) {
    final uuid = ProtocolValueNormalizer.nonEmptyString(out['uuid']);
    final password = PanelProtocolHelpers.scalarString(out['password']);
    if (uuid == null || password == null) return null;
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'tuic',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('tuic'),
      credentials: {
        'uuid': uuid,
        'password': password,
        if (ProtocolValueNormalizer.nonEmptyString(out['congestion_control'])
            case final cc?)
          'congestion_control': cc,
        if (ProtocolValueNormalizer.nonEmptyString(out['udp_relay_mode'])
            case final udp?)
          'udp_relay_mode': udp,
        if (PanelProtocolHelpers.truthy(out['zero_rtt_handshake']))
          'zero_rtt_handshake': true,
        ..._tlsCreds(tls),
      },
    );
  }

  static Map<String, dynamic> _tlsCreds(Map<String, dynamic>? tls) {
    if (tls == null) return const {};
    final sni = ProtocolValueNormalizer.nonEmptyString(tls['server_name']);
    final alpn = ProtocolValueNormalizer.stringList(tls['alpn']);
    final utls = PanelProtocolHelpers.asMap(tls['utls']);
    final fp = ProtocolValueNormalizer.nonEmptyString(utls?['fingerprint']);
    final ech = PanelProtocolHelpers.asMap(tls['ech']);
    final echConfig = tls['ech_config'] ?? tls['ech_config_list'];
    return <String, dynamic>{
      if (sni != null) 'tls_sni': sni,
      if (PanelProtocolHelpers.truthy(tls['insecure'])) 'tls_insecure': true,
      if (alpn.isNotEmpty) 'alpn': alpn,
      if (fp != null) 'utls_fingerprint': fp,
      if (ech != null && ech['enabled'] != false) 'ech': ech,
      if (echConfig != null) 'ech_config': echConfig,
      if (PanelProtocolHelpers.truthy(tls['record_fragment']))
        'tls_record_fragment': true,
      if (PanelProtocolHelpers.truthy(tls['fragment'])) 'tls_fragment': true,
      if (ProtocolValueNormalizer.duration(tls['fragment_fallback_delay'])
          case final delay?)
        'fragment_fallback_delay': delay,
    };
  }

  static int? _firstPortFromList(Object? raw) {
    final normalized = PanelProtocolHelpers.normalizeServerPorts(raw);
    if (normalized == null || normalized.isEmpty) return null;
    final first = normalized.first.split(':').first.trim();
    return PanelProtocolHelpers.validPort(first);
  }
}
