/// Парсер стандартных подписок (Base64 / построчный список URI).
///
/// Поддерживает ссылки `hysteria2://` (`hy2://`), `vless://`, `anytls://`,
/// `naive+https://` / `naive+quic://` (`naive://`), `ss://`, преобразуя их в
/// модель [Subscription] контракта приложения.
library;

import 'dart:convert';

import '../../../core/constants/subscription_constants.dart';
import '../../../core/utils/protocol_value_normalizer.dart';
import '../models/subscription.dart';
import '../models/subscription_node.dart';
import 'panel_protocol_helpers.dart';
import 'subscription_parser.dart' show SubscriptionParseException;
import 'uri_extra_protocol_parsers.dart';
import 'uri_masque_parser.dart';
import 'uri_node_merger.dart';
import 'uri_olcrtc_parser.dart';
import 'uri_parse_utils.dart';
import 'uri_stormdns_parser.dart';
import 'uri_subscription_metadata.dart';
import 'uri_trusttunnel_parser.dart';
import 'vpn_subscription_url.dart';

/// Разбирает стандартные URI-подписки (plain text или Base64).
class UriSubscriptionParser {
  const UriSubscriptionParser._();

  static const Set<String> _supportedSchemes = {
    'hysteria2',
    'hy2',
    'vless',
    'anytls',
    'naive+https',
    'naive+quic',
    'naive',
    'ss',
    'tt',
    'masque',
    'olcrtc',
    'stormdns',
    'masterdns',
    ...UriExtraProtocolParsers.schemes,
  };

  /// Пробует распарсить [raw] как список VPN-ссылок (или Base64 от него).
  ///
  /// Returns: [Subscription] если найден хотя бы один валидный узел;
  /// `null` если строка не является URI-подпиской.
  static Subscription? tryParse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final decodedText = _containsUriScheme(trimmed)
        ? trimmed
        : (UriParseUtils.tryDecodeBase64Text(trimmed) ?? trimmed);
    if (!_containsUriScheme(decodedText)) return null;

    final lines = decodedText
        .split(RegExp(r'\r?\n'))
        .map(VpnSubscriptionUrl.sanitizeUrl)
        .where((line) => line.isNotEmpty);
    final result = UriSubscriptionMetadata.processLines(
      lines,
      olcrtcSubscription: decodedText.toLowerCase().contains('olcrtc://'),
      parseLine: _parseLine,
    );
    final parsed = result.nodes;
    if (parsed.isEmpty) return null;

    // Слияние одинаковых серверов (id и host+имя) до сборки списка:
    // результат не зависит от порядка строк подписки.
    final realNodes = PanelProtocolHelpers.stripDummyInfoNodes(parsed);
    final nodes = UriNodeMerger.mergeByIdentity(realNodes);
    // Лимит считаем по итоговым узлам после слияния, иначе обрезка сырого
    // списка теряла бы протоколы одного сервера ещё до склейки (A30).
    if (nodes.length > SubscriptionConstants.maxNodesPerSubscription) {
      throw SubscriptionParseException(
        'Слишком много узлов (${nodes.length} > '
        '${SubscriptionConstants.maxNodesPerSubscription})',
      );
    }

