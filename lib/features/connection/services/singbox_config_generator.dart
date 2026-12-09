/// Генератор конфигурации sing-box (1.12+) для поддерживаемых протоколов.
///
/// Создаёт JSON-конфигурацию sing-box на основе узла сервера,
/// правил раздельного туннелирования и локальных `.srs` rule-set'ов.
library;

import 'dart:convert';

import '../../../core/utils/protocol_value_normalizer.dart';
import '../../servers/models/network_profile.dart';
import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../models/local_rule_set_ref.dart';
import '../models/server_node.dart';
import 'singbox_extra_outbounds.dart';
import 'singbox_routing_builder.dart';
import 'singbox_transport_builder.dart';

/// Исключение генерации конфигурации.
class ConfigGenerationException implements Exception {
  final String message;
  final ProtocolType? protocol;

  const ConfigGenerationException(this.message, {this.protocol});

  @override
  String toString() =>
      'ConfigGenerationException: $message${protocol != null ? ' (protocol: $protocol)' : ''}';
}

/// Ядро не принимает выбранный пользователем DNS-адрес.
///
/// Отдельный тип, чтобы UI показал понятный шаг (сменить адрес DNS),
/// а не общее «не удалось подключиться».
class DnsConfigGenerationException extends ConfigGenerationException {
  const DnsConfigGenerationException(super.message);
}

/// Генератор sing-box конфигурации (совместимость с ядром 1.12+).
class SingBoxConfigGenerator {
  /// Проверяет, может ли генератор построить валидный конфиг для узла [node].
  static bool canGenerate(ServerNode node, {ServerNode? relayNode}) {
    try {
      generate(node, relayNode: relayNode);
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
  }) {
    final endpoints = <Map<String, dynamic>>[];
    final outbounds = <Map<String, dynamic>>[];

    if (relayNode != null) {
      outbounds.addAll(_buildProxyOutbounds(relayNode, tag: 'relay'));
    }

    final detourTag = relayNode != null ? 'relay' : null;
    if (_isEndpointProtocol(node.protocol)) {
      endpoints.add(
        _generateWireGuardEndpoint(node, tag: 'proxy', detour: detourTag),
      );
    } else {
      outbounds.addAll(
        _buildProxyOutbounds(node, tag: 'proxy', detour: detourTag),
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
      'inbounds': _generateInbounds(tunMtu: tunMtu),
      if (endpoints.isNotEmpty) 'endpoints': endpoints,
      'outbounds': outbounds,
      'route': SingBoxRoutingBuilder.buildRouteConfig(
        routing: routing,
        splitRules: splitRules,
        ruleSets: ruleSets,
      ),
      // Clash API в памяти позволяет CommandServer снимать реальные метрики трафика.
      'experimental': const {'clash_api': <String, dynamic>{}},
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

  static bool _isEndpointProtocol(ProtocolType protocol) =>
      protocol == ProtocolType.wireguard || protocol == ProtocolType.amneziaWg;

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

  static List<Map<String, dynamic>> _generateInbounds({int? tunMtu}) {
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
      },
    ];
  }

  /// Строит исходящие узла: обычно одно, у ShadowTLS — два (SS поверх ShadowTLS).
  static List<Map<String, dynamic>> _buildProxyOutbounds(
    ServerNode node, {
    required String tag,
    String? detour,
  }) {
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
      ProtocolType.vmess => SingBoxExtraOutbounds.vmess(node, tag),
      ProtocolType.tuic => SingBoxExtraOutbounds.tuic(node, tag),
      ProtocolType.shadowTls => throw StateError('unreachable'),
      // Mieru отсутствует в ядре sing-box 1.14.7 (проверено по бинарнику
      // libbox: 0 вхождений «mieru») — генерация запрещена, канал исключается
      // из failover, узел остаётся в подписке (правило 9: ничего не навязываем).
      ProtocolType.mieru => throw const ConfigGenerationException(
          'Mieru is not supported by the sing-box 1.14.7 core',
          protocol: ProtocolType.mieru,
        ),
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

    final sni = ProtocolValueNormalizer.nonEmptyString(config['tls_sni']);
    final fingerprint =
        ProtocolValueNormalizer.nonEmptyString(config['utls_fingerprint']);
    final alpn = ProtocolValueNormalizer.stringList(config['alpn']);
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
      'tls': {
        'enabled': true,
        'insecure': config['tls_insecure'] == true,
        if (sni != null) 'server_name': sni,
        if (alpn.isNotEmpty) 'alpn': alpn,
        if (fingerprint != null)
          'utls': {'enabled': true, 'fingerprint': fingerprint},
      },
    };
  }

