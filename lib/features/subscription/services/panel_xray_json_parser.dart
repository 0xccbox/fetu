/// Разбор Xray/v2ray JSON-подписок (3x-ui, Remnawave, Marzban, Happ).
library;

import '../../../core/utils/protocol_value_normalizer.dart';
import '../models/subscription_node.dart';
import 'panel_protocol_helpers.dart';
import 'panel_wireguard_mapper.dart';
import 'uri_node_merger.dart';

/// Преобразует Xray/v2ray JSON-конфиги (объект или массив) в [SubscriptionNode].
abstract final class PanelXrayJsonParser {
  const PanelXrayJsonParser._();

  static const Set<String> _ignoredProtocols = {
    'freedom',
    'direct',
    'blackhole',
    'block',
    'dns',
    'loopback',
  };

  /// Извлекает узлы из одного Xray-конфига или списка Xray-конфигов.
  static List<SubscriptionNode>? tryExtract(Object decoded) {
    final configs = <Map<String, dynamic>>[];
    if (decoded is List) {
      for (final item in decoded) {
        final map = PanelProtocolHelpers.asMap(item);
        if (map != null && map['outbounds'] is List) configs.add(map);
      }
    } else {
      final map = PanelProtocolHelpers.asMap(decoded);
      if (map != null && map['outbounds'] is List) configs.add(map);
    }
    if (configs.isEmpty) return null;

    var sawXrayShape = false;
    final result = <SubscriptionNode>[];
    for (final cfg in configs) {
      final outbounds = cfg['outbounds'] as List<dynamic>;
      final profileName = ProtocolValueNormalizer.nonEmptyString(
        cfg['remarks'] ?? cfg['ps'] ?? cfg['name'],
      );
      for (final rawOut in outbounds) {
        final out = PanelProtocolHelpers.asMap(rawOut);
        if (out == null || !out.containsKey('protocol')) continue;
        sawXrayShape = true;
        final protocol = ProtocolValueNormalizer.nonEmptyString(
          out['protocol'],
        )?.toLowerCase();
        if (protocol == null || _ignoredProtocols.contains(protocol)) continue;
        final node = _parseOutbound(out, profileName: profileName);
        if (node != null) result.add(node);
      }
    }
    return sawXrayShape ? result : null;
  }

  static SubscriptionNode? _parseOutbound(
    Map<String, dynamic> out, {
    String? profileName,
  }) {
    final protocol = (out['protocol'] as String).trim().toLowerCase();
    final settings = PanelProtocolHelpers.asMap(out['settings']) ?? const {};
    final stream =
        PanelProtocolHelpers.asMap(out['streamSettings']) ?? const {};
    final fallbackName = ProtocolValueNormalizer.nonEmptyString(out['tag']);
    final rawName = profileName ?? fallbackName;

    return switch (protocol) {
      'vless' => _parseVless(settings, stream, rawName),
      'vmess' => _parseVmess(settings, stream, rawName),
      'shadowsocks' => _parseShadowsocks(settings, rawName),
      'hysteria2' || 'hy2' => _parseHysteria2(settings, stream, rawName),
      'tuic' => _parseTuic(settings, stream, rawName),
      'trojan' => _parseTrojan(settings, stream, rawName),
      'wireguard' => _parseWireGuard(settings, rawName),
      _ => null,
    };
  }

  static SubscriptionNode? _parseTrojan(
    Map<String, dynamic> settings,
    Map<String, dynamic> stream,
    String? rawName,
  ) {
    final servers = settings['servers'];
    if (servers is! List || servers.isEmpty) return null;
    final server = PanelProtocolHelpers.asMap(servers.first);
    if (server == null) return null;
    final host = ProtocolValueNormalizer.nonEmptyString(server['address']);
    final port = PanelProtocolHelpers.validPort(server['port']);
    final password = PanelProtocolHelpers.scalarString(server['password']);
    if (host == null || port == null || password == null) return null;
    final transport =
        PanelProtocolHelpers.normalizeTransport(stream['network']);
    final credentials = <String, dynamic>{
      'password': password,
      ..._parseTlsCredentials(stream),
    };
    _applyXrayTransport(credentials, stream, transport);
    return UriNodeMerger.buildSingleProtocolNode(
      name: UriNodeMerger.cleanNodeName(rawName ?? '$host:$port'),
      host: host,
      type: 'trojan',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('trojan'),
      credentials: credentials,
    );
  }

