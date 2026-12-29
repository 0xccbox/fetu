/// Протокол узла подписки (элемент `nodes[].protocols[]`).
library;

import 'package:meta/meta.dart';

import '../../connection/models/node_channel.dart';
import '../../connection/models/server_node.dart';

/// Иммутабельный протокол узла из подписки.
///
/// Credentials хранятся как отображение, чтобы поддерживать новые
/// поля контракта без ломки парсера (обратная совместимость, AGENTS.md
/// правило 30: новые поля добавляются, старые не удаляются).
@immutable
class NodeProtocol {
  /// Создаёт протокол узла.
  const NodeProtocol({
    required this.type,
    required this.port,
    this.priority = 999,
    this.credentials = const <String, dynamic>{},
    this.obfuscation = const <String, dynamic>{},
    this.reality = const <String, dynamic>{},
    this.address,
  });

  /// Сырой тип протокола из контракта (`hysteria2`, `vless`, `naive`...).
  final String type;

  /// Порт сервера.
  final int port;

  /// Приоритет протокола (меньше = выше, failover-порядок).
  final int priority;

  /// Credentials: password / uuid / username / flow / transport / method.
  final Map<String, dynamic> credentials;

  /// Блок обфускации (`salamander`, `http2_padding`, `ja3_presets`...).
  final Map<String, dynamic> obfuscation;

  /// Блок Reality для VLESS (`public_key`, `short_id`, `server_name`).
  final Map<String, dynamic> reality;

  /// Отдельный домен/IP для этого канала, если он отличается от основного
  /// адреса узла (например, CDN-домен для XHTTP или отдельный поддомен).
  final String? address;

  /// Восстанавливает протокол из JSON.
  factory NodeProtocol.fromJson(Map<String, dynamic> json) => NodeProtocol(
        type: normalizeType(json['type'] as String? ?? ''),
        port: (json['port'] as num?)?.toInt() ?? 0,
        priority: (json['priority'] as num?)?.toInt() ?? 999,
        credentials: _asMap(json['credentials']) ??
            _extractCredentials(json) ??
            const <String, dynamic>{},
        obfuscation: _asMap(json['obfuscation']) ?? const <String, dynamic>{},
        reality: _asMap(json['reality']) ?? const <String, dynamic>{},
        address: _nonEmptyAddress(json['address']),
      );

  /// Приводит псевдоним типа протокола (`hy2`, `awg`, `ss`, `wg`) к каноническому.
  static String normalizeType(String raw) {
    final value = raw.trim().toLowerCase();
    return switch (value) {
      'hy2' => 'hysteria2',
      'awg' || 'amnezia-wg' => 'amneziawg',
      'wg' => 'wireguard',
      'ss' => 'shadowsocks',
      'naiveproxy' => 'naive',
      'any-tls' => 'anytls',
      'shadow-tls' => 'shadowtls',
      'tt' || 'trust-tunnel' => 'trusttunnel',
      'olc-rtc' => 'olcrtc',
      'storm-dns' || 'masterdns' => 'stormdns',
      _ => value,
    };
  }

