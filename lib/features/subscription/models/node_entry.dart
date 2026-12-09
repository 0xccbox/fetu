/// Вход («дверь») выходного узла подписки (элемент `nodes[].entries[]`).
///
/// Один выходной узел может быть доступен через несколько входов: основной
/// каскад, резервный каскад, прямой вход. У разных входов разные порты, поэтому
/// дверь — это пара «адрес + порты по протоколам», а не ещё один `domains[]`.
library;

import 'package:meta/meta.dart';

/// Статус входа узла.
enum NodeEntryStatus {
  /// Основной вход.
  active,

  /// Резервный вход.
  backup,

  /// Последний рубеж (обычно прямой вход на выходной узел).
  fallback;

  /// Восстанавливает статус из контрактной строки.
  factory NodeEntryStatus.fromName(String? name) => switch (name) {
        'backup' => NodeEntryStatus.backup,
        'fallback' => NodeEntryStatus.fallback,
        _ => NodeEntryStatus.active,
      };
}

/// Иммутабельный вход выходного узла.
@immutable
class NodeEntry {
  /// Создаёт вход узла.
  const NodeEntry({
    required this.id,
    required this.address,
    this.priority = 999,
    this.status = NodeEntryStatus.active,
    this.ports = const <String, int>{},
  });

  /// Идентификатор входа (`cascade-a`, `direct`) — для памяти и диагностики.
  final String id;

  /// Адрес входа (домен или IP).
  final String address;

  /// Приоритет (меньше = раньше) внутри статуса.
  final int priority;

  /// Статус входа.
  final NodeEntryStatus status;

  /// Порты входа по типу протокола (`hysteria2` → 8448).
  ///
  /// Пусто — порт берётся из `protocols[].port`.
  final Map<String, int> ports;

  /// Восстанавливает вход из JSON.
  ///
  /// Битые записи (пустой адрес, не-числовой порт) отбрасываются вызывающим
  /// кодом: здесь возвращается `null`.
  static NodeEntry? tryFromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final address = (raw['address'] as String?)?.trim() ?? '';
    if (address.isEmpty) return null;
    final ports = <String, int>{};
    final rawPorts = raw['ports'];
    if (rawPorts is Map) {
      for (final entry in rawPorts.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is! String || value is! num) continue;
        final port = value.toInt();
        if (key.trim().isEmpty || port < 1 || port > 65535) continue;
        ports[key.trim().toLowerCase()] = port;
      }
    }
    return NodeEntry(
      id: (raw['id'] as String?)?.trim() ?? '',
      address: address,
      priority: (raw['priority'] as num?)?.toInt() ?? 999,
      status: NodeEntryStatus.fromName(raw['status'] as String?),
      ports: Map.unmodifiable(ports),
    );
  }

  /// Порт протокола [protocolType] на этом входе; null — берётся из протокола.
  int? portFor(String protocolType) => ports[protocolType.toLowerCase()];

  /// Сериализует вход в JSON.
  Map<String, dynamic> toJson() => {
        'id': id,
        'address': address,
        'priority': priority,
        'status': status.name,
        if (ports.isNotEmpty) 'ports': ports,
      };

  /// Ранг входа для сортировки: статус важнее приоритета.
  int get rank => status.index * 1000 + priority;

  @override
  bool operator ==(Object other) =>
      other is NodeEntry &&
      other.id == id &&
      other.address == address &&
      other.priority == priority &&
      other.status == status;

  @override
  int get hashCode => Object.hash(id, address, priority, status);

  @override
  String toString() => 'NodeEntry($id, $address, ${status.name}, p$priority)';
}
