/// Общий маппинг WireGuard / AmneziaWG для JSON- и YAML-парсеров панелей.
library;

import '../../../core/utils/protocol_value_normalizer.dart';
import '../models/subscription_node.dart';
import 'panel_protocol_helpers.dart';
import 'uri_node_merger.dart';

/// Преобразует конфиги WireGuard / AmneziaWG (sing-box, Xray, Clash) в [SubscriptionNode].
abstract final class PanelWireGuardMapper {
  const PanelWireGuardMapper._();

  static const List<String> _awgKeys = [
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
  ];

  /// Приводит локальный IPv4/IPv6-адрес к CIDR (`/32` или `/128`).
  static String withCidrPrefix(String address) {
    final trimmed = address.trim();
    if (trimmed.contains('/')) return trimmed;
    return trimmed.contains(':') ? '$trimmed/128' : '$trimmed/32';
  }

  /// Нормализует ключи `amnezia-wg-option` (kebab-case → snake_case).
  static Map<String, dynamic> normalizeAwgMap(Map<String, dynamic>? raw) {
    if (raw == null || raw.isEmpty) return const <String, dynamic>{};
    final result = <String, dynamic>{};
    raw.forEach((rawKey, value) {
      if (value == null) return;
      final snake = rawKey.trim().toLowerCase().replaceAll('-', '_');
      final key = snake == 'hpk' ? 'header_protection_key' : snake;
      result[key] = value;
    });
    return result;
  }

  /// Собирает [SubscriptionNode] для `wireguard` / `amneziawg` из sing-box.
  static SubscriptionNode? fromSingBoxEndpoint(Map<String, dynamic> ep) {
    final rawType =
        ProtocolValueNormalizer.nonEmptyString(ep['type'])?.toLowerCase();
    if (rawType != 'wireguard' && rawType != 'amneziawg') return null;
    final peers = ep['peers'];
    final peer = peers is List && peers.isNotEmpty
        ? PanelProtocolHelpers.asMap(peers.first)
        : null;
    final host = ProtocolValueNormalizer.nonEmptyString(
      peer?['address'] ?? ep['server'],
    );
    final port = PanelProtocolHelpers.validPort(
      peer?['port'] ?? ep['server_port'],
    );
    final privateKey =
        ProtocolValueNormalizer.nonEmptyString(ep['private_key']);
    final publicKey = ProtocolValueNormalizer.nonEmptyString(
      peer?['public_key'] ?? ep['peer_public_key'],
    );
    if (host == null ||
        port == null ||
        privateKey == null ||
        publicKey == null) {
      return null;
    }
    final isAwg =
        rawType == 'amneziawg' || PanelProtocolHelpers.hasAwgParams(ep);
    final name = UriNodeMerger.cleanNodeName(
      ProtocolValueNormalizer.nonEmptyString(ep['tag']) ?? '$host:$port',
    );
    return buildNode(
      extraSource: ep,
      type: isAwg ? 'amneziawg' : 'wireguard',
      name: name,
      host: host,
      port: port,
      privateKey: privateKey,
      publicKey: publicKey,
      psk: ProtocolValueNormalizer.nonEmptyString(
        peer?['pre_shared_key'] ?? ep['pre_shared_key'],
      ),
      rawAddresses: ProtocolValueNormalizer.stringList(
        ep['address'] ?? ep['local_address'],
      ),
      mtu: PanelProtocolHelpers.parseInt(ep['mtu']),
      reserved: peer?['reserved'] ?? ep['reserved'],
    );
  }

  /// Собирает [SubscriptionNode] из устаревшего sing-box outbound `wireguard`.
  static SubscriptionNode? fromSingBoxLegacyOutbound(
    Map<String, dynamic> out, {
    required String name,
    required String host,
    required int port,
  }) {
    final privateKey =
        ProtocolValueNormalizer.nonEmptyString(out['private_key']);
    final publicKey =
        ProtocolValueNormalizer.nonEmptyString(out['peer_public_key']);
    if (privateKey == null || publicKey == null) return null;
    final type =
        PanelProtocolHelpers.hasAwgParams(out) ? 'amneziawg' : 'wireguard';
    return buildNode(
      extraSource: out,
      type: type,
      name: name,
      host: host,
      port: port,
      privateKey: privateKey,
      publicKey: publicKey,
      psk: ProtocolValueNormalizer.nonEmptyString(out['pre_shared_key']),
      rawAddresses: ProtocolValueNormalizer.stringList(
        out['address'] ?? out['local_address'],
      ),
      mtu: PanelProtocolHelpers.parseInt(out['mtu']),
      reserved: out['reserved'],
    );
  }

  /// Собирает [SubscriptionNode] из Clash/Mihomo YAML `type: wireguard`.
  static SubscriptionNode? fromClashEntry(
    Map<String, dynamic> entry, {
    required String name,
    required String host,
    required int port,
  }) {
    final privateKey = ProtocolValueNormalizer.nonEmptyString(
      entry['private-key'],
    );
    final publicKey = ProtocolValueNormalizer.nonEmptyString(
      entry['public-key'],
    );
    if (privateKey == null || publicKey == null) return null;
    final awgOpts = normalizeAwgMap(
      PanelProtocolHelpers.asMap(entry['amnezia-wg-option']),
    );
    final isAwg = PanelProtocolHelpers.hasAwgParams(awgOpts);
    final addresses = [
      if (ProtocolValueNormalizer.nonEmptyString(entry['ip']) case final ip4?)
        withCidrPrefix(ip4),
      if (ProtocolValueNormalizer.nonEmptyString(entry['ipv6']) case final ip6?)
        withCidrPrefix(ip6),
    ];
    return buildNode(
      extraSource: awgOpts,
      type: isAwg ? 'amneziawg' : 'wireguard',
      name: name,
      host: host,
      port: port,
      privateKey: privateKey,
      publicKey: publicKey,
      psk: ProtocolValueNormalizer.nonEmptyString(entry['preshared-key']),
      rawAddresses: addresses,
      mtu: PanelProtocolHelpers.parseInt(entry['mtu']),
      reserved: entry['reserved'],
    );
  }

  /// Собирает итоговый [SubscriptionNode] WireGuard/AmneziaWG с нормализацией CIDR.
  static SubscriptionNode buildNode({
    required Map<String, dynamic> extraSource,
    required String type,
    required String name,
    required String host,
    required int port,
    required String privateKey,
    required String publicKey,
    String? psk,
    List<String> rawAddresses = const <String>[],
    int? mtu,
    Object? reserved,
  }) {
    final addresses = [
      for (final item in rawAddresses)
        if (item.trim().isNotEmpty) withCidrPrefix(item),
    ];
    final credentials = <String, dynamic>{
      'private_key': privateKey,
      'peer_public_key': publicKey,
      if (psk != null) 'pre_shared_key': psk,
      if (addresses.isNotEmpty) 'local_address': addresses,
      if (mtu != null && mtu > 0) 'mtu': mtu,
      if (reserved != null) 'reserved': reserved,
    };
    for (final key in _awgKeys) {
      if (extraSource[key] case final val?) credentials[key] = val;
    }
    return UriNodeMerger.buildSingleProtocolNode(
      name: name,
      host: host,
      type: type,
      port: port,
      priority: PanelProtocolHelpers.priorityForType(type),
      credentials: credentials,
    );
  }
}
