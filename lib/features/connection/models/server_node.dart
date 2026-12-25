/// Узел VPN-сервера с поддержкой нескольких протоколов.
///
/// Представляет один физический сервер, который может поддерживать
/// несколько протоколов (Shadowsocks, Hysteria2, VLESS, etc).
library;

import 'package:meta/meta.dart';

/// Тип протокола VPN с поддержкой failover.
///
/// Порядок приоритета для failover:
/// 1. Hysteria2 (UDP, приоритет 1)
/// 2. AmneziaWG (UDP, приоритет 2)
/// 3. VLESS Reality (TCP, приоритет 3)
/// 4. AnyTLS (TCP, приоритет 4)
/// 5. Naive (TCP, приоритет 5)
/// 6. Mieru (TCP, приоритет 6)
/// 7. Shadowsocks (TCP, приоритет 7, fallback)
/// 8. WireGuard / VLESS (общие), затем TUIC (UDP), VMess и ShadowTLS (TCP) —
/// совместимость с подписками сторонних сервисов.
enum ProtocolType {
  hysteria2(priority: 1, isUdp: true),
  amneziaWg(priority: 2, isUdp: true, isEndpoint: true),
  vlessReality(priority: 3, isUdp: false),
  anytls(priority: 4, isUdp: false),
  naive(priority: 5, isUdp: false),
  mieru(
    priority: 6,
    isUdp: false,
    coreSupported: false,
    unsupportedReason: 'Mieru is not supported by the sing-box-lx core',
  ),
  shadowsocks(priority: 7, isUdp: false),
  wireguard(priority: 8, isUdp: true, isEndpoint: true),
  vless(priority: 9, isUdp: false),
  tuic(priority: 10, isUdp: true),
  vmess(priority: 11, isUdp: false),
  shadowTls(priority: 12, isUdp: false),
  trojan(priority: 13, isUdp: false);

  const ProtocolType({
    required this.priority,
    required this.isUdp,
    this.coreSupported = true,
    this.isEndpoint = false,
    this.unsupportedReason,
  });

  /// Приоритет протокола (меньше = выше приоритет)
  final int priority;

  /// Является ли протокол UDP-based
  final bool isUdp;

  /// Умеет ли закреплённое ядро `sing-box-lx` собирать этот outbound/endpoint.
  ///
  /// Протокол может оставаться в enum ради обратной совместимости парсинга
  /// и UI, но не попадать в активную failover-цепочку, если генератор его
  /// не поддерживает.
  final bool coreSupported;

  /// Настраивается ли протокол как endpoint (`endpoints[]`), а не outbound.
  final bool isEndpoint;

  /// Причина, по которой [coreSupported] равен `false` (для диагностики).
  final String? unsupportedReason;

  /// Является ли протокол TCP-based
  bool get isTcp => !isUdp;

  /// Следующий протокол в цепочке failover
  ProtocolType? get nextProtocol {
    final sorted = ProtocolType.values.toList()
      ..sort((a, b) => a.priority.compareTo(b.priority));
    final currentIndex = sorted.indexOf(this);
    if (currentIndex == -1) return null;
    for (var i = currentIndex + 1; i < sorted.length; i++) {
      if (sorted[i].coreSupported) return sorted[i];
    }
    return null;
  }

  /// Получить все TCP fallback протоколы, поддерживаемые ядром
  static List<ProtocolType> get tcpFallbacks =>
      ProtocolType.values.where((p) => p.isTcp && p.coreSupported).toList()
        ..sort((a, b) => a.priority.compareTo(b.priority));

  /// Получить все UDP протоколы
  static List<ProtocolType> get udpProtocols =>
      ProtocolType.values.where((p) => p.isUdp).toList()
        ..sort((a, b) => a.priority.compareTo(b.priority));

  /// Человекочитаемое имя протокола для UI
  String get displayName {
    switch (this) {
      case ProtocolType.hysteria2:
        return 'Hysteria 2';
      case ProtocolType.amneziaWg:
        return 'AmneziaWG';
      case ProtocolType.vlessReality:
        return 'VLESS Reality';
      case ProtocolType.anytls:
        return 'AnyTLS';
      case ProtocolType.naive:
        return 'NaiveProxy';
      case ProtocolType.mieru:
        return 'Mieru';
      case ProtocolType.shadowsocks:
        return 'Shadowsocks';
      case ProtocolType.wireguard:
        return 'WireGuard';
      case ProtocolType.vless:
        return 'VLESS';
      case ProtocolType.tuic:
        return 'TUIC';
      case ProtocolType.vmess:
        return 'VMess';
      case ProtocolType.shadowTls:
        return 'ShadowTLS';
      case ProtocolType.trojan:
        return 'Trojan';
    }
  }
}

/// Короткие метки протоколов для интерфейса: чипы уведомления,
/// строка «Протоколы» в «О приложении».
extension ProtocolShortLabel on ProtocolType {
  String get shortLabel => switch (this) {
        ProtocolType.hysteria2 => 'HY2',
        ProtocolType.amneziaWg => 'AWG',
        ProtocolType.vlessReality => 'Reality',
        ProtocolType.anytls => 'AnyTLS',
        ProtocolType.naive => 'Naive',
        ProtocolType.mieru => 'Mieru',
        ProtocolType.shadowsocks => 'SS',
        ProtocolType.wireguard => 'WG',
        ProtocolType.vless => 'VLESS',
        ProtocolType.tuic => 'TUIC',
        ProtocolType.vmess => 'VMess',
        ProtocolType.shadowTls => 'STLS',
        ProtocolType.trojan => 'Trojan',
      };
}

