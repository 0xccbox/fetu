/// Транспорт узла → один «hop» (звено) цепочки shoes (`ClientConfig`).
///
/// Формат сверен с исходниками shoes v0.3.8 (`src/config/types/client.rs`,
/// `quic_client.rs`, `xhttp.rs`). Каждое звено — `address` + вложенные
/// `protocol`-обёртки (tls / reality / xhttp / ws / shadowtls) вокруг
/// внутреннего протокола. Неподдерживаемые shoes протоколы и транспорты
/// отбрасываются [ConfigGenerationException] — тот же тип, что у sing-box,
/// поэтому failover пропускает канал без изменений.
///
/// Известные ограничения shoes (учтены, не блокируют):
/// - нет uTLS-отпечатка и TLS-фрагментации — поля `utls_fingerprint` и
///   `tls_fragment` игнорируются (см. `TunnelCoreCapabilities`);
/// - SNI для Hysteria2 обязателен — shoes сверяет сертификат по адресу
///   сервера, если `quic_settings.sni_hostname` не задан.
library;

import '../../../../core/utils/protocol_value_normalizer.dart';
import '../../models/config_generation_exception.dart';
import '../../models/server_node.dart';

/// Сборка звена цепочки shoes из [ServerNode].
class ShoesTransportBuilder {
  const ShoesTransportBuilder._();

  /// Транспорты Xray, которых нет в shoes (только xhttp/splithttp и ws).
  static const Set<String> unsupportedTransports = {'grpc', 'http', 'h2'};

  /// Строит звено цепочки для [node].
  static Map<String, dynamic> build(ServerNode node) {
    final Map<String, dynamic> protocol;
    switch (node.protocol) {
      case ProtocolType.hysteria2:
        protocol = _hysteria2(node);
      case ProtocolType.tuic:
        protocol = _tuic(node);
      case ProtocolType.anytls:
        protocol = _anytls(node);
      case ProtocolType.vless || ProtocolType.vlessReality:
        protocol = _vless(node);
      case ProtocolType.shadowsocks:
        protocol = _shadowsocks(node);
      case ProtocolType.shadowTls:
        protocol = _shadowTls(node);
      case ProtocolType.vmess:
        protocol = _vmess(node);
      case ProtocolType.naive:
        protocol = _naive(node);
      case ProtocolType.mieru:
        throw const ConfigGenerationException(
          'Mieru is not supported by the shoes core (issue #290 open)',
          protocol: ProtocolType.mieru,
          failure: ConfigGenerationFailure.unsupportedProtocol,
        );
      case ProtocolType.amneziaWg:
        throw const ConfigGenerationException(
          'AmneziaWG is not supported by the shoes core (PR #275 not merged)',
          protocol: ProtocolType.amneziaWg,
          failure: ConfigGenerationFailure.unsupportedProtocol,
        );
      case ProtocolType.wireguard:
        throw const ConfigGenerationException(
          'WireGuard endpoints are not wired for the shoes core yet',
          protocol: ProtocolType.wireguard,
          failure: ConfigGenerationFailure.unsupportedProtocol,
        );
    }
    return {'address': hostPort(node.address, _port(node)), ...protocol};
  }

  /// `host:port` для shoes; IPv6-адрес берётся в скобки.
  static String hostPort(String host, int port) {
    final isIpv6 = host.contains(':') && !host.startsWith('[');
    return '${isIpv6 ? '[$host]' : host}:$port';
  }

  static int _port(ServerNode node) {
    final port = node.config['port'] ?? node.config['server_port'];
    if (port is! int || port <= 0 || port > 65535) {
      throw ConfigGenerationException(
        'Missing or invalid port for ${node.protocol.name}',
        protocol: node.protocol,
      );
    }
    return port;
  }

  static String? _sni(ServerNode node) =>
      ProtocolValueNormalizer.nonEmptyString(node.config['tls_sni']);

  /// SNI с fallback на хост сервера (обязателен для QUIC/TLS-протоколов).
  static String _sniOrHost(ServerNode node) => _sni(node) ?? node.address;

  static Map<String, dynamic>? _tlsSettings(ServerNode node) {
    final config = node.config;
    final alpn = ProtocolValueNormalizer.stringList(config['alpn']);
    final insecure = config['tls_insecure'] == true;
    if (!insecure && alpn.isEmpty) return null;
    return {
      if (insecure) 'verify': false,
      if (alpn.isNotEmpty) 'alpn_protocols': alpn,
    };
  }

  // ---------------------------------------------------------------------------
  // QUIC: Hysteria2, TUIC
  // ---------------------------------------------------------------------------

  static Map<String, dynamic> _quicSettings(ServerNode node) {
    final config = node.config;
    final alpn = ProtocolValueNormalizer.stringList(config['alpn']);
    return {
      'sni_hostname': _sniOrHost(node),
      if (config['tls_insecure'] == true) 'verify': false,
      if (alpn.isNotEmpty) 'alpn_protocols': alpn,
    };
  }

