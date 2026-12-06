/// Персистентность активной сессии туннеля (узел + кандидаты + каскад).
///
/// После перезапуска приложения при живом VPN Dart знает только статус, а
/// текущий узел теряется — из-за этого не применяются изменения правил
/// (reload требует узел). Этот сервис сохраняет последнюю активную сессию
/// в [KeyValueStorage] и восстанавливает её при старте.
library;

import 'dart:convert';

import '../../../core/storage/key_value_storage.dart';
import '../models/server_node.dart';

/// Ключ хранилища активной сессии.
const String _kSessionKey = 'connection.active_session';

/// Восстановленная сессия туннеля.
class TunnelSessionRecord {
  /// Создаёт запись сессии.
  const TunnelSessionRecord({
    required this.node,
    required this.candidates,
    this.relay,
    this.relayCandidates = const <ServerNode>[],
    this.isSmart = false,
    this.smartReason,
  });

  /// Текущий выходной узел.
  final ServerNode node;

  /// Кандидаты протоколов текущего узла (порядок failover).
  final List<ServerNode> candidates;

  /// Активный входной каскадный узел (если есть).
  final ServerNode? relay;

  /// Кандидаты релеев текущей сессии.
  final List<ServerNode> relayCandidates;

  /// Запущена ли сессия через «Умный выбор сервера».
  final bool isSmart;

  /// Причина выбора сервера от провайдера (если была).
  final String? smartReason;

  Map<String, dynamic> _encode() => {
        'node': node.toJson(),
        'candidates': [for (final c in candidates) c.toJson()],
        if (relay != null) 'relay': relay!.toJson(),
        'relayCandidates': [for (final r in relayCandidates) r.toJson()],
        if (isSmart) 'isSmart': true,
        if (smartReason != null && smartReason!.isNotEmpty)
          'smartReason': smartReason,
      };

  static TunnelSessionRecord? _decode(Map<String, dynamic> json) {
    try {
      final node = ServerNode.fromJson(json['node'] as Map<String, dynamic>);
      final candidates = (json['candidates'] as List<dynamic>? ?? const [])
          .map((e) => ServerNode.fromJson(e as Map<String, dynamic>))
          .toList();
      final relay = json['relay'] == null
          ? null
          : ServerNode.fromJson(json['relay'] as Map<String, dynamic>);
      final relayCandidates =
          (json['relayCandidates'] as List<dynamic>? ?? const [])
              .map((e) => ServerNode.fromJson(e as Map<String, dynamic>))
              .toList();
      final rawReason = json['smartReason'];
      return TunnelSessionRecord(
        node: node,
        candidates: candidates.isEmpty ? [node] : candidates,
        relay: relay,
        relayCandidates: relayCandidates,
        isSmart: json['isSmart'] == true,
        smartReason:
            rawReason is String && rawReason.isNotEmpty ? rawReason : null,
      );
    } catch (_) {
      // Битая запись — игнорируем, восстановление не критично.
      return null;
    }
  }
}

/// Хранит и восстанавливает активную сессию туннеля.
///
/// [storage] == null → все операции no-op (unit-тесты без хранилища).
class TunnelSessionMemory {
  /// Создает память сессии.
  TunnelSessionMemory({KeyValueStorage? storage}) : _storage = storage;

  final KeyValueStorage? _storage;

  /// Сохраняет текущую сессию.
  Future<void> save(TunnelSessionRecord record) async {
    final storage = _storage;
    if (storage == null) return;
    try {
      await storage.write(
        key: _kSessionKey,
        value: jsonEncode(record._encode()),
      );
    } catch (_) {
      // Хранилище недоступно — сессия просто не переживёт рестарт.
    }
  }

  /// Загружает последнюю активную сессию или null.
  Future<TunnelSessionRecord?> load() async {
    final storage = _storage;
    if (storage == null) return null;
    try {
      final raw = await storage.read(key: _kSessionKey);
      if (raw == null || raw.isEmpty) return null;
      return TunnelSessionRecord._decode(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  /// Убирает запись после отключения.
  Future<void> clear() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      await storage.delete(key: _kSessionKey);
    } catch (_) {
      // Лучшее усилие: чистка не критична.
    }
  }
}
