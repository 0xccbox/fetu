/// Парсеры URI-ссылок сторонних протоколов: VMess, TUIC, WireGuard, ShadowTLS.
///
/// Выделены из [UriSubscriptionParser] (AGENTS.md #1, SRP). Каждая функция
/// возвращает `null` для битых или неподдерживаемых ссылок — подписка не
/// падает целиком из-за одной строки.
library;

import 'dart:convert';

import '../models/subscription_node.dart';
import 'panel_protocol_helpers.dart';
import 'uri_node_merger.dart';
import 'uri_parse_utils.dart';
import 'uri_wireguard_parser.dart';

/// Разбор ссылок `vmess://`, `tuic://`, `wireguard://`, `awg://` и ShadowTLS-плагина `ss://`.
class UriExtraProtocolParsers {
  const UriExtraProtocolParsers._();

  /// Схемы, обрабатываемые этим парсером.
  static const List<String> schemes = [
    'vmess',
    'tuic',
    'trojan',
    'wireguard',
    'wg',
    'amneziawg',
    'awg',
  ];

  /// Приоритеты в списке протоколов узла (меньше = раньше).
  static const int tuicPriority = 2;
  static const int wireGuardPriority = 2;
  static const int shadowTlsPriority = 5;
  static const int vmessPriority = 6;

  /// Порты по умолчанию.
  static const int defaultTlsPort = 443;

  /// Транспорты VMess, которые sing-box не поддерживает как клиент.
  static const Set<String> _unsupportedVmessNetworks = {'kcp', 'mkcp', 'quic'};

  /// Разбирает [line] по схеме; `null`, если схема не из [schemes].
  static SubscriptionNode? parse(String line) {
    final lower = line.toLowerCase();
    if (lower.startsWith('vmess://')) return parseVmess(line);
    if (lower.startsWith('tuic://')) return parseTuic(line);
    if (lower.startsWith('trojan://')) return parseTrojan(line);
    if (lower.startsWith('wireguard://') ||
        lower.startsWith('wg://') ||
        lower.startsWith('awg://') ||
        lower.startsWith('amneziawg://')) {
      return parseWireGuard(line);
    }
    return null;
  }

  // ---------------------------------------------------------------- VMess --

  /// `vmess://base64(json)` (v2rayN) или `vmess://uuid@host:port?...`.
  static SubscriptionNode? parseVmess(String line) {
    final body = line.substring('vmess://'.length);
    final hashIdx = body.indexOf('#');
    final main = hashIdx >= 0 ? body.substring(0, hashIdx) : body;
    final fragmentName = hashIdx >= 0
        ? UriParseUtils.safeDecode(body.substring(hashIdx + 1)).trim()
        : '';

    if (main.contains('@')) return _parseVmessUri(line);

    final decoded = UriParseUtils.tryDecodeBase64Text(main);
    if (decoded == null) return null;
    final Object? json;
    try {
      json = jsonDecode(decoded);
    } catch (_) {
      return null;
    }
    if (json is! Map) return null;

    final host = UriParseUtils.normalizeHost('${json['add'] ?? ''}');
    final rawPort = _asInt(json['port']);
    final port =
        rawPort != null && UriParseUtils.isValidPort(rawPort) ? rawPort : null;
    final uuid = '${json['id'] ?? ''}'.trim();
    if (host.isEmpty || port == null || uuid.isEmpty) return null;

    final net = '${json['net'] ?? 'tcp'}'.trim().toLowerCase();
    if (_unsupportedVmessNetworks.contains(net)) return null;
    final tlsEnabled = '${json['tls'] ?? ''}'.trim().toLowerCase() == 'tls';
    final path = '${json['path'] ?? ''}'.trim();
    final hostHeader = '${json['host'] ?? ''}'.trim();
    final sni = '${json['sni'] ?? ''}'.trim();
    final fp = '${json['fp'] ?? ''}'.trim();
    final alpn = '${json['alpn'] ?? ''}'.trim();
    final name = '${json['ps'] ?? ''}'.trim();

    return _buildVmess(
      name: name.isNotEmpty ? name : fragmentName,
      host: host,
      port: port,
      uuid: uuid,
      alterId: _asInt(json['aid']) ?? 0,
      security: '${json['scy'] ?? 'auto'}'.trim(),
      network: net,
      path: path,
      hostHeader: hostHeader,
      tlsEnabled: tlsEnabled,
      sni: sni,
      fingerprint: fp,
      alpn: alpn,
      insecure: _truthy(json['allowInsecure']) || _truthy(json['insecure']),
      mode: '${json['mode'] ?? ''}'.trim(),
      extra: json['extra'],
    );
  }

