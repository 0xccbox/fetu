/// Разбор outbound-протоколов TrustTunnel и MASQUE из JSON-подписок sing-box.
library;

import '../../../core/transports/olcrtc_config.dart';
import '../../../core/transports/stormdns_config.dart';
import '../../../core/transports/transport_module_runtime.dart';
import '../../../core/utils/protocol_value_normalizer.dart';
import '../models/subscription_node.dart';
import 'panel_protocol_helpers.dart';
import 'uri_node_merger.dart';

/// Преобразует outbound `trusttunnel`/`masque` в узел подписки.
abstract final class PanelExtraProtocolParser {
  const PanelExtraProtocolParser._();

  /// Строит узел из sing-box outbound `type: trusttunnel`.
  static SubscriptionNode? parseSingBoxTrustTunnel(
    Map<String, dynamic> out, {
    required String name,
    required String host,
    required int port,
    Map<String, dynamic>? tls,
  }) {
    final username = ProtocolValueNormalizer.nonEmptyString(out['username']);
    final password = ProtocolValueNormalizer.nonEmptyString(out['password']);
    if (username == null || password == null) return null;
    final tlsMap = tls ?? const <String, dynamic>{};
    final utls = PanelProtocolHelpers.asMap(tlsMap['utls']);
    final credentials = <String, dynamic>{
      'username': username,
      'password': password,
      if (ProtocolValueNormalizer.nonEmptyString(tlsMap['server_name'])
          case final sni?)
        'tls_sni': sni,
      if (tlsMap['insecure'] == true) 'tls_insecure': true,
      if (tlsMap['disable_sni'] == true) 'disable_sni': true,
      if (out['quic'] == true) 'quic': true,
      if (ProtocolValueNormalizer.nonEmptyString(
        out['quic_congestion_control'],
      )
          case final cc?)
        'quic_congestion_control': cc,
      if (out['health_check'] == true) 'health_check': true,
      if (out['idle_timeout'] != null) 'idle_timeout': out['idle_timeout'],
      if (out['network'] != null) 'network': out['network'],
      if (tlsMap['fragment'] == true) 'tls_fragment': true,
      if (tlsMap['fragment_fallback_delay'] != null)
        'fragment_fallback_delay': tlsMap['fragment_fallback_delay'],
      if (tlsMap['record_fragment'] is bool)
        'tls_record_fragment': tlsMap['record_fragment'],
      if (tlsMap['alpn'] != null) 'alpn': tlsMap['alpn'],
      if (tlsMap['ech'] != null) 'ech': tlsMap['ech'],
      if (tlsMap['certificate'] != null) 'certificate': tlsMap['certificate'],
      if (ProtocolValueNormalizer.nonEmptyString(tlsMap['certificate_path'])
          case final certPath?)
        'certificate_path': certPath,
      if (ProtocolValueNormalizer.nonEmptyString(utls?['fingerprint'])
          case final fp?)
        'utls_fingerprint': fp,
    };
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'trusttunnel',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('trusttunnel'),
      credentials: credentials,
    );
  }

  /// Строит узел из sing-box outbound `type: masque`.
  static SubscriptionNode? parseSingBoxMasque(
    Map<String, dynamic> out, {
    required String name,
    required String host,
    required int port,
    Map<String, dynamic>? tls,
  }) {
    final tlsMap = tls ?? const <String, dynamic>{};
    final credentials = <String, dynamic>{
      if (ProtocolValueNormalizer.nonEmptyString(out['profile'])
          case final profile?)
        'profile': profile,
      if (ProtocolValueNormalizer.nonEmptyString(out['vhttp'])
          case final vhttp?)
        'vhttp': vhttp,
      if (ProtocolValueNormalizer.nonEmptyString(out['private_key'])
          case final key?)
        'private_key': key,
      if (ProtocolValueNormalizer.nonEmptyString(out['public_key'])
          case final key?)
        'public_key': key,
      if (ProtocolValueNormalizer.nonEmptyString(out['ip']) case final ip?)
        'ip': ip,
      if (ProtocolValueNormalizer.nonEmptyString(out['ipv6']) case final ipv6?)
        'ipv6': ipv6,
      if (ProtocolValueNormalizer.nonEmptyString(out['uri']) case final uri?)
        'uri': uri,
      if (out['mtu'] is num) 'mtu': out['mtu'],
      if (out['idle_timeout'] != null) 'idle_timeout': out['idle_timeout'],
      if (out['keep_alive_period'] != null)
        'keep_alive_period': out['keep_alive_period'],
      if (out['network_list'] != null) 'network_list': out['network_list'],
      if (ProtocolValueNormalizer.nonEmptyString(tlsMap['server_name'])
          case final sni?)
        'tls_sni': sni,
      if (tlsMap['insecure'] == true) 'tls_insecure': true,
      if (tlsMap['disable_sni'] == true) 'disable_sni': true,
      if (tlsMap['fragment'] == true) 'tls_fragment': true,
      if (tlsMap['fragment_fallback_delay'] != null)
        'fragment_fallback_delay': tlsMap['fragment_fallback_delay'],
      if (tlsMap['record_fragment'] is bool)
        'tls_record_fragment': tlsMap['record_fragment'],
    };
    if (credentials['ip'] == null && credentials['ipv6'] == null) {
      return null;
    }
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: 'masque',
      port: port,
      priority: PanelProtocolHelpers.priorityForType('masque'),
      credentials: credentials,
    );
  }

  /// Строит узел внешнего модуля OlcRTC из плоской карты параметров.
  static SubscriptionNode? parseOlcRtc(
    Map<String, dynamic> source, {
    String? name,
  }) {
    final normalized = OlcRtcConfig.normalize(source);
    try {
      OlcRtcConfig.validate(normalized);
    } on TransportModuleException {
      return null;
    }
    final provider = normalized['provider'] as String;
    final roomId = (normalized['room_id'] as String).trim();
    final displayName = UriNodeMerger.cleanNodeName(
      (name ?? '').trim().isEmpty ? '$provider $roomId' : name!.trim(),
    );
    return UriNodeMerger.buildSingleProtocolNode(
      name: displayName,
      host: roomId,
      type: 'olcrtc',
      port: 0,
      priority: PanelProtocolHelpers.priorityForType('olcrtc'),
      credentials: normalized,
    );
  }

  /// Строит узел внешнего модуля StormDNS из плоской карты параметров.
  static SubscriptionNode? parseStormDns(
    Map<String, dynamic> source, {
    String? name,
  }) {
    final normalized = StormDnsConfig.normalize(source);
    try {
      StormDnsConfig.validate(
        normalized,
        fallbackDnsServers: const ['1.1.1.1'],
      );
    } on TransportModuleException {
      return null;
    }
    final domains = (normalized['domains'] as List).cast<String>();
    final host = domains.first;
    final displayName = UriNodeMerger.cleanNodeName(
      (name ?? '').trim().isEmpty ? host : name!.trim(),
    );
    return UriNodeMerger.buildSingleProtocolNode(
      name: displayName,
      host: host,
      type: 'stormdns',
      port: 0,
      priority: PanelProtocolHelpers.priorityForType('stormdns'),
      credentials: normalized,
    );
  }

  /// Строит узел модуля из sing-box/панельного outbound (`olcrtc`/`stormdns`).
  static SubscriptionNode? parseModuleOutbound(
    Map<String, dynamic> out,
    String rawType, {
    String? name,
  }) {
    if (rawType == 'olcrtc') {
      final source = <String, dynamic>{...out};
      final room = PanelProtocolHelpers.asMap(out['room']);
      if (room != null) {
        source['room_id'] ??= room['id'] ?? room['room'];
        source['channel_id'] ??= room['channel'];
      }
      final auth = PanelProtocolHelpers.asMap(out['auth']);
      if (auth != null) {
        source['provider'] ??= auth['provider'];
        source['token'] ??= auth['token'];
      }
      final crypto = PanelProtocolHelpers.asMap(out['crypto']);
      if (crypto != null) source['key'] ??= crypto['key'];
      final net = PanelProtocolHelpers.asMap(out['net']);
      if (net != null) {
        source['transport'] ??= net['transport'];
        source['dns_server'] ??= net['dns'];
      }
      final engine = PanelProtocolHelpers.asMap(out['engine']);
      if (engine != null) {
        source['engine_name'] ??= engine['name'];
        source['engine_url'] ??= engine['url'];
        source['engine_token'] ??= engine['token'];
      }
      final liveness = PanelProtocolHelpers.asMap(out['liveness']);
      if (liveness != null) {
        source['liveness_interval'] ??= liveness['interval'];
        source['liveness_timeout'] ??= liveness['timeout'];
        source['liveness_failures'] ??= liveness['failures'];
      }
      final lifecycle = PanelProtocolHelpers.asMap(out['lifecycle']);
      if (lifecycle != null) {
        source['max_session_duration'] ??= lifecycle['max_session_duration'];
      }
      for (final section in const [
        'auth',
        'room',
        'crypto',
        'net',
        'engine',
        'liveness',
        'lifecycle',
        'vp8',
        'sei',
        'video',
      ]) {
        if (source[section] is Map) source.remove(section);
      }
      return parseOlcRtc(source, name: name);
    }
    if (rawType == 'stormdns') {
      final source = <String, dynamic>{...out};
      source['domains'] ??= out['domain'];
      source['encryption_method'] ??= out['data_encryption_method'];
      source['key'] ??= out['encryption_key'];
      source['resolvers'] ??= out['dns_servers'];
      return parseStormDns(source, name: name);
    }
    return null;
  }
}
