/// Преобразование секции `proxies:` из Clash/Mihomo YAML в [Subscription].
///
/// Лексический разбор вынесен в [PanelYamlProxiesReader].
library;

import '../../../core/utils/protocol_value_normalizer.dart';
import '../models/subscription.dart';
import '../models/subscription_node.dart';
import 'panel_extra_protocol_parser.dart';
import 'panel_protocol_helpers.dart';
import 'panel_wireguard_mapper.dart';
import 'panel_yaml_proxies_reader.dart';
import 'uri_node_merger.dart';

/// Парсит Clash/Mihomo YAML-профили сторонних VPN-панелей в [Subscription].
abstract final class PanelYamlSubscriptionParser {
  const PanelYamlSubscriptionParser._();

  /// Пробует распарсить [raw] как Clash/Mihomo YAML с секцией `proxies:`.
  static Subscription? tryParse(String raw) {
    final entries = PanelYamlProxiesReader.tryReadProxies(raw);
    if (entries == null || entries.isEmpty) return null;

    final nodes = <SubscriptionNode>[];
    for (final entry in entries) {
      final node = _buildNode(entry);
      if (node != null) nodes.add(node);
    }
    return PanelProtocolHelpers.buildSubscription(nodes, allowEmpty: true);
  }

  static SubscriptionNode? _buildNode(Map<String, dynamic> entry) {
    final type =
        ProtocolValueNormalizer.nonEmptyString(entry['type'])?.toLowerCase();
    if (type == null) return null;
    if (type == 'olcrtc' || type == 'stormdns') {
      final moduleName = UriNodeMerger.cleanNodeName(
        PanelProtocolHelpers.scalarString(entry['name']) ?? type,
      );
      return PanelExtraProtocolParser.parseModuleOutbound(
        entry,
        type,
        name: moduleName,
      );
    }
    final host = ProtocolValueNormalizer.nonEmptyString(entry['server']);
    final port = PanelProtocolHelpers.validPort(entry['port']);
    if (host == null || port == null) return null;
    final name = UriNodeMerger.cleanNodeName(
      PanelProtocolHelpers.scalarString(entry['name']) ?? '$host:$port',
    );
    final tlsCreds = _clashTlsCreds(entry);

    return switch (type) {
      'vless' =>
        _vless(entry, name: name, host: host, port: port, tls: tlsCreds),
      'vmess' =>
        _vmess(entry, name: name, host: host, port: port, tls: tlsCreds),
      'hysteria2' ||
      'hy2' =>
        _hy2(entry, name: name, host: host, port: port, tls: tlsCreds),
      'tuic' => _tuic(entry, name: name, host: host, port: port, tls: tlsCreds),
      'anytls' =>
        _anyTls(entry, name: name, host: host, port: port, tls: tlsCreds),
      'trojan' =>
        _trojan(entry, name: name, host: host, port: port, tls: tlsCreds),
      'ss' || 'shadowsocks' => _ss(entry, name: name, host: host, port: port),
      'wireguard' => PanelWireGuardMapper.fromClashEntry(
          entry,
          name: name,
          host: host,
          port: port,
        ),
      _ => null,
    };
  }

  static Map<String, dynamic> _clashTlsCreds(Map<String, dynamic> entry) {
    final sni = PanelProtocolHelpers.scalarString(
      entry['servername'] ?? entry['sni'],
    );
    final alpn = ProtocolValueNormalizer.stringList(entry['alpn']);
    final fp = PanelProtocolHelpers.scalarString(
      entry['client-fingerprint'] ?? entry['fingerprint'],
    );
    final insecure = PanelProtocolHelpers.truthy(entry['skip-cert-verify']);
    final ech = PanelProtocolHelpers.asMap(
      entry['ech-opts'] ?? entry['ech'] ?? entry['echOpts'],
    );
    return <String, dynamic>{
      if (sni != null) 'tls_sni': sni,
      if (insecure) 'tls_insecure': true,
      if (alpn.isNotEmpty) 'alpn': alpn,
      if (fp != null) 'utls_fingerprint': fp,
      if (ech != null) 'ech': ech,
    };
  }

