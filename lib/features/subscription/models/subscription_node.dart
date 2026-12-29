/// Узел подписки (элемент `nodes[]` контракта v2).
library;

import 'package:meta/meta.dart';

import '../../../core/utils/protocol_value_normalizer.dart';
import '../../connection/models/node_channel.dart';
import '../../connection/models/server_node.dart';
import 'entry_door_resolver.dart';
import 'node_domain_entry.dart';
import 'node_entry.dart';
import 'node_protocol.dart';
import 'subscription_protocol_config_builder.dart';

final Expando<List<NodeProtocol>> _sortedProtocolsCache =
    Expando<List<NodeProtocol>>('sortedProtocols');
final Expando<List<NodeChannel>> _channelsCache =
    Expando<List<NodeChannel>>('channels');
final Expando<List<ProtocolType>> _protocolTypesCache =
    Expando<List<ProtocolType>>('protocolTypes');
final Expando<_AddressCache> _addressCache =
    Expando<_AddressCache>('primaryAddress');
final Expando<bool> _insecureTlsCache = Expando<bool>('usesInsecureTls');

class _AddressCache {
  const _AddressCache(this.value);

  final String? value;
}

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
      weight: rawWeight is num && rawWeight.isFinite && rawWeight > 0
          ? rawWeight.toDouble()
          : null,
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

  /// Есть ли у узла канал с ослабленной проверкой TLS-сертификата.
  bool get usesInsecureTls {
    final cached = _insecureTlsCache[this];
    if (cached != null) return cached;
    final value = protocols.any(
      (protocol) => ServerNode.hasInsecureTlsFlag(
        protocol.credentials,
        protocol.protocolType,
      ),
    );
    _insecureTlsCache[this] = value;
    return value;
  }

  /// Лучший (приоритетный) адрес узла.
  String? get primaryAddress {
    final cached = _addressCache[this];
    if (cached != null) return cached.value;
    final String? value;
    if (domains.isNotEmpty) {
      value = domains
          .reduce((a, b) => _domainRank(a) <= _domainRank(b) ? a : b)
          .address;
    } else {
      String? host;
      for (final protocol in protocols) {
        final candidate = protocol.address?.trim();
        if (candidate != null && candidate.isNotEmpty) {
          host = candidate;
          break;
        }
      }
      value = host;
    }
    _addressCache[this] = _AddressCache(value);
    return value;
  }

  static int _domainRank(NodeDomainEntry entry) =>
      entry.status.index * 1000 + entry.priority;

  /// Принадлежит ли [address] узлу (основной хост, зеркала, двери или хост канала).
  bool ownsAddress(String address) {
    final normalized = _normalizeHost(address);
    if (normalized.isEmpty) return false;
    for (final domain in domains) {
      if (_normalizeHost(domain.address) == normalized) return true;
    }
    for (final entry in entries) {
      if (_normalizeHost(entry.address) == normalized) return true;
    }
    for (final protocol in protocols) {
      final host = protocol.address;
      if (host != null && _normalizeHost(host) == normalized) return true;
    }
    return false;
  }

  static String _normalizeHost(String raw) => raw.trim().toLowerCase();

  /// Типобезопасно извлекает map-блок (битые блоки → пустой map).
  static Map<String, dynamic> _safeMap(Object? value) {
    if (value is! Map) return const <String, dynamic>{};
    try {
      return Map.unmodifiable(Map<String, dynamic>.from(value));
    } catch (_) {
      return const <String, dynamic>{};
    }
  }

  List<NodeProtocol> get _sortedProtocols {
    final cached = _sortedProtocolsCache[this];
    if (cached != null) return cached;
    final sorted = protocols
        .where((p) => p.protocolType?.coreSupported == true)
        .toList()
      ..sort(_compareByPriority);
    final result = List<NodeProtocol>.unmodifiable(sorted);
    _sortedProtocolsCache[this] = result;
    return result;
  }

  /// Лучший поддерживаемый протокол (по приоритету).
  NodeProtocol? get bestProtocol {
    final sorted = _sortedProtocols;
    return sorted.isEmpty ? null : sorted.first;
  }

  /// Порядок каналов: приоритет провайдера, затем стабильный ключ канала.
  static int _compareByPriority(NodeProtocol a, NodeProtocol b) {
    final byPriority = a.priority.compareTo(b.priority);
    if (byPriority != 0) return byPriority;
    return (a.channelKey ?? a.type).compareTo(b.channelKey ?? b.type);
  }

  /// Все каналы узла, поддерживаемые клиентом.
  List<NodeChannel> get channels {
    final cached = _channelsCache[this];
    if (cached != null) return cached;
    final seen = <String>{};
    final result = List<NodeChannel>.unmodifiable([
      for (final protocol in _sortedProtocols)
        if (protocol.channel case final channel?)
          if (seen.add(channel.key)) channel,
    ]);
    _channelsCache[this] = result;
    return result;
  }

  /// Канал по стабильному ключу; null, если такого канала нет.
  NodeChannel? channelForKey(String? key) {
    final wanted = key?.trim();
    if (wanted == null || wanted.isEmpty) return null;
    for (final channel in channels) {
      if (channel.key == wanted) return channel;
    }
    return null;
  }

  /// Первый канал указанного протокола (legacy-выбор по типу).
  NodeChannel? firstChannelOf(ProtocolType type) {
    for (final channel in channels) {
      if (channel.protocol == type) return channel;
    }
    return null;
  }

  /// Разрешает сохранённое предпочтение [key] в канал узла.
  NodeChannel? resolveChannelPreference(String? key) {
    final exact = channelForKey(key);
    if (exact != null) return exact;
    final trimmed = key?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final protocol = NodeChannelKey.protocolOf(trimmed);
    return protocol == null ? null : firstChannelOf(protocol);
  }

  /// Уникальные протоколы узла, поддерживаемые клиентом.
  List<ProtocolType> get supportedProtocolTypes {
    final cached = _protocolTypesCache[this];
    if (cached != null) return cached;
    final seen = <ProtocolType>{};
    final result = List<ProtocolType>.unmodifiable([
      for (final channel in channels)
        if (seen.add(channel.protocol)) channel.protocol,
    ]);
    _protocolTypesCache[this] = result;
    return result;
  }

  /// Конвертирует узел в [ServerNode] для подключения.
  ServerNode toServerNode({
    NodeProtocol? protocol,
    String? channelKey,
    String? preferredEntryId,
  }) {
    final fallbackAddress = primaryAddress;
    final selected = _resolveProtocol(
          protocol: protocol,
          channelKey: channelKey,
        ) ??
        bestProtocol;
    final type = selected?.protocolType;
    if (selected == null || type == null) {
      throw StateError(
        'Узел $id не имеет протокола, поддерживаемого клиентом',
      );
    }
    if (EntryDoorResolver.featureEnabled && entries.isNotEmpty) {
      final candidates = toProtocolCandidates(
        preferred: type,
        preferredChannelKey: selected.channelKey,
        preferredEntryId: preferredEntryId,
      );
      if (candidates.isNotEmpty) return candidates.first;
    }
    final targetAddress = _nonEmptyAddress(selected.address) ?? fallbackAddress;
    if (targetAddress == null || targetAddress.isEmpty) {
      throw StateError('Узел $id не имеет адреса');
    }

    return ServerNode(
      id: id,
      name: name,
      countryCode: country ?? '??',
      address: targetAddress,
      protocol: type,
      config: buildProtocolConfig(selected),
      channelKey: selected.channelKey,
    );
  }

  /// Возвращает все поддерживаемые каналы узла в порядке приоритета failover.
  List<ServerNode> toProtocolCandidates({
    ProtocolType? preferred,
    String? preferredChannelKey,
    String? preferredEntryId,
  }) {
    final fallbackAddress = primaryAddress;
    final supported = List<NodeProtocol>.of(_sortedProtocols);
    final wantedKey = preferredChannelKey?.trim();
    var index = wantedKey == null || wantedKey.isEmpty
        ? -1
        : supported.indexWhere((protocol) => protocol.channelKey == wantedKey);
    if (index < 0 && preferred != null) {
      index = supported.indexWhere(
        (protocol) => protocol.protocolType == preferred,
      );
    }
    if (index > 0) {
      supported.insert(0, supported.removeAt(index));
    }
    final result = <ServerNode>[];
    final doors = EntryDoorResolver.featureEnabled
        ? EntryDoorResolver.orderedStartingWith(entries, preferredEntryId)
        : const <NodeEntry>[];
    if (doors.isNotEmpty) {
      for (final door in doors) {
        for (final p in supported) {
          final type = p.protocolType;
          if (type == null) continue;
          final isModule = type.isModuleTransport;
          final port = isModule ? 0 : (door.portFor(p.type) ?? p.port);
          if (!isModule && (port < 1 || port > 65535)) continue;
          result.add(
            ServerNode(
              id: id,
              name: name,
              countryCode: country ?? '??',
              address: _nonEmptyAddress(p.address) ?? door.address,
              protocol: type,
              config: _entryProtocolConfig(p, port, door.status),
              channelKey: p.channelKey,
              entryId: door.id.trim().isEmpty ? door.address : door.id,
            ),
          );
        }
      }
      if (result.isNotEmpty) return result;
    }
    final domains = _orderedDomainAddresses(preferredEntryId);
    for (final p in supported) {
      final explicit = _nonEmptyAddress(p.address);
      final addresses = explicit != null
          ? <String>[explicit]
          : (domains.isNotEmpty
              ? domains
              : [if (fallbackAddress != null) fallbackAddress]);
      for (final targetAddress in addresses) {
        if (targetAddress.isEmpty) continue;
        result.add(
          ServerNode(
            id: id,
            name: name,
            countryCode: country ?? '??',
            address: targetAddress,
            protocol: p.protocolType!,
            config: buildProtocolConfig(p),
            channelKey: p.channelKey,
            entryId: addresses.length > 1 ? targetAddress : null,
          ),
        );
      }
    }
    return result;
  }

  /// Все адреса узла как failover; текущий рабочий адрес (`preferredEntryId`)
  /// ставится первым, чтобы «Авто» и смена канала не возвращались на сбойный.
  List<String> _orderedDomainAddresses(String? preferredEntryId) {
    final ordered = List<NodeDomainEntry>.of(domains)
      ..sort((a, b) => _domainRank(a).compareTo(_domainRank(b)));
    final seen = <String>{};
    final result = <String>[];
    final preferred = preferredEntryId?.trim().toLowerCase() ?? '';
    for (final entry in ordered) {
      final address = entry.address.trim();
      if (address.isNotEmpty && seen.add(address)) result.add(address);
    }
    if (preferred.isNotEmpty) {
      final index =
          result.indexWhere((address) => address.toLowerCase() == preferred);
      if (index > 0) result.insert(0, result.removeAt(index));
    }
    return result;
  }

  /// Конфиг протокола для конкретной двери.
  static Map<String, dynamic> _entryProtocolConfig(
    NodeProtocol protocol,
    int port,
    NodeEntryStatus status,
  ) {
    final config = Map<String, dynamic>.from(
      buildProtocolConfig(protocol.copyWith(port: port)),
    );
    if (status != NodeEntryStatus.active) {
      config
        ..remove('server_ports')
        ..remove('ports')
        ..remove('mport')
        ..remove('hop_interval');
    }
    return config;
  }

  static String? _nonEmptyAddress(String? raw) {
    final trimmed = raw?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  /// Находит точный протокол по ключу канала либо по типу.
  /// Возвращает только `coreSupported`: устаревший сохранённый ключ `mieru`
  /// не должен уводить подключение на канал, который ядро не собирает.
  NodeProtocol? _resolveProtocol({
    NodeProtocol? protocol,
    String? channelKey,
  }) {
    final wanted = channelKey?.trim();
    if (wanted != null && wanted.isNotEmpty) {
      for (final candidate in _sortedProtocols) {
        if (candidate.channelKey == wanted) return candidate;
      }
    }
    if (protocol?.protocolType?.coreSupported != true) return null;
    return protocol;
  }

  /// Собирает config-карту в формате [SingBoxConfigGenerator].
  static Map<String, dynamic> buildProtocolConfig(NodeProtocol protocol) =>
      SubscriptionProtocolConfigBuilder.build(protocol);

  @override
  bool operator ==(Object other) =>
      other is SubscriptionNode && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'SubscriptionNode($id, $name, ${protocols.length}p)';
}
