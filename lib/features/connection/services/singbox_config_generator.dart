/// Генератор конфигурации sing-box (1.12+) для поддерживаемых протоколов.
///
/// Создаёт JSON-конфигурацию sing-box на основе узла сервера,
/// правил раздельного туннелирования и локальных `.srs` rule-set'ов.
library;

import 'dart:convert';

import '../../../core/transports/transport_module_runtime.dart';
import '../../../core/utils/protocol_value_normalizer.dart';
import '../../servers/models/network_profile.dart';
import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../models/config_generation_exception.dart';
import '../models/local_rule_set_ref.dart';
import '../models/server_node.dart';
import 'singbox_extra_outbounds.dart';
import 'singbox_masque_builder.dart';
import 'singbox_module_builder.dart';
import 'singbox_multiplex_builder.dart';
import 'singbox_routing_builder.dart';
import 'singbox_tls_builder.dart';
import 'singbox_transport_builder.dart';
import 'singbox_trusttunnel_builder.dart';
import 'singbox_wireguard_builder.dart';

/// Генератор sing-box-lx конфигурации.
class SingBoxConfigGenerator {
  /// Проверяет, может ли генератор построить валидный конфиг для узла [node].
  ///
  /// Собирает только исходящие узла и релея: `ConfigGenerationException`
  /// возникает именно здесь, а DNS, маршруты и JSON-кодирование на ответ не
  /// влияют. Вызывается для каждого кандидата при переключении и failover.
  static bool canGenerate(ServerNode node, {ServerNode? relayNode}) {
    try {
      if (node.isModuleTransport) {
        if (relayNode != null) return false;
        SingBoxModuleBuilder.validateNode(node);
        return true;
      }
      if (relayNode != null) {
        if (relayNode.isModuleTransport) {
          SingBoxModuleBuilder.validateNode(relayNode);
        } else {
          _buildProxyOutbounds(relayNode, tag: 'relay');
        }
      }
      final detourTag = relayNode != null ? 'relay' : null;
      if (_isEndpointProtocol(node.protocol)) {
        _generateWireGuardEndpoint(node, tag: 'proxy', detour: detourTag);
      } else {
        _buildProxyOutbounds(node, tag: 'proxy', detour: detourTag);
      }
      return true;
    } on ConfigGenerationException {
      return false;
    }
  }

  /// Генерирует полную sing-box конфигурацию для узла.
  ///
  /// [node] — целевой узел сервера.
  /// [splitRules] — активные инлайн-правила Split Tunneling.
  /// [ruleSets] — локальные `.srs`-наборы (правило 32).
  /// [routing] — опциональный 3-слойный снимок маршрутизации (режим, Split-DNS,
  /// локальная сеть, пакеты).
  /// [relayNode] — опциональный входной каскадный узел (мульти-каскад, `detour`).
  ///
  /// Returns: JSON-строка конфигурации sing-box.
  /// Throws: [ConfigGenerationException] если конфигурация не может быть создана.
  static String generate(
    ServerNode node, {
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
    RoutingSnapshot? routing,
    ServerNode? relayNode,
    int? tunMtu,
    Map<String, TransportModuleEndpoint> moduleEndpoints = const {},
    Map<String, List<String>> moduleDnsServers = const {},
  }) {
    if (node.isModuleTransport && relayNode != null) {
      throw ConfigGenerationException(
        'Module transport cannot be used as cascaded exit',
        protocol: node.protocol,
        failure: ConfigGenerationFailure.unsupportedProtocol,
      );
    }
    final endpoints = <Map<String, dynamic>>[];
    final outbounds = <Map<String, dynamic>>[];

    if (relayNode != null) {
      outbounds.addAll(
        _buildProxyOutbounds(
          relayNode,
          tag: 'relay',
          moduleEndpoints: moduleEndpoints,
        ),
      );
    }

    final detourTag = relayNode != null ? 'relay' : null;
    if (_isEndpointProtocol(node.protocol)) {
      endpoints.add(
        _generateWireGuardEndpoint(node, tag: 'proxy', detour: detourTag),
      );
    } else {
      outbounds.addAll(
        _buildProxyOutbounds(
          node,
          tag: 'proxy',
          detour: detourTag,
          moduleEndpoints: moduleEndpoints,
        ),
      );
    }

    outbounds.add(const {'type': 'direct', 'tag': 'direct'});

    final config = <String, dynamic>{
      'log': const {'level': 'info', 'timestamp': true},
      'dns': SingBoxRoutingBuilder.buildDnsConfig(
        routing: routing,
        splitRules: splitRules,
        ruleSets: ruleSets,
      ),
      'inbounds': _generateInbounds(
        tunMtu: tunMtu,
        excludePackages: routing?.excludePackages ?? const <String>[],
      ),
      if (endpoints.isNotEmpty) 'endpoints': endpoints,
      'outbounds': outbounds,
      'route': SingBoxRoutingBuilder.buildRouteConfig(
        routing: routing,
        splitRules: splitRules,
        ruleSets: ruleSets,
        moduleBypassRules: SingBoxModuleBuilder.buildRouteBypassRules(
          exitNode: node,
          relayNode: relayNode,
          dnsServersByModule: moduleDnsServers,
        ),
      ),
    };

    try {
      return jsonEncode(config);
    } on JsonUnsupportedObjectError catch (e) {
      throw ConfigGenerationException(
        'Failed to encode config to JSON: ${e.unsupportedObject}',
        protocol: node.protocol,
      );
    }
  }