  static SubscriptionNode? _vless(
    Map<String, dynamic> entry, {
    required String name,
    required String host,
    required int port,
    required Map<String, dynamic> tls,
  }) {
    final uuid = PanelProtocolHelpers.scalarString(entry['uuid']);
    if (uuid == null) return null;
    final transport = PanelProtocolHelpers.normalizeTransport(entry['network']);
    final encryption = PanelProtocolHelpers.scalarString(entry['encryption']);
    final hasEncryption =
        encryption != null && encryption.toLowerCase() != 'none';
    final ropts = PanelProtocolHelpers.asMap(entry['reality-opts']);
    final pbk = PanelProtocolHelpers.scalarString(ropts?['public-key']);
    final reality = pbk == null
        ? const <String, dynamic>{}
        : <String, dynamic>{
            'public_key': pbk,
            if (PanelProtocolHelpers.scalarString(ropts?['short-id'])
                case final sid?)
              'short_id': sid,
            if (tls['tls_sni'] case final sni?) 'server_name': sni,
          };
    final rawFlow = PanelProtocolHelpers.scalarString(entry['flow']);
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
      ...tls,
    };
    _applyClashTransport(credentials, entry, transport);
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

  static SubscriptionNode? _vmess(
    Map<String, dynamic> entry, {
    required String name,
    required String host,
    required int port,
    required Map<String, dynamic> tls,
  }) {
    final uuid = PanelProtocolHelpers.scalarString(entry['uuid']);
    if (uuid == null) return null;
    final transport = PanelProtocolHelpers.normalizeTransport(entry['network']);
    final credentials = <String, dynamic>{
      'uuid': uuid,
      if (PanelProtocolHelpers.parseInt(entry['alterId']) case final aid?)
        'alter_id': aid,
      if (PanelProtocolHelpers.scalarString(entry['cipher']) case final sec?)
        'security': sec,
      'tls_enabled': PanelProtocolHelpers.truthy(entry['tls']),
      ...tls,
    };
    _applyClashTransport(credentials, entry, transport);
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'vmess',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('vmess'),
      credentials: credentials,
    );
  }

  static SubscriptionNode? _hy2(
    Map<String, dynamic> entry, {
    required String name,
    required String host,
    required int port,
    required Map<String, dynamic> tls,
  }) {
    final password = PanelProtocolHelpers.scalarString(entry['password']);
    if (password == null) return null;
    final obfsType =
        ProtocolValueNormalizer.nonEmptyString(entry['obfs'])?.toLowerCase();
    final obfsPassword =
        PanelProtocolHelpers.scalarString(entry['obfs-password']);
    final ports = PanelProtocolHelpers.normalizeServerPorts(entry['ports']);
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'hysteria2',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('hysteria2'),
      credentials: {
        'password': password,
        if (PanelProtocolHelpers.parseMbps(entry['up']) case final up?)
          'up_mbps': up,
        if (PanelProtocolHelpers.parseMbps(entry['down']) case final down?)
          'down_mbps': down,
        if (ports != null) 'server_ports': ports,
        ...tls,
      },
      obfuscation: (obfsType == 'salamander' && obfsPassword != null)
          ? {'type': 'salamander', 'password': obfsPassword}
          : const {},
    );
  }

  static SubscriptionNode? _tuic(
    Map<String, dynamic> entry, {
    required String name,
    required String host,
    required int port,
    required Map<String, dynamic> tls,
  }) {
    final uuid = PanelProtocolHelpers.scalarString(entry['uuid']);
    final password = PanelProtocolHelpers.scalarString(entry['password']);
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
        if (PanelProtocolHelpers.scalarString(entry['congestion-controller'])
            case final cc?)
          'congestion_control': cc,
        if (PanelProtocolHelpers.scalarString(entry['udp-relay-mode'])
            case final udp?)
          'udp_relay_mode': udp,
        ...tls,
      },
    );
  }

  static SubscriptionNode? _anyTls(
    Map<String, dynamic> entry, {
    required String name,
    required String host,
    required int port,
    required Map<String, dynamic> tls,
  }) {
    final password = PanelProtocolHelpers.scalarString(entry['password']);
    if (password == null) return null;
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'anytls',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('anytls'),
      credentials: {
        'password': password,
        if (PanelProtocolHelpers.parseInt(entry['min-idle-session'])
            case final minIdle?)
          'min_idle_session': minIdle,
        ...tls,
      },
    );
  }

  static SubscriptionNode? _trojan(
    Map<String, dynamic> entry, {
    required String name,
    required String host,
    required int port,
    required Map<String, dynamic> tls,
  }) {
    final password = PanelProtocolHelpers.scalarString(entry['password']);
    if (password == null) return null;
    final transport = PanelProtocolHelpers.normalizeTransport(entry['network']);
    final mux = PanelProtocolHelpers.asMap(entry['smux'] ?? entry['multiplex']);
    final credentials = <String, dynamic>{
      'password': password,
      if (mux != null) 'multiplex': mux,
      ...tls,
    };
    _applyClashTransport(credentials, entry, transport);
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'trojan',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('trojan'),
      credentials: credentials,
    );
  }

  static SubscriptionNode? _ss(
    Map<String, dynamic> entry, {
    required String name,
    required String host,
    required int port,
  }) {
    final method = PanelProtocolHelpers.scalarString(entry['cipher']);
    final password = PanelProtocolHelpers.scalarString(entry['password']);
    if (method == null || password == null) return null;

    final plugin =
        PanelProtocolHelpers.scalarString(entry['plugin'])?.toLowerCase();
    if (plugin == 'shadow-tls' || plugin == 'shadowtls') {
      final opts = PanelProtocolHelpers.asMap(entry['plugin-opts']);
      final tlsPass = PanelProtocolHelpers.scalarString(opts?['password']);
      if (tlsPass == null) return null;
      final tlsHost = PanelProtocolHelpers.scalarString(opts?['host']);
      final version = PanelProtocolHelpers.parseInt(opts?['version']) ?? 3;
      return UriNodeMerger.buildSingleProtocolNode(
        name: name,
        host: host,
        type: 'shadowtls',
        port: port,
        priority: PanelProtocolHelpers.priorityForType('shadowtls'),
        credentials: {
          'method': method,
          'password': password,
          'shadowtls_password': tlsPass,
          'shadowtls_version': version,
          if (tlsHost != null) 'tls_sni': tlsHost,
        },
      );
    }

    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'shadowsocks',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('shadowsocks'),
      credentials: {'method': method, 'password': password},
    );
  }

  static void _applyClashTransport(
    Map<String, dynamic> target,
    Map<String, dynamic> entry,
    String? transport,
  ) {
    if (transport == null) return;
    final sub = switch (transport) {
      'ws' => PanelProtocolHelpers.asMap(entry['ws-opts']),
      'httpupgrade' => PanelProtocolHelpers.asMap(
          entry['httpupgrade-opts'] ?? entry['ws-opts'],
        ),
      'xhttp' => PanelProtocolHelpers.asMap(entry['xhttp-opts']),
      'grpc' => PanelProtocolHelpers.asMap(entry['grpc-opts']),
      'http' => PanelProtocolHelpers.asMap(
          entry['h2-opts'] ?? entry['http-opts'],
        ),
      _ => null,
    };
    PanelProtocolHelpers.applyTransportFields(
      target,
      transport: transport,
      transportMap: sub,
      path: sub?['path'],
      host: sub?['host'],
      serviceName: sub?['grpc-service-name'] ?? sub?['service-name'],
      mode: sub?['mode'],
      headers: sub?['headers'],
      extra: sub?['extra'],
    );
  }
}