  /// Генерирует Naive outbound.
  ///
  /// Ядро sing-box 1.14.7 собирается без тега `with_naive_outbound` (cronet-go
  /// не линкуется NDK r26), поэтому настоящий Naive-канал с padding-камуфляжем
  /// недоступен. Используется совместимый транспорт `type: http` + TLS: он
  /// работает с сервером Naive (Caddy forwardproxy), но трафик выглядит как
  /// обычный HTTPS-прокси — это известное и задокументированное ограничение.
  static Map<String, dynamic> _generateNaiveOutbound(
    ServerNode node,
    String tag,
  ) {
    final config = node.config;
    final port = config['port'];
    final username = config['username'];
    if (port is! int || username is! String) {
      throw const ConfigGenerationException(
        'Naive config missing required fields: port, username',
        protocol: ProtocolType.naive,
      );
    }

    return {
      'type': 'http',
      'tag': tag,
      'server': node.address,
      'server_port': port,
      'username': username,
      'password': config['password'] as String? ?? '',
      'tls': {
        'enabled': true,
        'insecure': config['tls_insecure'] as bool? ?? false,
        if (config['tls_sni'] is String)
          'server_name': config['tls_sni'] as String,
      },
    };
  }

  /// Генерирует VLESS outbound (Vision + Reality + tls.fragment).
  ///
  /// XHTTP/SplitHTTP ядром sing-box не поддерживается — см. [SingBoxTransportBuilder.isUnsupported].
  ///
  /// `tls.fragment` подтверждён в ядре sing-box 1.14.7
  /// (`OutboundTLSOptions.Fragment`, json `fragment`).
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

    // XHTTP/SplitHTTP — транспорт Xray, в sing-box его нет. Не подменяем его
    // на `http` (HTTP/2): сервер такой запрос не поймёт. Канал исключается из
    // failover, как и Mieru.
    if (SingBoxTransportBuilder.isUnsupported(config)) {
      throw ConfigGenerationException(
        'XHTTP transport is not supported by the sing-box 1.14.x core',
        protocol: node.protocol,
      );
    }
    final transport = SingBoxTransportBuilder.build(config);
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
    final alpn = ProtocolValueNormalizer.stringList(config['alpn']);
    final sni = ProtocolValueNormalizer.nonEmptyString(config['tls_sni']);
    final rawFlow = ProtocolValueNormalizer.nonEmptyString(config['flow']);
    final hasExplicitFlow = config.containsKey('flow');
    final effectiveFlow = transport != null
        ? null
        : (hasExplicitFlow
            ? (rawFlow != null && rawFlow.toLowerCase() != 'none'
                ? rawFlow
                : null)
            : (hasReality ? 'xtls-rprx-vision' : null));

    return {
      'type': 'vless',
      'tag': tag,
      'server': node.address,
      'server_port': port,
      'uuid': uuid,
      if (effectiveFlow != null) 'flow': effectiveFlow,
      if (transport != null) 'transport': transport,
      'tls': {
        'enabled': true,
        'insecure': config['tls_insecure'] == true,
        if (sni != null) 'server_name': sni,
        if (config['tls_fragment'] == true) 'fragment': true,
        if (!hasReality && alpn.isNotEmpty) 'alpn': alpn,
        if (fingerprint != null)
          'utls': {'enabled': true, 'fingerprint': fingerprint},
        if (hasReality)
          'reality': {
            'enabled': true,
            'public_key': realityPubKey,
            'short_id':
                ProtocolValueNormalizer.nonEmptyString(reality['short_id']) ??
                    '',
          },
      },
    };
  }

  static Map<String, dynamic> _generateWireGuardEndpoint(
    ServerNode node, {
    required String tag,
    String? detour,
  }) {
    final config = node.config;
    if (node.protocol == ProtocolType.amneziaWg) {
      const awgKeys = ['jc', 'jmin', 'jmax', 's1', 's2', 'i1', 'i2', 'i3'];
      if (awgKeys.any(config.containsKey)) {
        throw const ConfigGenerationException(
          'AmneziaWG CPS extensions require a custom sing-box fork',
          protocol: ProtocolType.amneziaWg,
        );
      }
    }

    final port = config['port'] as int?;
    final privateKey = config['private_key'] as String?;
    final peerPublicKey = config['peer_public_key'] as String?;
    if (port == null || privateKey == null || peerPublicKey == null) {
      throw ConfigGenerationException(
        'WireGuard config missing required fields: port, private_key, peer_public_key',
        protocol: node.protocol,
      );
    }

    final rawLocal = config['local_address'];
    final localAddresses = switch (rawLocal) {
      final List list => [for (final item in list) item.toString()],
      final String s when s.isNotEmpty => [s],
      _ => const ['10.0.0.2/32'],
    };

    return {
      'type': 'wireguard',
      'tag': tag,
      if (config['mtu'] is int) 'mtu': config['mtu'] as int,
      'address': localAddresses,
      'private_key': privateKey,
      if (detour != null) 'detour': detour,
      'peers': [
        {
          'address': node.address,
          'port': port,
          'public_key': peerPublicKey,
          if (config['pre_shared_key'] is String)
            'pre_shared_key': config['pre_shared_key'] as String,
          'allowed_ips': const ['0.0.0.0/0', '::/0'],
          if (config['reserved'] is List) 'reserved': config['reserved'],
        },
      ],
    };
  }
}