  static bool _isEndpointProtocol(ProtocolType protocol) => protocol.isEndpoint;

  static bool _supportsMultiplex(ProtocolType protocol) =>
      protocol == ProtocolType.vless ||
      protocol == ProtocolType.vlessReality ||
      protocol == ProtocolType.vmess ||
      protocol == ProtocolType.shadowsocks ||
      protocol == ProtocolType.trojan;

  /// Адреса TUN-интерфейса: IPv4 + IPv6 (ULA).
  ///
  /// IPv6-адрес обязателен (инвариант №18 «no leaks»): без него ядро не
  /// строит IPv6-маршруты, и трафик IPv6 ходит мимо VPN через физический
  /// интерфейс. Нативный мост добавляет запасной ULA, если конфиг его не
  /// содержит — здесь он задаётся явно для ядра 1.14+.
  static const List<String> _tunAddresses = [
    '172.19.0.1/30',
    'fdfe:dcba:9876::1/126',
  ];

  static List<Map<String, dynamic>> _generateInbounds({
    int? tunMtu,
    List<String> excludePackages = const <String>[],
  }) {
    final validMtu = NetworkProfile.normalizeMtu(tunMtu);
    return [
      {
        'type': 'tun',
        'tag': 'tun-in',
        'address': _tunAddresses,
        'auto_route': true,
        'strict_route': true,
        'stack': 'gvisor',
        if (validMtu != null) 'mtu': validMtu,
        if (excludePackages.isNotEmpty) 'exclude_package': excludePackages,
      },
    ];
  }

  /// Строит исходящие узла: обычно одно, у ShadowTLS — два (SS поверх ShadowTLS).
  static List<Map<String, dynamic>> _buildProxyOutbounds(
    ServerNode node, {
    required String tag,
    String? detour,
    Map<String, TransportModuleEndpoint> moduleEndpoints = const {},
  }) {
    if (!node.protocol.coreSupported) {
      throw ConfigGenerationException(
        node.protocol.unsupportedReason ??
            '${node.protocol.displayName} is not supported by the sing-box-lx core',
        protocol: node.protocol,
        failure: ConfigGenerationFailure.unsupportedProtocol,
      );
    }
    if (node.protocol == ProtocolType.shadowTls) {
      return SingBoxExtraOutbounds.shadowTls(node, tag, detour: detour);
    }
    final outbound = switch (node.protocol) {
      ProtocolType.shadowsocks => _generateShadowsocksOutbound(node, tag),
      ProtocolType.hysteria2 => _generateHysteria2Outbound(node, tag),
      ProtocolType.vless ||
      ProtocolType.vlessReality =>
        _generateVlessOutbound(node, tag),
      ProtocolType.anytls => _generateAnyTlsOutbound(node, tag),
      ProtocolType.naive => _generateNaiveOutbound(node, tag),
      ProtocolType.trusttunnel => SingBoxTrustTunnelBuilder.build(node, tag),
      ProtocolType.masque => SingBoxMasqueBuilder.build(node, tag),
      ProtocolType.olcrtc ||
      ProtocolType.stormdns =>
        SingBoxModuleBuilder.buildOutboundForNode(
          node,
          tag,
          moduleEndpoints,
          detour: detour,
        ),
      ProtocolType.vmess => SingBoxExtraOutbounds.vmess(node, tag),
      ProtocolType.tuic => SingBoxExtraOutbounds.tuic(node, tag),
      ProtocolType.trojan => SingBoxExtraOutbounds.trojan(node, tag),
      ProtocolType.shadowTls => throw StateError('unreachable'),
      // Неподдерживаемые протоколы отклоняются выше, до сборки outbound.
      ProtocolType.mieru => throw StateError('unreachable'),
      ProtocolType.wireguard ||
      ProtocolType.amneziaWg =>
        throw ConfigGenerationException(
          'WireGuard/AmneziaWG must be configured as endpoint, not relay outbound',
          protocol: node.protocol,
        ),
    };
    if (detour != null) {
      outbound['detour'] = detour;
    }
    if (_supportsMultiplex(node.protocol)) {
      final multiplex = SingBoxMultiplexBuilder.build(node.config);
      if (multiplex != null) outbound['multiplex'] = multiplex;
    }
    return [outbound];
  }