    return Subscription(
      version: 2,
      name: result.name,
      nodes: List.unmodifiable(nodes),
    );
  }

  static bool _containsUriScheme(String value) {
    final lower = value.toLowerCase();
    return _supportedSchemes.any((scheme) => lower.contains('$scheme://'));
  }

  static SubscriptionNode? _parseLine(String line) {
    final lower = line.toLowerCase();
    if (lower.startsWith('hysteria2://') || lower.startsWith('hy2://')) {
      return _parseHysteria2(line);
    }
    if (lower.startsWith('vless://')) {
      return _parseVless(line);
    }
    if (lower.startsWith('anytls://')) {
      return _parseAnyTls(line);
    }
    if (lower.startsWith('naive+https://') ||
        lower.startsWith('naive+quic://') ||
        lower.startsWith('naive://')) {
      return _parseNaive(line);
    }
    if (lower.startsWith('ss://')) {
      return _parseShadowsocks(line);
    }
    if (lower.startsWith('tt://')) {
      return UriTrustTunnelParser.parse(line);
    }
    if (lower.startsWith('masque://')) {
      return UriMasqueParser.parse(line);
    }
    if (lower.startsWith('olcrtc://')) {
      return UriOlcRtcParser.parse(line);
    }
    if (lower.startsWith('stormdns://') || lower.startsWith('masterdns://')) {
      return UriStormDnsParser.parse(line);
    }
    return UriExtraProtocolParsers.parse(line);
  }

  static SubscriptionNode? _parseHysteria2(String line) {
    final uri = Uri.tryParse(line);
    if (uri == null || uri.host.isEmpty) return null;

    final params = uri.queryParameters;
    final port = UriParseUtils.portOrFallback(uri);
    final password = UriParseUtils.safeDecode(uri.userInfo);
    if (port == null || password.isEmpty) return null;
    final host = UriParseUtils.normalizeHost(uri.host);
    if (host.isEmpty) return null;

    final sni = params['sni'] ?? params['peer'];
    final insecure = UriParseUtils.isTruthyFlag(params['insecure']) ||
        UriParseUtils.isTruthyFlag(params['allowInsecure']);
    var obfsType = params['obfs']?.trim().toLowerCase();
    var obfsPassword = (params['obfs-password'] ?? '').trim();
    // Дефект провайдера: параметры склеены без `&` —
    // `obfs=salamanderobfs-password=SECRET` превращается в один параметр.
    // Восстанавливаем разбиение, чтобы obfs и пароль не терялись молча.
    if (obfsPassword.isEmpty && obfsType != null) {
      final glueIndex = obfsType.indexOf('obfs-password=');
      if (glueIndex > 0) {
        obfsPassword =
            obfsType.substring(glueIndex + 'obfs-password='.length).trim();
        obfsType = obfsType.substring(0, glueIndex).trim();
      }
    }
    final upMbps = int.tryParse(params['upmbps'] ?? params['up'] ?? '');
    final downMbps = int.tryParse(params['downmbps'] ?? params['down'] ?? '');
    final serverPorts = ProtocolValueNormalizer.serverPorts(
      params['mport'] ?? params['ports'] ?? params['server_ports'],
    );
    final hopInterval = ProtocolValueNormalizer.duration(
      params['hop_interval'] ?? params['hop'],
    );
    final alpn = ProtocolValueNormalizer.stringList(params['alpn']);

    final name = UriNodeMerger.cleanNodeName(
      UriParseUtils.extractName(uri, fallback: '$host:$port'),
    );
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'hysteria2',
      port: port,
      priority: 1,
      credentials: {
        'password': password,
        if (sni != null && sni.isNotEmpty) 'tls_sni': sni,
        if (insecure) 'tls_insecure': true,
        if (upMbps != null) 'up_mbps': upMbps,
        if (downMbps != null) 'down_mbps': downMbps,
        if (serverPorts.isNotEmpty) 'server_ports': serverPorts,
        if (hopInterval != null) 'hop_interval': hopInterval,
        if (alpn.isNotEmpty) 'alpn': alpn,
      },
      obfuscation: (obfsType == 'salamander' && obfsPassword.isNotEmpty)
          ? {'type': 'salamander', 'password': obfsPassword}
          : const <String, dynamic>{},
    );
  }

  static SubscriptionNode? _parseVless(String line) {
    final uri = Uri.tryParse(line);
    if (uri == null || uri.host.isEmpty) return null;

    final params = uri.queryParameters;
    final port = UriParseUtils.portOrFallback(uri);
    final uuid = UriParseUtils.safeDecode(uri.userInfo);
    if (port == null || uuid.isEmpty) return null;
    final host = UriParseUtils.normalizeHost(uri.host);
    if (host.isEmpty) return null;

    final security = (params['security'] ?? '').trim().toLowerCase();
    final sni = params['sni'];
    final pbk = params['pbk'];
    final sid = params['sid'];
    final fp = params['fp']?.trim();
    final rawFlow = params['flow']?.trim();
    final flowDisabled = rawFlow != null && rawFlow.toLowerCase() == 'none';
    final transport = PanelProtocolHelpers.normalizeTransport(params['type']);
    final encryption = params['encryption']?.trim();
    final hasEncryption = encryption != null &&
        encryption.isNotEmpty &&
        encryption.toLowerCase() != 'none';
    final path = params['path'];
    final hostHeader = params['host'];
    final serviceName = params['serviceName'];
    final mode = params['mode']?.trim();
    final extra = _tryDecodeExtra(params['extra']);
    final alpn = ProtocolValueNormalizer.stringList(params['alpn']);
    final fragment = UriParseUtils.isTruthyFlag(params['fragment']);
    final recordFragment = params['record_fragment'] != null
        ? UriParseUtils.isTruthyFlag(params['record_fragment'])
        : null;
    final fragmentDelay = ProtocolValueNormalizer.duration(
      params['fragment_fallback_delay'],
    );
    final keyShare = params['key_share']?.trim();
    final clientVersion = params['client_version']?.trim();
    final insecure = UriParseUtils.isTruthyFlag(params['insecure']) ||
        UriParseUtils.isTruthyFlag(params['allowInsecure']);
    final effectiveFp = (fp != null && fp.isNotEmpty)
        ? fp
        : (security == 'reality' ? 'chrome' : null);

    final name = UriNodeMerger.cleanNodeName(
      UriParseUtils.extractName(uri, fallback: '$host:$port'),
    );
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'vless',
      port: port,
      priority:
          (security == 'reality' && pbk != null && pbk.isNotEmpty) ? 3 : 5,
      credentials: {
        'uuid': uuid,
        if (hasEncryption) 'encryption': encryption,
        if ((transport == null || hasEncryption) && flowDisabled)
          'flow': ''
        else if ((transport == null || hasEncryption) &&
            rawFlow != null &&
            rawFlow.isNotEmpty)
          'flow': rawFlow,
        if (transport != null) 'transport': transport,
        if (path != null && path.isNotEmpty) 'path': path,
        if (hostHeader != null && hostHeader.isNotEmpty) 'host': hostHeader,
        if (serviceName != null && serviceName.isNotEmpty)
          'service_name': serviceName,
        if (mode != null && mode.isNotEmpty) 'mode': mode,
        if (extra != null) 'extra': extra,
        if (sni != null && sni.isNotEmpty) 'tls_sni': sni,
        if (alpn.isNotEmpty) 'alpn': alpn,
        if (effectiveFp != null) 'utls_fingerprint': effectiveFp,
        if (fragment) 'tls_fragment': true,
        if (fragmentDelay != null) 'fragment_fallback_delay': fragmentDelay,
        if (recordFragment != null) 'tls_record_fragment': recordFragment,
        if (insecure) 'tls_insecure': true,
      },
      reality: security == 'reality' && pbk != null && pbk.isNotEmpty
          ? {
              'public_key': pbk,
              if (sid != null && sid.isNotEmpty) 'short_id': sid,
              if (sni != null && sni.isNotEmpty) 'server_name': sni,
              if (keyShare != null && keyShare.isNotEmpty)
                'key_share': keyShare,
              if (clientVersion != null && clientVersion.isNotEmpty)
                'client_version': clientVersion,
            }
          : const <String, dynamic>{},
      obfuscation: (fp != null && fp.isNotEmpty) || fragment
          ? {
              if (fp != null && fp.isNotEmpty)
                'randomize_tls_fingerprint': true,
              if (fragment) 'sni_fragmentation': const {'enabled': true},
            }
          : const <String, dynamic>{},
    );
  }

  static SubscriptionNode? _parseAnyTls(String line) {
    final uri = Uri.tryParse(line);
    if (uri == null || uri.host.isEmpty) return null;

    final params = uri.queryParameters;
    final port = UriParseUtils.portOrFallback(uri);
    final password = UriParseUtils.safeDecode(uri.userInfo);
    if (port == null || password.isEmpty) return null;
    final host = UriParseUtils.normalizeHost(uri.host);
    if (host.isEmpty) return null;

    final sni = params['sni'] ?? params['peer'];
    final insecure = UriParseUtils.isTruthyFlag(params['insecure']) ||
        UriParseUtils.isTruthyFlag(params['allowInsecure']);
    final fp = params['fp']?.trim();
    final alpn = ProtocolValueNormalizer.stringList(params['alpn']);
    final checkInterval = ProtocolValueNormalizer.duration(
      params['idle_session_check_interval'],
    );
    final idleTimeout = ProtocolValueNormalizer.duration(
      params['idle_session_timeout'],
    );
    final minIdle = int.tryParse(params['min_idle_session'] ?? '');

    final name = UriNodeMerger.cleanNodeName(
      UriParseUtils.extractName(uri, fallback: '$host:$port'),
    );
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'anytls',
      port: port,
      priority: 2,
      credentials: {
        'password': password,
        if (sni != null && sni.isNotEmpty) 'tls_sni': sni,
        if (insecure) 'tls_insecure': true,
        if (fp != null && fp.isNotEmpty) 'utls_fingerprint': fp,
        if (alpn.isNotEmpty) 'alpn': alpn,
        if (checkInterval != null) 'idle_session_check_interval': checkInterval,
        if (idleTimeout != null) 'idle_session_timeout': idleTimeout,
        if (minIdle != null) 'min_idle_session': minIdle,
      },
    );
  }

  static SubscriptionNode? _parseNaive(String line) {
    final lower = line.toLowerCase();
    final quicByScheme = lower.startsWith('naive+quic://');
    final normalized = quicByScheme || lower.startsWith('naive+https://')
        ? 'https://${line.substring(line.indexOf('://') + 3)}'
        : line;
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty) return null;

    final params = uri.queryParameters;
    final port = UriParseUtils.portOrFallback(uri);
    if (port == null) return null;
    final rawUserInfo = uri.userInfo;
    final colonIdx = rawUserInfo.indexOf(':');
    final username = UriParseUtils.safeDecode(
      colonIdx >= 0 ? rawUserInfo.substring(0, colonIdx) : rawUserInfo,
    );
    final password = colonIdx >= 0
        ? UriParseUtils.safeDecode(rawUserInfo.substring(colonIdx + 1))
        : '';
    if (username.isEmpty) return null;
    final host = UriParseUtils.normalizeHost(uri.host);
    if (host.isEmpty) return null;

    final sni = params['sni'] ?? params['peer'] ?? params['server_name'];
    final insecure = UriParseUtils.isTruthyFlag(params['insecure']) ||
        UriParseUtils.isTruthyFlag(params['allowInsecure']);
    final fp = params['fp']?.trim();
    final quic = quicByScheme || UriParseUtils.isTruthyFlag(params['quic']);
    final congestion = ProtocolValueNormalizer.naiveQuicCongestionControl(
      params['quic_congestion_control'] ?? params['quic-congestion-control'],
    );
    final concurrency = int.tryParse(params['insecure_concurrency'] ?? '');
    final udpOverTcp = ProtocolValueNormalizer.naiveUdpOverTcp(
      params['udp_over_tcp'] ?? params['udp-over-tcp'] ?? params['uot'],
      version: params['uot_version'] ??
          params['udp_over_tcp_version'] ??
          params['udp-over-tcp-version'],
    );
    final extraHeaders = ProtocolValueNormalizer.httpHeaders(
      params['extra-headers'] ?? params['extra_headers'],
    );

    final name = UriNodeMerger.cleanNodeName(
      UriParseUtils.extractName(uri, fallback: '$host:$port'),
    );
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'naive',
      port: port,
      priority: 4,
      credentials: {
        'username': username,
        'password': password,
        if (sni != null && sni.isNotEmpty) 'tls_sni': sni,
        if (insecure) 'tls_insecure': true,
        if (fp != null && fp.isNotEmpty) 'utls_fingerprint': fp,
        if (quic) 'quic': true,
        if (quic && congestion != null) 'quic_congestion_control': congestion,
        if (concurrency != null && concurrency > 0)
          'insecure_concurrency': concurrency,
        if (udpOverTcp != null) 'udp_over_tcp': udpOverTcp,
        if (extraHeaders != null) 'extra_headers': extraHeaders,
      },
    );
  }

  static Object? _tryDecodeExtra(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    try {
      final decoded = jsonDecode(trimmed);
      return decoded is Map ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static SubscriptionNode? _parseShadowsocks(String line) {
    final hashIdx = line.indexOf('#');
    final rawFragment = hashIdx >= 0 ? line.substring(hashIdx + 1) : '';
    final withoutFragment = hashIdx >= 0 ? line.substring(0, hashIdx) : line;
    final body = withoutFragment.substring('ss://'.length);
    final queryIdx = body.indexOf('?');
    final mainPart = queryIdx >= 0 ? body.substring(0, queryIdx) : body;

    String? method;
    String? password;
    String? host;
    int? port;

    if (mainPart.contains('@')) {
      final atIdx = mainPart.lastIndexOf('@');
      final userPart = mainPart.substring(0, atIdx);
      final hostPort = mainPart.substring(atIdx + 1);
      final parsedHostPort = UriParseUtils.splitHostPort(hostPort);
      if (parsedHostPort == null) return null;
      host = parsedHostPort.$1;
      port = parsedHostPort.$2;

      final decodedUser = userPart.contains(':')
          ? UriParseUtils.safeDecode(userPart)
          : UriParseUtils.tryDecodeBase64Text(userPart);
      if (decodedUser == null || !decodedUser.contains(':')) return null;
      final colonIdx = decodedUser.indexOf(':');
      method = decodedUser.substring(0, colonIdx);
      password = decodedUser.substring(colonIdx + 1);
    } else {
      final decoded = UriParseUtils.tryDecodeBase64Text(mainPart);
      if (decoded == null || !decoded.contains('@')) return null;
      final atIdx = decoded.lastIndexOf('@');
      final userPart = decoded.substring(0, atIdx);
      final hostPort = decoded.substring(atIdx + 1);
      final parsedHostPort = UriParseUtils.splitHostPort(hostPort);
      if (parsedHostPort == null || !userPart.contains(':')) return null;
      host = parsedHostPort.$1;
      port = parsedHostPort.$2;
      final colonIdx = userPart.indexOf(':');
      method = userPart.substring(0, colonIdx);
      password = userPart.substring(colonIdx + 1);
    }

    if (method.isEmpty || password.isEmpty || host.isEmpty || port <= 0) {
      return null;
    }

    final name = UriNodeMerger.cleanNodeName(
      rawFragment.isNotEmpty
          ? UriParseUtils.safeDecode(rawFragment).trim()
          : '$host:$port',
    );
    final rawQuery = queryIdx >= 0 ? body.substring(queryIdx + 1) : '';
    final shadowTls = UriExtraProtocolParsers.shadowTlsFromShadowsocks(
      name: name,
      method: method,
      password: password,
      host: host,
      port: port,
      rawQuery: rawQuery,
    );
    if (shadowTls != null) return shadowTls;
    // Битый ShadowTLS нельзя подменять обычным Shadowsocks: он не заработает.
    if (UriExtraProtocolParsers.declaresShadowTls(rawQuery)) return null;
    return UriNodeMerger.buildSingleProtocolNode(
      name: name.isEmpty ? '$host:$port' : name,
      host: host,
      type: 'shadowsocks',
      port: port,
      priority: 5,
      credentials: {
        'method': method,
        'password': password,
      },
    );
  }
}
