/// Канал подключения узла: протокол + транспорт.
///
/// Один физический сервер может отдавать несколько каналов с одинаковым
/// протоколом, но разным транспортом (`Reality XHTTP` и
/// `VLESS Reality`). Для пользователя это разные выбираемые каналы,
/// поэтому идентичность строится по [key], а не только по [ProtocolType].
library;

import 'package:meta/meta.dart';

import 'server_node.dart';

/// Иммутабельный дескриптор канала узла.
@immutable
class NodeChannel {
  /// Создаёт канал.
  const NodeChannel({
    required this.protocol,
    required this.key,
    required this.label,
    this.transport,
  });

  /// Протокол канала.
  final ProtocolType protocol;

  /// Стабильный ключ канала (хранится в настройках и сравнивается в failover).
  final String key;

  /// Читаемая техническая метка канала (`Hysteria 2`, `VLESS Reality`, `Reality XHTTP`, `VLESS WS`).
  final String label;

  /// Нормализованный транспорт (`tcp`, `xhttp`, `ws`, `grpc`...) или null.
  final String? transport;

  /// UDP-канал (быстрый) либо TCP.
  bool get isUdp => protocol.isUdp;

  @override
  bool operator ==(Object other) => other is NodeChannel && other.key == key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => 'NodeChannel($key)';
}

/// Сборка и разбор ключей каналов.
///
/// Формат: `protocolName` либо `protocolName:transport`. Старые сохранённые
/// значения — просто имя [ProtocolType] — читаются как legacy-ключ.
abstract final class NodeChannelKey {
  const NodeChannelKey._();

  /// Ключ канала для [protocol] и нормализованного [transport].
  static String of(ProtocolType protocol, String? transport) {
    final normalized = normalizeTransport(transport);
    return normalized == null ? protocol.name : '${protocol.name}:$normalized';
  }

  /// Legacy-ключ по типу протокола (совместимость со старыми настройками).
  static String legacy(ProtocolType protocol) => protocol.name;

  /// Ключ запущенного узла; для старых записей — имя протокола.
  static String effective(String? channelKey, ProtocolType protocol) {
    final key = channelKey?.trim();
    return key == null || key.isEmpty ? protocol.name : key;
  }

  /// Транспорт из ключа канала; null, если ключ без транспорта.
  static String? transportOf(String key) {
    final index = key.indexOf(':');
    if (index < 0 || index == key.length - 1) return null;
    return normalizeTransport(key.substring(index + 1));
  }

  /// Протокол из ключа канала; null для неизвестного значения.
  static ProtocolType? protocolOf(String key) {
    final name = key.split(':').first.trim();
    for (final protocol in ProtocolType.values) {
      if (protocol.name == name) return protocol;
    }
    return null;
  }

  static const Map<String, String> _transportDisplayNames = {
    'xhttp': 'XHTTP',
    'ws': 'WS',
    'grpc': 'gRPC',
    'http': 'H2',
    'httpupgrade': 'HTTPUpgrade',
    'kcp': 'mKCP',
    'quic': 'QUIC',
    'meek': 'Meek',
  };

  /// Нормализует транспорт URI/контракта (делегирует [ServerNode.normalizeChannelTransport]).
  static String? normalizeTransport(String? raw) =>
      ServerNode.normalizeChannelTransport(raw);

  /// Систематическое короткое имя канала (`VLESS Reality`, `Reality XHTTP`, `VLESS WS`, `Hysteria 2`).
  ///
  /// Обычный TCP опускается у протоколов с TCP по умолчанию (`VLESS Reality`,
  /// `VLESS`, `VMess`), а дополнительные транспорты отображаются без лишних
  /// разделителей и с каноническим регистром (`gRPC`, `mKCP`, `H2`).
  static String label(ProtocolType protocol, String? transport) {
    final normalized = normalizeTransport(transport);
    if (normalized == null || normalized == 'tcp') {
      return protocol.displayName;
    }
    final transportLabel =
        _transportDisplayNames[normalized] ?? normalized.toUpperCase();
    final prefix = protocol == ProtocolType.vlessReality
        ? 'Reality'
        : protocol.displayName;
    return '$prefix $transportLabel';
  }
}