  static Map<String, dynamic> _hysteria2(ServerNode node) {
    final config = node.config;
    final password = ProtocolValueNormalizer.nonEmptyString(config['password']);
    if (password == null) {
      throw const ConfigGenerationException(
        'Hysteria2 config missing required field: password',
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
    final ports = hoppingPorts(
      config['server_ports'] ?? config['ports'] ?? config['mport'],
    );
    final interval = seconds(config['hop_interval']);
    return {
      'quic_settings': _quicSettings(node),
      'protocol': {
        'type': 'hysteria2',
        'password': password,
        if (obfsPassword != null)
          'obfs': {'type': obfsType ?? 'salamander', 'password': obfsPassword},
        if (ports != null)
          'hopping': {
            'ports': ports,
            if (interval != null) 'interval_secs': interval,
          },
        'udp_enabled': true,
      },
    };
  }

  /// Диапазоны портов hopping в формате shoes: `"443,20000-30000"`.
  ///
  /// Принимает список или строку с `a-b` / `a:b` / `a`.
  static String? hoppingPorts(Object? raw) {
    final tokens = ProtocolValueNormalizer.stringList(raw);
    final parts = <String>[];
    for (final token in tokens) {
      final match = RegExp(r'^(\d+)[-:](\d+)$').firstMatch(token);
      if (match != null) {
        parts.add('${match.group(1)}-${match.group(2)}');
        continue;
      }
      if (RegExp(r'^\d+$').hasMatch(token)) parts.add(token);
    }
    return parts.isEmpty ? null : parts.join(',');
  }

  static Map<String, dynamic> _tuic(ServerNode node) {
    final config = node.config;
    final uuid = ProtocolValueNormalizer.nonEmptyString(config['uuid']);
    final password = ProtocolValueNormalizer.nonEmptyString(config['password']);
    if (uuid == null || password == null) {
      throw const ConfigGenerationException(
        'TUIC config missing required fields: uuid, password',
        protocol: ProtocolType.tuic,
      );
    }
    final relayMode =
        ProtocolValueNormalizer.nonEmptyString(config['udp_relay_mode']);
    return {
      'quic_settings': _quicSettings(node),
      'protocol': {
        'type': 'tuic',
        'uuid': uuid,
        'password': password,
        if (relayMode != null) 'udp_relay_mode': relayMode,
        'udp_enabled': true,
      },
    };
  }

  // ---------------------------------------------------------------------------
  // TLS-протоколы: AnyTLS, NaiveProxy, VMess, Shadowsocks, VLESS
  // ---------------------------------------------------------------------------

  /// Обёртка `type: tls` вокруг [inner] с SNI/ALPN/verify.
  static Map<String, dynamic> _tls(
    ServerNode node,
    Map<String, dynamic> inner, {
    bool vision = false,
  }) {
    final settings = _tlsSettings(node);
    return {
      'type': 'tls',
      'sni_hostname': _sniOrHost(node),
      ...?settings,
      if (vision) 'vision': true,
      'protocol': inner,
    };
  }

  static Map<String, dynamic> _anytls(ServerNode node) {
    final config = node.config;
    final password = ProtocolValueNormalizer.nonEmptyString(config['password']);
    if (password == null) {
      throw const ConfigGenerationException(
        'AnyTLS config missing required field: password',
        protocol: ProtocolType.anytls,
      );
    }
    final checkInterval = seconds(config['idle_session_check_interval']);
    final idleTimeout = seconds(config['idle_session_timeout']);
    final minIdle = config['min_idle_session'];
    return {
      'protocol': _tls(node, {
        'type': 'anytls',
        'password': password,
        'udp_enabled': true,
        if (checkInterval != null)
          'idle_session_check_interval_secs': checkInterval,
        if (idleTimeout != null) 'idle_session_timeout_secs': idleTimeout,
        if (minIdle is int && minIdle >= 0) 'min_idle_session': minIdle,
      }),
    };
  }

  static Map<String, dynamic> _naive(ServerNode node) {
    final config = node.config;
    final username = ProtocolValueNormalizer.nonEmptyString(config['username']);
    if (username == null) {
      throw const ConfigGenerationException(
        'Naive config missing required field: username',
        protocol: ProtocolType.naive,
      );
    }
    return {
      'protocol': _tls(node, {
        'type': 'naiveproxy',
        'username': username,
        'password':
            ProtocolValueNormalizer.nonEmptyString(config['password']) ?? '',
        'padding': true,
      }),
    };
  }

  static Map<String, dynamic> _shadowsocksMap(ServerNode node) {
    final config = node.config;
    final method = ProtocolValueNormalizer.nonEmptyString(config['method']);
    final password = ProtocolValueNormalizer.nonEmptyString(config['password']);
    if (method == null || password == null) {
      throw ConfigGenerationException(
        'Shadowsocks config missing required fields: method, password',
        protocol: node.protocol,
      );
    }
    return {
      'type': 'shadowsocks',
      'cipher': method,
      'password': password,
      'udp_enabled': true,
    };
  }

  static Map<String, dynamic> _shadowsocks(ServerNode node) => {
        'protocol': _shadowsocksMap(node),
      };

  static Map<String, dynamic> _shadowTls(ServerNode node) {
    final config = node.config;
    final password =
        ProtocolValueNormalizer.nonEmptyString(config['shadowtls_password']);
    final version = config['shadowtls_version'] is int
        ? config['shadowtls_version'] as int
        : 3;
    if (password == null || version != 3) {
      throw const ConfigGenerationException(
        'ShadowTLS for shoes requires v3 and a password',
        protocol: ProtocolType.shadowTls,
      );
    }
    return {
      'protocol': {
        'type': 'shadowtls',
        'password': password,
        'sni_hostname': _sniOrHost(node),
        'protocol': _shadowsocksMap(node),
      },
    };
  }

  static Map<String, dynamic> _vmess(ServerNode node) {
    final config = node.config;
    final uuid = ProtocolValueNormalizer.nonEmptyString(config['uuid']);
    if (uuid == null) {
      throw const ConfigGenerationException(
        'VMess config missing required field: uuid',
        protocol: ProtocolType.vmess,
      );
    }
    final inner = <String, dynamic>{
      'type': 'vmess',
      'cipher':
          ProtocolValueNormalizer.nonEmptyString(config['security']) ?? 'auto',
      'user_id': uuid,
      'udp_enabled': true,
    };
    final wrapped = _wrapTransport(node, inner);
    return {
      'protocol': config['tls_enabled'] == true ? _tls(node, wrapped) : wrapped,
    };
  }

  static Map<String, dynamic> _vless(ServerNode node) {
    final config = node.config;
    final uuid = ProtocolValueNormalizer.nonEmptyString(config['uuid']);
    if (uuid == null) {
      throw ConfigGenerationException(
        'VLESS config missing required field: uuid',
        protocol: node.protocol,
      );
    }
    final rawFlow = ProtocolValueNormalizer.nonEmptyString(config['flow']);
    final vision =
        rawFlow != null && rawFlow.toLowerCase() == 'xtls-rprx-vision';
    final inner = <String, dynamic>{
      'type': 'vless',
      'user_id': uuid,
      'udp_enabled': true,
    };
    final reality = config['reality'];
    final publicKey = reality is Map
        ? ProtocolValueNormalizer.nonEmptyString(reality['public_key'])
        : null;
    if (reality is Map && publicKey == null) {
      throw const ConfigGenerationException(
        'VLESS Reality config missing public_key',
        protocol: ProtocolType.vlessReality,
      );
    }
    if (publicKey != null) {
      return {
        'protocol': {
          'type': 'reality',
          'public_key': publicKey,
          'short_id': reality is Map
              ? (ProtocolValueNormalizer.nonEmptyString(reality['short_id']) ??
                  '')
              : '',
          'sni_hostname': _sniOrHost(node),
          // В shoes Vision — флаг обёртки TLS/Reality, а не VLESS
          // (`validate_resolved_client_vision_protocol`).
          if (vision) 'vision': true,
          'protocol': inner,
        },
      };
    }
    final wrapped = _wrapTransport(node, inner);
    return {'protocol': _tls(node, wrapped, vision: vision)};
  }

  /// Оборачивает [inner] в `xhttp` или `ws` по полю `transport` узла.
  ///
  /// `tcp`/`raw`/отсутствует — без обёртки. Прочие транспорты (grpc, http,
  /// httpupgrade) в shoes нет — исключение, канал исключается из failover.
  static Map<String, dynamic> _wrapTransport(
    ServerNode node,
    Map<String, dynamic> inner,
  ) {
    final config = node.config;
    final transport =
        ProtocolValueNormalizer.nonEmptyString(config['transport'])
            ?.toLowerCase();
    if (transport == null || transport == 'tcp' || transport == 'raw') {
      return inner;
    }
    final path = ProtocolValueNormalizer.nonEmptyString(config['path']);
    final hosts = ProtocolValueNormalizer.stringList(config['host']);
    if (transport == 'xhttp' || transport == 'splithttp') {
      return {
        'type': 'xhttp',
        if (path != null) 'path': path,
        if (hosts.isNotEmpty) 'host': hosts.first,
        'mode': 'packet-up',
        'http_version': 'h2',
        'protocol': inner,
      };
    }
    if (transport == 'ws') {
      return {
        'type': 'ws',
        if (path != null) 'matching_path': path,
        'protocol': inner,
      };
    }
    throw ConfigGenerationException(
      'Transport "$transport" is not supported by the shoes core',
      protocol: node.protocol,
      failure: ConfigGenerationFailure.unsupportedProtocol,
    );
  }

  /// Go-длительность (`30s`, `45`) → целые секунды.
  static int? seconds(Object? raw) {
    final duration = ProtocolValueNormalizer.duration(raw);
    if (duration == null) return null;
    return int.tryParse(duration.replaceAll('s', ''));
  }
}
