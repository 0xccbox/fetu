/// Канал подключения узла: протокол + транспорт.
///
/// Один физический сервер может отдавать несколько каналов с одинаковым
/// протоколом, но разным транспортом (`VLESS Reality · XHTTP` и
/// `VLESS Reality · TCP`). Для пользователя это разные выбираемые каналы,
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

  /// Техническая метка канала (`VLESS Reality · XHTTP`).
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

  /// Нормализует транспорт URI/контракта.
  ///
  /// `null`, пустая строка и `raw` означают обычный TCP. Неизвестное
  /// значение сохраняется как есть, чтобы разные транспорты не слились.
  static String? normalizeTransport(String? raw) {
    final value = raw?.trim().toLowerCase();
    if (value == null || value.isEmpty || value == 'none') return null;
    return switch (value) {
      'raw' || 'tcp' => 'tcp',
      'splithttp' || 'split-http' => 'xhttp',
      'websocket' => 'ws',
      'http-upgrade' => 'httpupgrade',
      _ => value,
    };
  }

  /// Техническая метка канала.
  static String label(ProtocolType protocol, String? transport) {
    final normalized = normalizeTransport(transport);
    if (normalized == null) return protocol.displayName;
    return '${protocol.displayName} · ${normalized.toUpperCase()}';
  }
}