  static Map<String, dynamic> _generateShadowsocksOutbound(
    ServerNode node,
    String tag,
  ) {
    final config = node.config;
    final port = config['server_port'];
    final method = config['method'];
    final password = config['password'];
    if (port is! int || method is! String || password is! String) {
      throw const ConfigGenerationException(
        'Shadowsocks config missing required fields: server_port, method, password',
        protocol: ProtocolType.shadowsocks,
      );
    }

    return {
      'type': 'shadowsocks',
      'tag': tag,
      'server': node.address,
      'server_port': port,
      'method': method,
      'password': password,
      if (config['plugin'] is String) 'plugin': config['plugin'] as String,
      if (config['plugin_opts'] is String)
        'plugin_opts': config['plugin_opts'] as String,
    };
  }

  static Map<String, dynamic> _generateHysteria2Outbound(
    ServerNode node,
    String tag,
  ) {
    final config = node.config;
    final port = config['port'];
    final password = config['password'];
    if (port is! int || password is! String) {
      throw const ConfigGenerationException(
        'Hysteria2 config missing required fields: port, password',
        protocol: ProtocolType.hysteria2,
      );
    }

    final obfs = config['obfs'];
    final obfsPassword = obfs is Map
        ? ProtocolValueNormalizer.nonEmptyString(obfs['password'])
        : null;
    final obfsType = obfs is Map
        ? ProtocolValueNormalizer.nonEmptyString(obfs['type'])
        : null;
    final serverPorts = ProtocolValueNormalizer.serverPorts(
      config['server_ports'] ?? config['ports'] ?? config['mport'],
    );
    final hopInterval =
        ProtocolValueNormalizer.duration(config['hop_interval']);
    final alpn = ProtocolValueNormalizer.stringList(config['alpn']);
    final sni = ProtocolValueNormalizer.nonEmptyString(config['tls_sni']);
    return {
      'type': 'hysteria2',
      'tag': tag,
      'server': node.address,
      'server_port': port,
      if (serverPorts.isNotEmpty) 'server_ports': serverPorts,
      if (serverPorts.isNotEmpty && hopInterval != null)
        'hop_interval': hopInterval,
      'password': password,
      if (config['up_mbps'] is int) 'up_mbps': config['up_mbps'] as int,
      if (config['down_mbps'] is int) 'down_mbps': config['down_mbps'] as int,
      if (obfsPassword != null)
        'obfs': {
          'type': obfsType ?? 'salamander',
          'password': obfsPassword,
        },
      'tls': {
        'enabled': true,
        'insecure': config['tls_insecure'] == true,
        'alpn': alpn.isNotEmpty ? alpn : const ['h3'],
        if (sni != null) 'server_name': sni,
      },
    };
  }

  /// Генерирует AnyTLS outbound (sing-box 1.12+, TCP + TLS padding/mux).
  static Map<String, dynamic> _generateAnyTlsOutbound(
    ServerNode node,
    String tag,
  ) {
    final config = node.config;
    final port = config['port'];
    final password = config['password'];
    if (port is! int || port <= 0 || password is! String || password.isEmpty) {
      throw const ConfigGenerationException(
        'AnyTLS config missing required fields: port, password',
        protocol: ProtocolType.anytls,
      );
    }

    final fingerprint =
        ProtocolValueNormalizer.nonEmptyString(config['utls_fingerprint']);
    final checkInterval = ProtocolValueNormalizer.duration(
      config['idle_session_check_interval'],
    );
    final idleTimeout = ProtocolValueNormalizer.duration(
      config['idle_session_timeout'],
    );
    final minIdle = config['min_idle_session'];

    return {
      'type': 'anytls',
      'tag': tag,
      'server': node.address,
      'server_port': port,
      'password': password,
      if (checkInterval != null) 'idle_session_check_interval': checkInterval,
      if (idleTimeout != null) 'idle_session_timeout': idleTimeout,
      if (minIdle is int && minIdle >= 0) 'min_idle_session': minIdle,
      'tls': SingBoxTlsBuilder.build(config, defaultFingerprint: fingerprint),
    };
  }

