/// Узел подписки (элемент `nodes[]` контракта v2).
library;

import 'package:meta/meta.dart';

import '../../../core/utils/protocol_value_normalizer.dart';
import '../../connection/models/server_node.dart';
import 'extra_protocol_config.dart';
import 'node_domain_entry.dart';
import 'node_entry.dart';
import 'node_protocol.dart';

/// Иммутабельный узел VPN из подписки.
@immutable
class SubscriptionNode {
  /// Создаёт узел подписки.
  const SubscriptionNode({
    required this.id,
    required this.name,
    required this.protocols,
    this.country,
    this.city,
    this.domains = const <NodeDomainEntry>[],
    this.entries = const <NodeEntry>[],
    this.badges = const <String>[],
    this.domainRotation = const <String, dynamic>{},
    this.loadPercent,
    this.weight,
    this.ipType,
  });

  /// Идентификатор узла (стабильный, для каскадов и привязок).
  final String id;

  /// Отображаемое имя.
  final String name;

  /// Код страны (`NL`, `DE`).
  final String? country;

  /// Город (для UI).
  final String? city;

  /// Адреса входа (домены + IP fallback).
  final List<NodeDomainEntry> domains;

  /// Входы узла (`nodes[].entries[]`): основной каскад, резервный, прямой.
  ///
  /// Пустой список — подписка не передаёт запасные входы, клиент работает
  /// как раньше (только `domains[]`). Переключение между входами не
  /// выполняется, пока провайдер не подтвердит одинаковый SNI на всех входах.
  final List<NodeEntry> entries;

  /// Протоколы узла (failover-цепочка).
  final List<NodeProtocol> protocols;

  /// Идентификаторы бейджей из `node_badges_catalog`.
  final List<String> badges;

  /// Настройки ротации доменов (сырой блок контракта).
  final Map<String, dynamic> domainRotation;

  /// Оценка текущей загрузки сервера (0..100%) от панели/бэкенда, если передана.
  final double? loadPercent;

  /// Вес узла в балансировке (опционально от провайдера, >0).
  final double? weight;

  /// Опциональный тип выходного IP от провайдера (`residential`, `isp`, `datacenter`).
  final String? ipType;