/// Базовая модель узла сервера.
@immutable
class ServerNode {
  final String id;
  final String name;
  final String countryCode;
  final String address;
  final ProtocolType protocol;
  final Map<String, dynamic> config;

  /// Стабильный ключ канала (протокол + транспорт).
  ///
  /// `null` у старых сохранённых сессий и узлов без явного канала: тогда
  /// идентичность канала совпадает с [protocol].
  final String? channelKey;

  /// Идентификатор входной двери узла (`nodes[].entries[].id`).
  ///
  /// `null` — узел без дверей или старая сохранённая сессия: идентичность
  /// кандидата совпадает с каналом.
  final String? entryId;

  const ServerNode({
    required this.id,
    required this.name,
    required this.countryCode,
    required this.address,
    required this.protocol,
    required this.config,
    this.channelKey,
    this.entryId,
  });

  /// Ослаблена ли проверка TLS-сертификата для этого узла.
  bool get usesInsecureTls => hasInsecureTlsFlag(config, protocol);

  /// Проверяет `tls_insecure`/`insecure` в конфиге протокола.
  ///
  /// NaiveProxy управляет TLS через Cronet и не принимает `insecure: true`,
  /// поэтому для него флаг не считается активным.
  static bool hasInsecureTlsFlag(
    Map<String, dynamic> config, [
    ProtocolType? protocol,
  ]) {
    if (protocol == ProtocolType.naive) return false;
    final raw = config['tls_insecure'] ?? config['insecure'];
    if (raw == true || raw == 1) return true;
    if (raw is String) {
      final value = raw.trim().toLowerCase();
      return value == 'true' || value == '1';
    }
    return false;
  }

  /// Ключ канала с обратной совместимостью: без явного ключа — имя протокола.
  String get effectiveChannelKey {
    final key = channelKey?.trim();
    return key == null || key.isEmpty ? protocol.name : key;
  }

  /// Идентичность кандидата: канал + конкретная дверь.
  ///
  /// По ней failover отличает двери одного узла с одинаковым протоколом.
  String get candidateKey {
    final door = entryId?.trim() ?? '';
    return door.isEmpty
        ? effectiveChannelKey
        : '$effectiveChannelKey@${door.toLowerCase()}';
  }

  /// Совпадает ли [key] с каналом или конкретной дверью этого кандидата.
  bool matchesSwitchKey(String key) =>
      key == effectiveChannelKey || key == candidateKey;

  /// Нормализованный транспорт из ключа канала (`tcp`, `xhttp`, ...).
  String? get channelTransport {
    final key = effectiveChannelKey;
    final index = key.indexOf(':');
    if (index < 0 || index == key.length - 1) return null;
    return normalizeChannelTransport(key.substring(index + 1));
  }

  static const Map<String, String> _channelTransportAliases = {
    'raw': 'tcp',
    'tcp': 'tcp',
    'splithttp': 'xhttp',
    'split-http': 'xhttp',
    'websocket': 'ws',
    'http-upgrade': 'httpupgrade',
    'h2': 'http',
    'gun': 'grpc',
    'mkcp': 'kcp',
  };

  /// Единая нормализация транспорта из URI, контракта v2 и ключей каналов.
  ///
  /// Возвращает `null` для пустых значений и `none`; псевдонимы приводятся
  /// к каноническим именам ядра `sing-box-lx`.
  static String? normalizeChannelTransport(String? raw) {
    final value = raw?.trim().toLowerCase();
    if (value == null || value.isEmpty || value == 'none') return null;
    return _channelTransportAliases[value] ?? value;
  }

  factory ServerNode.fromJson(Map<String, dynamic> json) {
    return ServerNode(
      id: json['id'] as String,
      name: json['name'] as String,
      countryCode: json['country_code'] as String,
      address: json['address'] as String,
      protocol: ProtocolType.values.firstWhere(
        (p) => p.name == json['protocol'],
        orElse: () => ProtocolType.shadowsocks,
      ),
      config: json['config'] as Map<String, dynamic>,
      channelKey: json['channel_key'] as String?,
      entryId: (json['entry_id'] as String?)?.trim(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'country_code': countryCode,
      'address': address,
      'protocol': protocol.name,
      if (channelKey != null) 'channel_key': channelKey,
      if (entryId != null && entryId!.isNotEmpty) 'entry_id': entryId,
      'config': config,
    };
  }

  ServerNode copyWith({
    String? id,
    String? name,
    String? countryCode,
    String? address,
    ProtocolType? protocol,
    Map<String, dynamic>? config,
    String? channelKey,
    String? entryId,
  }) {
    return ServerNode(
      id: id ?? this.id,
      name: name ?? this.name,
      countryCode: countryCode ?? this.countryCode,
      address: address ?? this.address,
      protocol: protocol ?? this.protocol,
      config: config ?? this.config,
      channelKey: channelKey ?? this.channelKey,
      entryId: entryId ?? this.entryId,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ServerNode && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'ServerNode(id: $id, name: $name, protocol: $protocol)';
}