  static SubscriptionNode? _parseVmessUri(String line) {
    final uri = Uri.tryParse(line);
    if (uri == null || uri.host.isEmpty) return null;
    final p = uri.queryParameters;
    final uuid = UriParseUtils.safeDecode(uri.userInfo).trim();
    final host = UriParseUtils.normalizeHost(uri.host);
    final port = UriParseUtils.portOrFallback(uri, fallback: defaultTlsPort);
    if (port == null || uuid.isEmpty || host.isEmpty) return null;

    final net = (p['type'] ?? 'tcp').trim().toLowerCase();
    if (_unsupportedVmessNetworks.contains(net)) return null;
    return _buildVmess(
      name: UriParseUtils.extractName(uri, fallback: ''),
      host: host,
      port: port,
      uuid: uuid,
      alterId: _asInt(p['aid']) ?? 0,
      security: (p['encryption'] ?? p['scy'] ?? 'auto').trim(),
      network: net,
      path: net == 'grpc' ? (p['serviceName'] ?? '') : (p['path'] ?? ''),
      hostHeader: p['host'] ?? '',
      tlsEnabled: (p['security'] ?? '').trim().toLowerCase() == 'tls',
      sni: p['sni'] ?? p['peer'] ?? '',
      fingerprint: p['fp'] ?? '',
      alpn: p['alpn'] ?? '',
      insecure: UriParseUtils.isTruthyFlag(p['allowInsecure']) ||
          UriParseUtils.isTruthyFlag(p['insecure']),
      mode: (p['mode'] ?? '').trim(),
      extra: _tryDecodeExtraJson(p['extra']),
    );
  }

  static SubscriptionNode? _buildVmess({
    required String name,
    required String host,
    required int port,
    required String uuid,
    required int alterId,
    required String security,
    required String network,
    required String path,
    required String hostHeader,
    required bool tlsEnabled,
    required String sni,
    required String fingerprint,
    required String alpn,
    required bool insecure,
    String mode = '',
    Object? extra,
  }) {
    final transport = PanelProtocolHelpers.normalizeTransport(network);
    final effectiveSni = sni.isNotEmpty
        ? sni
        : (tlsEnabled && hostHeader.isNotEmpty ? hostHeader : '');
    final alpnList = _splitList(alpn);
    final cleanName = UriNodeMerger.cleanNodeName(name);
    return UriNodeMerger.buildSingleProtocolNode(
      name: cleanName.isEmpty ? '$host:$port' : cleanName,
      host: host,
      type: 'vmess',
      port: port,
      priority: vmessPriority,
      credentials: {
        'uuid': uuid,
        'alter_id': alterId,
        'security': security.isEmpty ? 'auto' : security,
        if (transport != null) 'transport': transport,
        if (transport != null && transport != 'grpc' && path.isNotEmpty)
          'path': path,
        if (transport == 'grpc' && path.isNotEmpty) 'service_name': path,
        if (hostHeader.isNotEmpty) 'host': hostHeader,
        if (mode.isNotEmpty) 'mode': mode,
        if (extra != null) 'extra': extra,
        'tls_enabled': tlsEnabled,
        if (effectiveSni.isNotEmpty) 'tls_sni': effectiveSni,
        if (alpnList.isNotEmpty) 'alpn': alpnList,
        if (fingerprint.isNotEmpty) 'utls_fingerprint': fingerprint,
        if (insecure) 'tls_insecure': true,
      },
    );
  }

  // ----------------------------------------------------------------- TUIC --