  /// Восстанавливает узел из JSON.
  factory SubscriptionNode.fromJson(Map<String, dynamic> json) {
    final metrics = json['metrics'] is Map
        ? json['metrics'] as Map
        : const <dynamic, dynamic>{};
    final rawLoad = json['load_percent'] ??
        json['load'] ??
        metrics['load_percent'] ??
        metrics['load'];
    final rawWeight = json['weight'] ?? metrics['weight'];
    return SubscriptionNode(
      id: (json['id'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      country: (json['country'] as String?)?.trim(),
      city: (json['city'] as String?)?.trim(),
      domains: List.unmodifiable([
        for (final entry in (json['domains'] as List? ?? const []))
          if (entry is Map<String, dynamic>) NodeDomainEntry.fromJson(entry),
      ]),
      entries: List.unmodifiable([
        for (final entry in (json['entries'] as List? ?? const []))
          if (NodeEntry.tryFromJson(entry) case final parsed?) parsed,
      ]),
      protocols: List.unmodifiable([
        for (final entry in (json['protocols'] as List? ?? const []))
          if (entry is Map<String, dynamic>) NodeProtocol.fromJson(entry),
      ]),
      badges: List.unmodifiable([
        for (final badge in (json['badges'] as List? ?? const []))
          if (badge is String) badge,
      ]),
      domainRotation: _safeMap(json['domain_rotation']),
      loadPercent: rawLoad is num ? rawLoad.toDouble().clamp(0.0, 100.0) : null,
      weight: rawWeight is num && rawWeight > 0 ? rawWeight.toDouble() : null,
      ipType: ProtocolValueNormalizer.nonEmptyString(
        json['ip_type'] ?? json['network_type'] ?? metrics['ip_type'],
      ),
    );
  }

  /// Сериализует узел в JSON (для отладки и диагностик).
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (country != null) 'country': country,
        if (city != null) 'city': city,
        'domains': [for (final d in domains) d.toJson()],
        if (entries.isNotEmpty)
          'entries': [for (final e in entries) e.toJson()],
        'protocols': [for (final p in protocols) p.toJson()],
        if (badges.isNotEmpty) 'badges': badges,
        if (domainRotation.isNotEmpty) 'domain_rotation': domainRotation,
        if (loadPercent != null) 'load_percent': loadPercent,
        if (weight != null) 'weight': weight,
        if (ipType != null) 'ip_type': ipType,
      };

  /// Лучший (приоритетный) адрес узла.
  ///
  /// Порядок: active → backup → fallback, внутри — по priority.
  String? get primaryAddress {
    if (domains.isEmpty) return null;
    return domains
        .reduce((a, b) => _domainRank(a) <= _domainRank(b) ? a : b)
        .address;
  }

  static int _domainRank(NodeDomainEntry entry) =>
      entry.status.index * 1000 + entry.priority;

  /// Типобезопасно извлекает map-блок (битые блоки → пустой map).
  static Map<String, dynamic> _safeMap(Object? value) {
    if (value is! Map) return const <String, dynamic>{};
    try {
      return Map.unmodifiable(Map<String, dynamic>.from(value));
    } catch (_) {
      return const <String, dynamic>{};
    }
  }

  /// Лучший поддерживаемый протокол (по приоритету).
  NodeProtocol? get bestProtocol {
    final supported = protocols.where((p) => p.protocolType != null).toList();
    if (supported.isEmpty) return null;
    supported.sort((a, b) => a.priority.compareTo(b.priority));
    return supported.first;
  }

  /// Уникальные протоколы узла, поддерживаемые клиентом.
  ///
  /// Порядок — по приоритету провайдера (failover-цепочка).
  List<ProtocolType> get supportedProtocolTypes {
    final seen = <ProtocolType>{};
    final supported = protocols.where((p) => p.protocolType != null).toList()
      ..sort((a, b) => a.priority.compareTo(b.priority));
    return List.unmodifiable([
      for (final protocol in supported)
        if (seen.add(protocol.protocolType!)) protocol.protocolType!,
    ]);
  }

  /// Конвертирует узел в [ServerNode] для подключения.
  ///
  /// [protocol] — протокол узла (по умолчанию приоритетный).
  ///
  /// Throws: [StateError] если у узла нет адреса или поддерживаемого
  /// протокола.
  ServerNode toServerNode({NodeProtocol? protocol}) {
    final address = primaryAddress;
    if (address == null || address.isEmpty) {
      throw StateError('Узел $id не имеет адреса');
    }
    final selected = protocol ?? bestProtocol;
    final type = selected?.protocolType;
    if (selected == null || type == null) {
      throw StateError(
        'Узел $id не имеет протокола, поддерживаемого клиентом',
      );
    }

    return ServerNode(
      id: id,
      name: name,
      countryCode: country ?? '??',
      address: address,
      protocol: type,
      config: buildProtocolConfig(selected),
    );
  }

  /// Возвращает все поддерживаемые протоколы узла в порядке приоритета failover.
  ///
  /// [preferred] — протокол, выбранный пользователем: он ставится первым,
  /// остальные сохраняют приоритет провайдера и остаются резервными целями.
  List<ServerNode> toProtocolCandidates({ProtocolType? preferred}) {
    final address = primaryAddress;
    if (address == null || address.isEmpty) return const <ServerNode>[];
    final supported = protocols.where((p) => p.protocolType != null).toList()
      ..sort((a, b) => a.priority.compareTo(b.priority));
    if (preferred != null) {
      final index = supported.indexWhere(
        (protocol) => protocol.protocolType == preferred,
      );
      if (index > 0) {
        supported.insert(0, supported.removeAt(index));
      }
    }
    return [
      for (final p in supported)
        ServerNode(
          id: id,
          name: name,
          countryCode: country ?? '??',
          address: address,
          protocol: p.protocolType!,
          config: buildProtocolConfig(p),
        ),
    ];
  }

  /// Собирает config-карту в формате [SingBoxConfigGenerator].
  static Map<String, dynamic> buildProtocolConfig(NodeProtocol protocol) {
    final c = protocol.credentials;
    final obfs = protocol.obfuscation;
    return switch (protocol.type) {
      'shadowsocks' => {
          'server_port': protocol.port,
          'method': c['method'] as String? ?? '2022-blake3-aes-256-gcm',
          'password': c['password'] as String? ?? '',
          if (c['plugin'] != null) 'plugin': c['plugin'],
          if (c['plugin_opts'] != null) 'plugin_opts': c['plugin_opts'],
        },
      'hysteria2' => () {
          final obfsPassword =
              ProtocolValueNormalizer.nonEmptyString(obfs['password']);
          final serverPorts = c['server_ports'] ?? c['ports'] ?? c['mport'];
          final hopInterval =
              ProtocolValueNormalizer.duration(c['hop_interval']);
          final sni = ProtocolValueNormalizer.nonEmptyString(
            c['tls_sni'] ?? c['sni'] ?? c['server_name'],
          );
          return <String, dynamic>{
            'port': protocol.port,
            'password':
                ProtocolValueNormalizer.nonEmptyString(c['password']) ?? '',
            if (c['up_mbps'] is int) 'up_mbps': c['up_mbps'],
            if (c['down_mbps'] is int) 'down_mbps': c['down_mbps'],
            if (serverPorts != null) 'server_ports': serverPorts,
            if (hopInterval != null) 'hop_interval': hopInterval,
            if (c['alpn'] case final alpn?) 'alpn': alpn,
            if (sni != null) 'tls_sni': sni,
            if (c['tls_insecure'] ?? c['insecure'] case final bool ins)
              'tls_insecure': ins,
            if ((obfs['type'] == 'salamander' || obfs['type'] == 'obfs') &&
                obfsPassword != null)
              'obfs': {
                'type': 'salamander',
                'password': obfsPassword,
              },
          };
        }(),
      'vless' => () {
          final rawTransport =
              ProtocolValueNormalizer.nonEmptyString(c['transport'])
                  ?.toLowerCase();
          final isRawTcp = rawTransport == null ||
              rawTransport == 'tcp' ||
              rawTransport == 'raw';
          final encryption =
              ProtocolValueNormalizer.nonEmptyString(c['encryption']);
          final hasEncryption =
              encryption != null && encryption.toLowerCase() != 'none';
          final explicitFp = ProtocolValueNormalizer.nonEmptyString(
            c['utls_fingerprint'] ?? c['fp'],
          );
          final fingerprint = explicitFp ??
              ((obfs['randomize_tls_fingerprint'] == true ||
                      protocol.reality.isNotEmpty)
                  ? 'chrome'
                  : null);
          final rawFlow = ProtocolValueNormalizer.nonEmptyString(c['flow']);
          final hasExplicitFlow = c.containsKey('flow');
          final effectiveFlow = hasExplicitFlow
              ? (rawFlow != null && rawFlow.toLowerCase() != 'none'
                  ? rawFlow
                  : '')
              : (protocol.reality.isNotEmpty && isRawTcp
                  ? 'xtls-rprx-vision'
                  : null);
          final sni = ProtocolValueNormalizer.nonEmptyString(
            protocol.reality['server_name'] ??
                c['tls_sni'] ??
                c['sni'] ??
                c['server_name'],
          );
          final fragmentDelay = ProtocolValueNormalizer.duration(
            c['fragment_fallback_delay'] ?? c['tls_fragment_fallback_delay'],
          );
          final recordFragment =
              c['tls_record_fragment'] ?? c['record_fragment'];
          return <String, dynamic>{
            'port': protocol.port,
            'uuid': ProtocolValueNormalizer.nonEmptyString(c['uuid']) ?? '',
            if (hasEncryption) 'encryption': encryption,
            if ((isRawTcp || hasEncryption) && effectiveFlow != null)
              'flow': effectiveFlow,
            if (!isRawTcp) 'transport': c['transport'],
            for (final key in ExtraProtocolConfig.transportExtraKeys)
              if (c[key] case final val?) key: val,
            if (protocol.reality.isNotEmpty) 'reality': protocol.reality,
            if (sni != null) 'tls_sni': sni,
            if (c['tls_insecure'] ?? c['insecure'] case final bool ins)
              'tls_insecure': ins,
            if (c['alpn'] case final alpn?) 'alpn': alpn,
            if (c['tls_fragment'] == true ||
                c['fragment'] == true ||
                (obfs['sni_fragmentation'] is Map &&
                    (obfs['sni_fragmentation'] as Map)['enabled'] == true))
              'tls_fragment': true,
            if (fragmentDelay != null) 'fragment_fallback_delay': fragmentDelay,
            if (recordFragment is bool) 'tls_record_fragment': recordFragment,
            if (fingerprint != null) 'utls_fingerprint': fingerprint,
          };
        }(),
      'anytls' || 'any-tls' => () {
          final explicitFp = ProtocolValueNormalizer.nonEmptyString(
            c['utls_fingerprint'] ?? c['fp'],
          );
          final fingerprint = explicitFp ??
              (obfs['randomize_tls_fingerprint'] == true ? 'chrome' : null);
          final sni = ProtocolValueNormalizer.nonEmptyString(
            c['tls_sni'] ?? c['sni'] ?? c['server_name'],
          );
          final checkInterval = ProtocolValueNormalizer.duration(
            c['idle_session_check_interval'],
          );
          final idleTimeout = ProtocolValueNormalizer.duration(
            c['idle_session_timeout'],
          );
          return <String, dynamic>{
            'port': protocol.port,
            'password':
                ProtocolValueNormalizer.nonEmptyString(c['password']) ?? '',
            if (sni != null) 'tls_sni': sni,
            if (c['tls_insecure'] ?? c['insecure'] case final bool ins)
              'tls_insecure': ins,
            if (c['alpn'] case final alpn?) 'alpn': alpn,
            if (fingerprint != null) 'utls_fingerprint': fingerprint,
            if (checkInterval != null)
              'idle_session_check_interval': checkInterval,
            if (idleTimeout != null) 'idle_session_timeout': idleTimeout,
            if (c['min_idle_session'] case final int minIdle)
              'min_idle_session': minIdle,
          };
        }(),
      'vmess' ||
      'tuic' ||
      'shadowtls' ||
      'shadow-tls' =>
        ExtraProtocolConfig.build(protocol),
      'amneziawg' || 'amnezia-wg' || 'wireguard' => {
          'port': protocol.port,
          if (c['private_key'] ?? c['client_private_key'] case final pk?)
            'private_key': pk,
          if (c['peer_public_key'] ?? c['server_public_key'] case final pub?)
            'peer_public_key': pub,
          if (c['pre_shared_key'] case final psk?) 'pre_shared_key': psk,
          if (c['local_address'] ?? c['local_addresses'] case final addr?)
            'local_address': addr,
          if (c['mtu'] case final mtu?) 'mtu': mtu,
          if (c['reserved'] case final res?) 'reserved': res,
          if (c['persistent_keepalive_interval'] ?? c['keepalive']
              case final keepalive?)
            'persistent_keepalive_interval': keepalive,
          for (final awgKey in const [
            'listen_port',
            'udp_timeout',
            'workers',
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
          ])
            if (c[awgKey] case final val?) awgKey: val,
        },
      _ => {
          'port': protocol.port,
          if (c['username'] != null) 'username': c['username'],
          if (c['password'] != null) 'password': c['password'],
          if (c['insecure_concurrency'] != null)
            'insecure_concurrency': c['insecure_concurrency'],
          if (c['quic'] != null) 'quic': c['quic'],
          if (c['quic_congestion_control'] != null)
            'quic_congestion_control': c['quic_congestion_control'],
          if (c['tls_sni'] ?? c['sni'] ?? c['server_name'] case final sni?)
            'tls_sni': sni,
          if (c['tls_insecure'] ?? c['insecure'] case final bool ins)
            'tls_insecure': ins,
          if (ProtocolValueNormalizer.nonEmptyString(
            c['utls_fingerprint'] ?? c['fp'],
          )
              case final fp?)
            'utls_fingerprint': fp,
          if (c['tls_fragment'] == true || c['fragment'] == true)
            'tls_fragment': true,
          if (ProtocolValueNormalizer.duration(
            c['fragment_fallback_delay'] ?? c['tls_fragment_fallback_delay'],
          )
              case final delay?)
            'fragment_fallback_delay': delay,
          if ((c['tls_record_fragment'] ?? c['record_fragment'])
              case final bool rf)
            'tls_record_fragment': rf,
        },
    };
  }

  @override
  bool operator ==(Object other) =>
      other is SubscriptionNode && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'SubscriptionNode($id, $name, ${protocols.length}p)';
}