  static SubscriptionNode? _parseVless(
    Map<String, dynamic> settings,
    Map<String, dynamic> stream,
    String? rawName,
  ) {
    final vnext = settings['vnext'];
    if (vnext is! List || vnext.isEmpty) return null;
    final server = PanelProtocolHelpers.asMap(vnext.first);
    if (server == null) return null;
    final host = ProtocolValueNormalizer.nonEmptyString(server['address']);
    final port = PanelProtocolHelpers.validPort(server['port']);
    final users = server['users'];
    final user = users is List && users.isNotEmpty
        ? PanelProtocolHelpers.asMap(users.first)
        : null;
    final uuid = ProtocolValueNormalizer.nonEmptyString(user?['id']);
    if (host == null || port == null || uuid == null) return null;

    final transport =
        PanelProtocolHelpers.normalizeTransport(stream['network']);
    final encryption = ProtocolValueNormalizer.nonEmptyString(
      user?['encryption'],
    );
    final hasEncryption =
        encryption != null && encryption.toLowerCase() != 'none';
    final rawFlow = ProtocolValueNormalizer.nonEmptyString(user?['flow']);
    final flowDisabled = rawFlow != null && rawFlow.toLowerCase() == 'none';
    final reality = _parseReality(stream);
    // Заявлен Reality, но публичного ключа нет: узел заведомо нерабочий,
    // не подменяем ключ паролем и не превращаем молча в обычный VLESS (B2).
    if (reality.isEmpty &&
        ProtocolValueNormalizer.nonEmptyString(stream['security'])
                ?.toLowerCase() ==
            'reality') {
      return null;
    }
    final tlsCreds = _parseTlsCredentials(stream);

    final credentials = <String, dynamic>{
      'uuid': uuid,
      if (hasEncryption) 'encryption': encryption,
      if ((transport == null || hasEncryption) && flowDisabled)
        'flow': ''
      else if ((transport == null || hasEncryption) && rawFlow != null)
        'flow': rawFlow
      else if (transport == null && reality.isNotEmpty)
        'flow': '',
      ...tlsCreds,
    };
    _applyXrayTransport(credentials, stream, transport);

    return UriNodeMerger.buildSingleProtocolNode(
      name: UriNodeMerger.cleanNodeName(rawName ?? '$host:$port'),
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

  static SubscriptionNode? _parseVmess(
    Map<String, dynamic> settings,
    Map<String, dynamic> stream,
    String? rawName,
  ) {
    final vnext = settings['vnext'];
    if (vnext is! List || vnext.isEmpty) return null;
    final server = PanelProtocolHelpers.asMap(vnext.first);
    if (server == null) return null;
    final host = ProtocolValueNormalizer.nonEmptyString(server['address']);
    final port = PanelProtocolHelpers.validPort(server['port']);
    final users = server['users'];
    final user = users is List && users.isNotEmpty
        ? PanelProtocolHelpers.asMap(users.first)
        : null;
    final uuid = ProtocolValueNormalizer.nonEmptyString(user?['id']);
    if (host == null || port == null || uuid == null) return null;

    final transport =
        PanelProtocolHelpers.normalizeTransport(stream['network']);
    final security = ProtocolValueNormalizer.nonEmptyString(user?['security']);
    final alterId = PanelProtocolHelpers.parseInt(user?['alterId']) ?? 0;
    final tlsCreds = _parseTlsCredentials(stream);
    final secMode = ProtocolValueNormalizer.nonEmptyString(stream['security'])
        ?.toLowerCase();

    final credentials = <String, dynamic>{
      'uuid': uuid,
      if (alterId > 0) 'alter_id': alterId,
      if (security != null) 'security': security,
      'tls_enabled': secMode == 'tls',
      ...tlsCreds,
    };
    _applyXrayTransport(credentials, stream, transport);

    return UriNodeMerger.buildSingleProtocolNode(
      name: UriNodeMerger.cleanNodeName(rawName ?? '$host:$port'),
      host: host,
      type: 'vmess',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('vmess'),
      credentials: credentials,
    );
  }

  static SubscriptionNode? _parseShadowsocks(
    Map<String, dynamic> settings,
    String? rawName,
  ) {
    final servers = settings['servers'];
    if (servers is! List || servers.isEmpty) return null;
    final server = PanelProtocolHelpers.asMap(servers.first);
    if (server == null) return null;
    final host = ProtocolValueNormalizer.nonEmptyString(server['address']);
    final port = PanelProtocolHelpers.validPort(server['port']);
    final method = ProtocolValueNormalizer.nonEmptyString(server['method']);
    final password = ProtocolValueNormalizer.nonEmptyString(server['password']);
    if (host == null || port == null || method == null || password == null) {
      return null;
    }
    return UriNodeMerger.buildSingleProtocolNode(
      name: UriNodeMerger.cleanNodeName(rawName ?? '$host:$port'),
      host: host,
      type: 'shadowsocks',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('shadowsocks'),
      credentials: {'method': method, 'password': password},
    );
  }

  static SubscriptionNode? _parseHysteria2(
    Map<String, dynamic> settings,
    Map<String, dynamic> stream,
    String? rawName,
  ) {
    final servers = settings['servers'];
    final first = servers is List && servers.isNotEmpty
        ? PanelProtocolHelpers.asMap(servers.first)
        : null;
    final source = first ?? settings;
    final host = ProtocolValueNormalizer.nonEmptyString(
      source['address'] ?? source['server'],
    );
    final port =
        PanelProtocolHelpers.validPort(source['port'] ?? source['server_port']);
    final password = ProtocolValueNormalizer.nonEmptyString(
      source['password'] ?? source['auth'],
    );
    if (host == null || port == null || password == null) return null;

    final tlsCreds = _parseTlsCredentials(stream);
    final hysteriaSettings =
        PanelProtocolHelpers.asMap(stream['hysteriaSettings']);
    final obfs = PanelProtocolHelpers.asMap(
      hysteriaSettings?['obfs'] ?? source['obfs'],
    );
    final obfsType =
        ProtocolValueNormalizer.nonEmptyString(obfs?['type'])?.toLowerCase();
    final obfsPassword =
        ProtocolValueNormalizer.nonEmptyString(obfs?['password']);
    return UriNodeMerger.buildSingleProtocolNode(
      name: UriNodeMerger.cleanNodeName(rawName ?? '$host:$port'),
      host: host,
      type: 'hysteria2',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('hysteria2'),
      credentials: {'password': password, ...tlsCreds},
      obfuscation: (obfsType == 'salamander' && obfsPassword != null)
          ? {'type': 'salamander', 'password': obfsPassword}
          : const {},
    );
  }

  static SubscriptionNode? _parseTuic(
    Map<String, dynamic> settings,
    Map<String, dynamic> stream,
    String? rawName,
  ) {
    final host = ProtocolValueNormalizer.nonEmptyString(
      settings['address'] ?? settings['server'],
    );
    final port = PanelProtocolHelpers.validPort(
      settings['port'] ?? settings['server_port'],
    );
    final uuid = ProtocolValueNormalizer.nonEmptyString(settings['uuid']);
    final password = PanelProtocolHelpers.scalarString(settings['password']);
    if (host == null || port == null || uuid == null || password == null) {
      return null;
    }

    return UriNodeMerger.buildSingleProtocolNode(
      name: UriNodeMerger.cleanNodeName(rawName ?? '$host:$port'),
      host: host,
      type: 'tuic',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('tuic'),
      credentials: {
        'uuid': uuid,
        'password': password,
        ..._parseTlsCredentials(stream),
      },
    );
  }

  static SubscriptionNode? _parseWireGuard(
    Map<String, dynamic> settings,
    String? rawName,
  ) {
    final privateKey =
        ProtocolValueNormalizer.nonEmptyString(settings['secretKey']);
    final peers = settings['peers'];
    final peer = peers is List && peers.isNotEmpty
        ? PanelProtocolHelpers.asMap(peers.first)
        : null;
    final endpoint =
        ProtocolValueNormalizer.nonEmptyString(peer?['endpoint']) ?? '';
    final sep = endpoint.lastIndexOf(':');
    if (privateKey == null || sep <= 0) return null;
    final host = endpoint.substring(0, sep).replaceAll(RegExp(r'^\[|\]$'), '');
    final port = PanelProtocolHelpers.validPort(endpoint.substring(sep + 1));
    final publicKey =
        ProtocolValueNormalizer.nonEmptyString(peer?['publicKey']);
    if (host.isEmpty || port == null || publicKey == null) return null;

    return PanelWireGuardMapper.buildNode(
      extraSource: settings,
      type: 'wireguard',
      name: UriNodeMerger.cleanNodeName(rawName ?? '$host:$port'),
      host: host,
      port: port,
      privateKey: privateKey,
      publicKey: publicKey,
      psk: ProtocolValueNormalizer.nonEmptyString(peer?['preSharedKey']),
      rawAddresses: ProtocolValueNormalizer.stringList(settings['address']),
      mtu: PanelProtocolHelpers.parseInt(settings['mtu']),
      reserved: peer?['reserved'] ?? settings['reserved'],
    );
  }

  static Map<String, dynamic> _parseReality(Map<String, dynamic> stream) {
    final security = ProtocolValueNormalizer.nonEmptyString(stream['security'])
        ?.toLowerCase();
    final rs = PanelProtocolHelpers.asMap(stream['realitySettings']);
    if (security != 'reality' && rs == null) return const {};
    // Поле `password` в Reality — это не публичный ключ (там бывает UUID или
    // секрет); подставлять его вместо publicKey нельзя (B2).
    final pbk = ProtocolValueNormalizer.nonEmptyString(
      rs?['publicKey'] ?? rs?['public_key'],
    );
    if (pbk == null) return const {};
    final sid = PanelProtocolHelpers.scalarString(
      rs?['shortId'] ?? rs?['short_id'],
    );
    final sni = ProtocolValueNormalizer.nonEmptyString(
      rs?['serverName'] ?? rs?['server_name'],
    );
    final fp = ProtocolValueNormalizer.nonEmptyString(rs?['fingerprint']);
    return <String, dynamic>{
      'public_key': pbk,
      if (sid != null) 'short_id': sid,
      if (sni != null) 'server_name': sni,
      if (fp != null) 'fingerprint': fp,
    };
  }

  static Map<String, dynamic> _parseTlsCredentials(
    Map<String, dynamic> stream,
  ) {
    final security = ProtocolValueNormalizer.nonEmptyString(stream['security'])
        ?.toLowerCase();
    final map = PanelProtocolHelpers.asMap(
      security == 'reality' ? stream['realitySettings'] : stream['tlsSettings'],
    );
    if (map == null) return const {};
    final sni = ProtocolValueNormalizer.nonEmptyString(
      map['serverName'] ?? map['server_name'],
    );
    final alpn = ProtocolValueNormalizer.stringList(map['alpn']);
    final fp = ProtocolValueNormalizer.nonEmptyString(
      map['fingerprint'] ?? map['fp'],
    );
    final insecure =
        PanelProtocolHelpers.truthy(map['allowInsecure'] ?? map['insecure']);
    final ech = map['echConfigList'] ??
        map['ech_config_list'] ??
        map['echConfig'] ??
        map['ech_config'];
    return <String, dynamic>{
      if (sni != null) 'tls_sni': sni,
      if (insecure) 'tls_insecure': true,
      if (alpn.isNotEmpty) 'alpn': alpn,
      if (fp != null) 'utls_fingerprint': fp,
      if (ech != null) 'ech_config': ech,
    };
  }

  static void _applyXrayTransport(
    Map<String, dynamic> target,
    Map<String, dynamic> stream,
    String? transport,
  ) {
    if (transport == null) return;
    final sub = switch (transport) {
      'ws' => PanelProtocolHelpers.asMap(stream['wsSettings']),
      'httpupgrade' =>
        PanelProtocolHelpers.asMap(stream['httpupgradeSettings']),
      'xhttp' => PanelProtocolHelpers.asMap(
          stream['xhttpSettings'] ?? stream['splithttpSettings'],
        ),
      'grpc' => PanelProtocolHelpers.asMap(stream['grpcSettings']),
      'http' => PanelProtocolHelpers.asMap(stream['httpSettings']),
      _ => null,
    };
    PanelProtocolHelpers.applyTransportFields(
      target,
      transport: transport,
      transportMap: sub,
      path: sub?['path'],
      host: sub?['host'],
      serviceName: sub?['serviceName'] ?? sub?['service_name'],
      mode: sub?['mode'],
      headers: sub?['headers'],
      extra: sub?['extra'],
    );
  }
}