  /// `tuic://uuid:password@host:port?congestion_control=bbr&...#name`.
  static SubscriptionNode? parseTuic(String line) {
    final uri = Uri.tryParse(line);
    if (uri == null || uri.host.isEmpty) return null;
    final p = uri.queryParameters;
    final userInfo = uri.userInfo;
    final colon = userInfo.indexOf(':');
    if (colon <= 0) return null;
    final uuid = UriParseUtils.safeDecode(userInfo.substring(0, colon)).trim();
    final password = UriParseUtils.safeDecode(userInfo.substring(colon + 1));
    final host = UriParseUtils.normalizeHost(uri.host);
    final port = UriParseUtils.portOrFallback(uri, fallback: defaultTlsPort);
    if (port == null || uuid.isEmpty || password.isEmpty || host.isEmpty) {
      return null;
    }

    final congestion =
        (p['congestion_control'] ?? p['congestion-control'] ?? '').trim();
    final relay = (p['udp_relay_mode'] ?? p['udp-relay-mode'] ?? '').trim();
    final sni = (p['sni'] ?? p['peer'] ?? '').trim();
    final alpn = _splitList(p['alpn'] ?? '');
    final insecure = UriParseUtils.isTruthyFlag(p['allow_insecure']) ||
        UriParseUtils.isTruthyFlag(p['allowInsecure']) ||
        UriParseUtils.isTruthyFlag(p['insecure']);
    final zeroRtt = UriParseUtils.isTruthyFlag(p['zero_rtt_handshake']) ||
        UriParseUtils.isTruthyFlag(p['zero-rtt-handshake']);

    final name = UriNodeMerger.cleanNodeName(
      UriParseUtils.extractName(uri, fallback: '$host:$port'),
    );
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'tuic',
      port: port,
      priority: tuicPriority,
      credentials: {
        'uuid': uuid,
        'password': password,
        if (congestion.isNotEmpty) 'congestion_control': congestion,
        if (relay.isNotEmpty) 'udp_relay_mode': relay,
        if (sni.isNotEmpty) 'tls_sni': sni,
        if (alpn.isNotEmpty) 'alpn': alpn,
        if (insecure) 'tls_insecure': true,
        if (zeroRtt) 'zero_rtt_handshake': true,
      },
    );
  }

  /// `trojan://password@host:port?security=tls&sni=...&type=ws&path=...#name`.
  static SubscriptionNode? parseTrojan(String line) {
    final uri = Uri.tryParse(line);
    if (uri == null || uri.host.isEmpty) return null;
    final password = UriParseUtils.safeDecode(uri.userInfo);
    final host = UriParseUtils.normalizeHost(uri.host);
    final port = UriParseUtils.portOrFallback(uri, fallback: defaultTlsPort);
    if (port == null || password.isEmpty || host.isEmpty) return null;
    final p = uri.queryParameters;
    final transport = PanelProtocolHelpers.normalizeTransport(
      p['type'] ?? p['network'],
    );
    final sni = (p['sni'] ?? p['peer'] ?? p['serverName'] ?? '').trim();
    final alpn = _splitList(p['alpn'] ?? '');
    final fp = (p['fp'] ?? p['fingerprint'] ?? '').trim();
    final insecure = UriParseUtils.isTruthyFlag(p['allowInsecure']) ||
        UriParseUtils.isTruthyFlag(p['allow_insecure']) ||
        UriParseUtils.isTruthyFlag(p['insecure']);
    final fragment = UriParseUtils.isTruthyFlag(p['fragment']);
    final recordFragment = p['record_fragment'] != null
        ? UriParseUtils.isTruthyFlag(p['record_fragment'])
        : null;
    final credentials = <String, dynamic>{
      'password': password,
      if (sni.isNotEmpty) 'tls_sni': sni,
      if (alpn.isNotEmpty) 'alpn': alpn,
      if (fp.isNotEmpty) 'utls_fingerprint': fp,
      if (insecure) 'tls_insecure': true,
      if (fragment) 'tls_fragment': true,
      if (recordFragment != null) 'tls_record_fragment': recordFragment,
      if ((p['ech'] ?? p['ech_config'])?.trim() case final ech?
          when ech.isNotEmpty)
        'ech_config': ech.trim(),
      if (UriParseUtils.isTruthyFlag(p['mux'] ?? p['multiplex']))
        'multiplex': {'enabled': true},
    };
    PanelProtocolHelpers.applyTransportFields(
      credentials,
      transport: transport,
      path: p['path'],
      host: p['host'],
      serviceName: p['serviceName'] ?? p['service_name'],
      mode: p['mode'],
    );
    final name = UriNodeMerger.cleanNodeName(
      UriParseUtils.extractName(uri, fallback: '$host:$port'),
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

  // --------------------------------------------------- WireGuard / AWG 2/3 --

  /// `wireguard://` / `wg://` / `awg://` / `amneziawg://`.
  static SubscriptionNode? parseWireGuard(String line) =>
      UriWireGuardParser.parse(line);

  // ------------------------------------------------------------- ShadowTLS --

  /// Объявляет ли query Shadowsocks-ссылки ShadowTLS (плагин или `shadow-tls=`).
  ///
  /// Нужен, чтобы битую ShadowTLS-ссылку не превращать в нерабочий
  /// обычный Shadowsocks-узел.
  static bool declaresShadowTls(String rawQuery) {
    if (rawQuery.isEmpty) return false;
    final query = parseQuery(rawQuery);
    final pluginName = query['plugin']?.split(';').first.trim().toLowerCase();
    return pluginName == 'shadow-tls' ||
        pluginName == 'shadowtls' ||
        query.containsKey('shadow-tls');
  }

  /// Если Shadowsocks-ссылка несёт ShadowTLS (SIP003-плагин `shadow-tls` или
  /// Shadowrocket-параметр `shadow-tls=<base64 json>`), строит узел ShadowTLS.
  ///
  /// Returns: узел или `null`, если ShadowTLS в ссылке нет.
  static SubscriptionNode? shadowTlsFromShadowsocks({
    required String name,
    required String method,
    required String password,
    required String host,
    required int port,
    required String rawQuery,
  }) {
    if (rawQuery.isEmpty) return null;
    final query = parseQuery(rawQuery);
    final options = <String, String>{};

    final plugin = query['plugin'];
    if (plugin != null) {
      final parts = plugin.split(';');
      final pluginName = parts.first.trim().toLowerCase();
      if (pluginName != 'shadow-tls' && pluginName != 'shadowtls') return null;
      for (final part in parts.skip(1)) {
        final eq = part.indexOf('=');
        if (eq > 0) {
          options[part.substring(0, eq).trim().toLowerCase()] =
              part.substring(eq + 1).trim();
        }
      }
    } else if (query['shadow-tls'] != null) {
      final decoded = UriParseUtils.tryDecodeBase64Text(query['shadow-tls']!);
      if (decoded == null) return null;
      try {
        final json = jsonDecode(decoded);
        if (json is! Map) return null;
        json.forEach((key, value) {
          options['$key'.toLowerCase()] = '$value';
        });
      } catch (_) {
        return null;
      }
    } else {
      return null;
    }

    final tlsPassword = options['password'] ?? '';
    final version = int.tryParse(options['version'] ?? '') ?? 3;
    if (version < 1 || version > 3) return null;
    if (version >= 2 && tlsPassword.isEmpty) return null;

    final serverHost = UriParseUtils.normalizeHost(options['address'] ?? host);
    final serverPort = int.tryParse(options['port'] ?? '') ?? port;
    if (serverHost.isEmpty || !UriParseUtils.isValidPort(serverPort)) {
      return null;
    }
    final sni = (options['host'] ?? options['sni'] ?? '').trim();
    final fp = (options['fp'] ?? options['fingerprint'] ?? '').trim();
    final alpn = _splitList(options['alpn'] ?? '');

    return UriNodeMerger.buildSingleProtocolNode(
      name: name.isEmpty ? '$serverHost:$serverPort' : name,
      host: serverHost,
      type: 'shadowtls',
      port: serverPort,
      priority: shadowTlsPriority,
      credentials: {
        'method': method,
        'password': password,
        'shadowtls_password': tlsPassword,
        'shadowtls_version': version,
        if (sni.isNotEmpty) 'tls_sni': sni,
        if (fp.isNotEmpty) 'utls_fingerprint': fp,
        if (alpn.isNotEmpty) 'alpn': alpn,
      },
    );
  }

  // --------------------------------------------------------------- helpers --

  /// Разбирает query-строку без превращения `+` в пробел (Base64-значения).
  static Map<String, String> parseQuery(String query) {
    final result = <String, String>{};
    for (final pair in query.split('&')) {
      if (pair.isEmpty) continue;
      final eq = pair.indexOf('=');
      final key = (eq >= 0 ? pair.substring(0, eq) : pair).toLowerCase();
      final value = eq >= 0 ? pair.substring(eq + 1) : '';
      result[UriParseUtils.safeDecode(key)] = UriParseUtils.safeDecode(value);
    }
    return result;
  }

  static List<String> _splitList(String value) => [
        for (final item in value.split(','))
          if (item.trim().isNotEmpty) item.trim(),
      ];

  static Object? _tryDecodeExtraJson(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    try {
      final decoded = jsonDecode(trimmed);
      return decoded is Map ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static int? _asInt(Object? value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static bool _truthy(Object? value) {
    if (value is bool) return value;
    final v = '$value'.trim().toLowerCase();
    return v == 'true' || v == '1';
  }
}