  /// Генерирует полноценный Naive outbound (`type: "naive"`, Cronet) для всех платформ.
  static Map<String, dynamic> _generateNaiveOutbound(
    ServerNode node,
    String tag,
  ) {
    final config = node.config;
    final port = config['port'];
    final username = config['username'];
    if (port is! int || port <= 0 || username is! String) {
      throw const ConfigGenerationException(
        'Naive config missing required fields: port, username',
        protocol: ProtocolType.naive,
      );
    }
    final concurrency = config['insecure_concurrency'];
    final quic = config['quic'] == true;
    final congestion = ProtocolValueNormalizer.naiveQuicCongestionControl(
      config['quic_congestion_control'] ?? config['quic-congestion-control'],
    );
    final udpOverTcp = ProtocolValueNormalizer.naiveUdpOverTcp(
      config['udp_over_tcp'] ?? config['udp-over-tcp'] ?? config['uot'],
      version: config['udp_over_tcp_version'] ??
          config['udp-over-tcp-version'] ??
          config['uot_version'],
    );
    final extraHeaders = ProtocolValueNormalizer.httpHeaders(
      config['extra_headers'] ?? config['extra-headers'],
    );
    return {
      'type': 'naive',
      'tag': tag,
      'server': node.address,
      'server_port': port,
      'username': username,
      'password': config['password'] as String? ?? '',
      if (concurrency is int && concurrency > 0)
        'insecure_concurrency': concurrency,
      if (quic) 'quic': true,
      if (quic && congestion != null) 'quic_congestion_control': congestion,
      if (udpOverTcp != null) 'udp_over_tcp': udpOverTcp,
      if (extraHeaders != null) 'extra_headers': extraHeaders,
      'tls': SingBoxTlsBuilder.buildNaive(config),
    };
  }

  /// Генерирует VLESS outbound (Vision, Reality, XHTTP, Encryption, TLS fragment).
  static Map<String, dynamic> _generateVlessOutbound(
    ServerNode node,
    String tag,
  ) {
    final config = node.config;
    final port = config['port'];
    final uuid = config['uuid'];
    if (port is! int || uuid is! String) {
      throw const ConfigGenerationException(
        'VLESS config missing required fields: port, uuid',
        protocol: ProtocolType.vless,
      );
    }

    final transport = SingBoxTransportBuilder.build(config);
    final rawEncryption =
        ProtocolValueNormalizer.nonEmptyString(config['encryption']);
    final encryption =
        rawEncryption != null && rawEncryption.toLowerCase() != 'none'
            ? rawEncryption
            : null;
    final reality = config['reality'];
    final realityPubKey =
        reality is Map<String, dynamic> ? reality['public_key'] : null;
    if (reality is Map<String, dynamic> &&
        (realityPubKey is! String || realityPubKey.isEmpty)) {
      throw const ConfigGenerationException(
        'VLESS Reality config missing public_key',
        protocol: ProtocolType.vlessReality,
      );
    }
    final hasReality =
        reality is Map<String, dynamic> && realityPubKey is String;
    final rawFingerprint =
        ProtocolValueNormalizer.nonEmptyString(config['utls_fingerprint']);
    final fingerprint = rawFingerprint ?? (hasReality ? 'chrome' : null);
    final rawFlow = ProtocolValueNormalizer.nonEmptyString(config['flow']);
    final hasExplicitFlow = config.containsKey('flow');
    // Без VLESS encryption XTls-Vision несовместим с не-TCP транспортом (XHTTP/WS/gRPC).
    final allowFlow = transport == null || encryption != null;
    final effectiveFlow = !allowFlow
        ? null
        : (hasExplicitFlow
            ? (rawFlow != null && rawFlow.toLowerCase() != 'none'
                ? rawFlow
                : null)
            : (hasReality && transport == null ? 'xtls-rprx-vision' : null));

    return {
      'type': 'vless',
      'tag': tag,
      'server': node.address,
      'server_port': port,
      'uuid': uuid,
      if (encryption != null) 'encryption': encryption,
      if (effectiveFlow != null) 'flow': effectiveFlow,
      if (transport != null) 'transport': transport,
      'tls': SingBoxTlsBuilder.build(
        config,
        defaultFingerprint: fingerprint,
        reality: hasReality
            ? SingBoxTlsBuilder.buildReality(
                reality,
                publicKey: realityPubKey,
              )
            : null,
      ),
    };
  }

  static Map<String, dynamic> _generateWireGuardEndpoint(
    ServerNode node, {
    required String tag,
    String? detour,
  }) =>
      SingBoxWireGuardBuilder.buildEndpoint(node, tag: tag, detour: detour);
}