  static String? _nonEmptyAddress(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Достаёт известные credential-поля из корня протокола
  /// (в контракте они лежат рядом с `type`/`port`).
  static Map<String, dynamic>? _extractCredentials(
    Map<String, dynamic> json,
  ) {
    const known = {
      'password',
      'uuid',
      'username',
      'flow',
      'encryption',
      'transport',
      'mode',
      'headers',
      'x_padding_bytes',
      'no_grpc_header',
      'xmux',
      'extra',
      'xhttp',
      'session_placement',
      'session_key',
      'seq_placement',
      'seq_key',
      'session_table',
      'session_length',
      'uplink_data_placement',
      'uplink_data_key',
      'uplink_chunk_size',
      'uplink_http_method',
      'x_padding_obfs_mode',
      'x_padding_key',
      'x_padding_header',
      'x_padding_placement',
      'x_padding_method',
      'sc_max_each_post_bytes',
      'sc_min_posts_interval_ms',
      'method',
      'plugin',
      'plugin_opts',
      'up_mbps',
      'down_mbps',
      'server_ports',
      'ports',
      'mport',
      'hop_interval',
      'tls_sni',
      'sni',
      'server_name',
      'tls_insecure',
      'insecure',
      'tls_fragment',
      'fragment',
      'fragment_fallback_delay',
      'tls_fragment_fallback_delay',
      'tls_record_fragment',
      'record_fragment',
      'utls_fingerprint',
      'fp',
      'alpn',
      'idle_session_check_interval',
      'idle_session_timeout',
      'min_idle_session',
      'insecure_concurrency',
      'quic',
      'quic_congestion_control',
      'quic-congestion-control',
      'udp_over_tcp',
      'udp-over-tcp',
      'uot',
      'udp_over_tcp_version',
      'udp-over-tcp-version',
      'uot_version',
      'extra_headers',
      'extra-headers',
      'path',
      'host',
      'service_name',
      'private_key',
      'client_private_key',
      'public_key',
      'peer_public_key',
      'server_public_key',
      'pre_shared_key',
      'local_address',
      'local_addresses',
      'listen_port',
      'udp_timeout',
      'workers',
      'mtu',
      'reserved',
      'persistent_keepalive_interval',
      'keepalive',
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
      'alter_id',
      'security',
      'tls_enabled',
      'congestion_control',
      'udp_relay_mode',
      'zero_rtt_handshake',
      'shadowtls_password',
      'shadowtls_version',
      'ech',
      'ech_config',
      'ech_config_path',
      'ech_query_server_name',
      'multiplex',
      'mux',
      'health_check',
      'network',
      'network_list',
      'profile',
      'vhttp',
      'ipv6',
      'uri',
      'keep_alive_period',
      'idle_timeout',
      'disable_sni',
      'anti_dpi',
      'upstream_protocol',
      'certificate',
      'certificate_path',
      'dns_upstreams',
      'provider',
      'room_id',
      'channel_id',
      'key',
      'udp',
      'crypto_key',
      'encryption_key',
      'dns_server',
      'dns_servers',
      'vp8_fps',
      'vp8_batch_size',
      'sei_fps',
      'sei_batch_size',
      'sei_fragment_size',
      'sei_ack_timeout_ms',
      'video_width',
      'video_height',
      'video_fps',
      'video_codec',
      'video_qr_size',
      'video_qr_recovery',
      'video_tile_module',
      'video_tile_rs',
      'direct_rules',
      'liveness_interval',
      'liveness_timeout',
      'liveness_failures',
      'max_session_duration',
      'debug',
      'engine_name',
      'engine_url',
      'engine_token',
      'token',
      'auth_token',
      'domains',
      'encryption_method',
      'data_encryption_method',
      'resolvers',
      'query_type',
      'startup_mode',
      'resolver_balancing_strategy',
      'mimo',
    };
    final extracted = <String, dynamic>{
      for (final key in known)
        if (json.containsKey(key)) key: json[key],
    };
    return extracted.isEmpty ? null : Map.unmodifiable(extracted);
  }

  static Map<String, dynamic>? _asMap(Object? value) {
    if (value is! Map) return null;
    try {
      return Map.unmodifiable(Map<String, dynamic>.from(value));
    } catch (_) {
      // Нестроковые ключи — битый блок, пропускаем.
      return null;
    }
  }

  /// Сериализует протокол в JSON.
  ///
  /// Credentials сохраняются отдельным объектом: так произвольные поля
  /// переживают перезапуск и не могут переопределить `type`/`port`/`priority`.
  Map<String, dynamic> toJson() => {
        'type': type,
        'port': port,
        'priority': priority,
        if (address != null && address!.isNotEmpty) 'address': address,
        if (credentials.isNotEmpty) 'credentials': credentials,
        if (obfuscation.isNotEmpty) 'obfuscation': obfuscation,
        if (reality.isNotEmpty) 'reality': reality,
      };

  /// Копия протокола с изменёнными полями.
  NodeProtocol copyWith({
    String? type,
    int? port,
    int? priority,
    Map<String, dynamic>? credentials,
    Map<String, dynamic>? obfuscation,
    Map<String, dynamic>? reality,
    String? address,
  }) =>
      NodeProtocol(
        type: type ?? this.type,
        port: port ?? this.port,
        priority: priority ?? this.priority,
        credentials: credentials ?? this.credentials,
        obfuscation: obfuscation ?? this.obfuscation,
        reality: reality ?? this.reality,
        address: address ?? this.address,
      );

  /// Есть ли у протокола блок Reality.
  bool get hasReality => reality.isNotEmpty;

  /// Поддерживает ли конкретный профиль TCP-транспорт (для TCP-зонда).
  bool get supportsTcp {
    final type = protocolType;
    return type?.supportsTcpForConfig(credentials) ?? false;
  }

  /// Работает ли конкретный профиль только через UDP (без TCP-fallback).
  bool get isUdpOnly {
    final type = protocolType;
    return type?.isUdpOnlyForConfig(credentials) ?? false;
  }

  /// Маппинг на [ProtocolType] приложения.
  ///
  /// `null` — тип пока не поддерживается клиентом.
  ProtocolType? get protocolType {
    final normalized = normalizeType(type);
    if (normalized == 'vless') {
      return hasReality ? ProtocolType.vlessReality : ProtocolType.vless;
    }
    return switch (normalized) {
      'hysteria2' => ProtocolType.hysteria2,
      'amneziawg' => ProtocolType.amneziaWg,
      'anytls' => ProtocolType.anytls,
      'naive' => ProtocolType.naive,
      'mieru' => ProtocolType.mieru,
      'shadowsocks' => ProtocolType.shadowsocks,
      'wireguard' => ProtocolType.wireguard,
      'tuic' => ProtocolType.tuic,
      'vmess' => ProtocolType.vmess,
      'shadowtls' => ProtocolType.shadowTls,
      'trojan' => ProtocolType.trojan,
      'trusttunnel' => ProtocolType.trusttunnel,
      'masque' => ProtocolType.masque,
      'olcrtc' => ProtocolType.olcrtc,
      'stormdns' => ProtocolType.stormdns,
      _ => null,
    };
  }

  /// Транспорт, который различает каналы одного протокола.
  ///
  /// Для VLESS/VMess отсутствующий транспорт означает обычный TCP; для
  /// остальных протоколов транспорт встроен в сам протокол и не дублируется
  /// в подписи канала.
  String? get channelTransport {
    final normalizedType = normalizeType(type);
    if (normalizedType == 'olcrtc') {
      final raw = credentials['transport'] ?? credentials['net_transport'];
      if (raw is! String) return null;
      final value = raw.trim().toLowerCase();
      return value.isEmpty ? null : value;
    }
    if (normalizedType != 'vless' && normalizedType != 'vmess') return null;
    final raw = credentials['transport'];
    if (raw is! String) return 'tcp';
    return NodeChannelKey.normalizeTransport(raw) ?? 'tcp';
  }

  /// Стабильный ключ канала (`vlessReality:xhttp`, `anytls`, ...).
  String? get channelKey {
    final protocol = protocolType;
    if (protocol == null) return null;
    return NodeChannelKey.of(protocol, channelTransport);
  }

  /// Дескриптор канала для UI и выбора пользователя.
  NodeChannel? get channel {
    final protocol = protocolType;
    final key = channelKey;
    if (protocol == null || key == null) return null;
    return NodeChannel(
      protocol: protocol,
      key: key,
      label: NodeChannelKey.label(protocol, channelTransport),
      transport: channelTransport,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NodeProtocol &&
      other.type == type &&
      other.port == port &&
      other.priority == priority &&
      other.address == address;

  @override
  int get hashCode => Object.hash(type, port, priority, address);

  @override
  String toString() => 'NodeProtocol($type:$port, p$priority)';
}
