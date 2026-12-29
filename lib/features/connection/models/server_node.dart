/// Узел VPN-сервера с поддержкой нескольких протоколов.
///
/// Представляет один физический сервер, который может поддерживать
/// несколько протоколов (Shadowsocks, Hysteria2, VLESS, etc).
library;

import 'package:meta/meta.dart';

import 'protocol_type.dart';

export 'protocol_type.dart';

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

  /// Поддерживает ли конкретный профиль TCP-транспорт (для TCP-зонда).
  bool get supportsTcp => protocol.supportsTcpForConfig(config);

  /// Работает ли конкретный профиль только через UDP.
  bool get isUdpOnly => protocol.isUdpOnlyForConfig(config);

  /// Запускается ли узел внешним sidecar-модулем (OlcRTC, StormDNS).
  bool get isModuleTransport => protocol.isModuleTransport;

  /// Допустим ли канал при автоматическом выборе без явного закрепления.
  bool get isAutoSelectable => protocol.isAutoSelectable;

  /// Идентификатор внешнего модуля узла (если это модульный транспорт).
  String? get moduleId => protocol.transportDescriptor.moduleId;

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
