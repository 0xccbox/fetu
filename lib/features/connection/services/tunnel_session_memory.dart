/// Персистентность активной сессии туннеля (узел + кандидаты + каскад).
///
/// После перезапуска приложения при живом VPN Dart знает только статус, а
/// текущий узел теряется — из-за этого не применяются изменения правил
/// (reload требует узел). Этот сервис сохраняет последнюю активную сессию
/// в защищённом хранилище [KeyValueStorage] (в продакшене поверх
/// `SerializedSecureStorage`) и восстанавливает её при старте.
library;

import 'dart:convert';

import '../../../core/constants/network_constants.dart';
import '../../../core/diagnostics/core_event_log.dart';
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
    this.connectedAt,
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

  /// Момент перехода туннеля в «Подключено» (для сохранения таймера сессии).
  final DateTime? connectedAt;

  /// Снимок текущей сессии, или `null`, если узел не выбран.
  static TunnelSessionRecord? capture({
    required ServerNode? node,
    required List<ServerNode> candidates,
    ServerNode? relay,
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
    DateTime? connectedAt,
  }) {
    if (node == null) return null;
    return TunnelSessionRecord(
      node: node,
      candidates: candidates.isEmpty ? <ServerNode>[node] : candidates,
      relay: relay,
      relayCandidates: relayCandidates,
      isSmart: isSmart,
      smartReason: smartReason,
      connectedAt: connectedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> _encode() => {
        'node': node.toJson(),
        'candidates': [for (final c in candidates) c.toJson()],
        if (relay != null) 'relay': relay!.toJson(),
        'relayCandidates': [for (final r in relayCandidates) r.toJson()],
        if (isSmart) 'isSmart': true,
        if (smartReason != null && smartReason!.isNotEmpty)
          'smartReason': smartReason,
        if (connectedAt != null) 'connectedAt': connectedAt!.toIso8601String(),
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
      final rawConnectedAt = json['connectedAt'];
      return TunnelSessionRecord(
        node: node,
        candidates: candidates.isEmpty ? [node] : candidates,
        relay: relay,
        relayCandidates: relayCandidates,
        isSmart: json['isSmart'] == true,
        smartReason:
            rawReason is String && rawReason.isNotEmpty ? rawReason : null,
        connectedAt:
            rawConnectedAt is String ? DateTime.tryParse(rawConnectedAt) : null,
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
      final encoded = jsonEncode(record._encode());
      if (utf8.encode(encoded).length >
          NetworkConstants.maxSessionMemoryBytes) {
        // Слишком большой снимок не пишем: он всё равно может не влезть в
        // защищённое хранилище и вытеснит полезные данные (C41).
        CoreEventLog.instance.recordSubsystemIssue(
          'session_memory_save_failed',
          level: CoreLogLevel.warn,
        );
        return;
      }
      await storage.write(
        key: _kSessionKey,
        value: encoded,
      );
    } catch (_) {
      // Хранилище недоступно — сессия просто не переживёт рестарт.
      CoreEventLog.instance.recordSubsystemIssue(
        'session_memory_save_failed',
        level: CoreLogLevel.warn,
      );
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
      CoreEventLog.instance.recordSubsystemIssue(
        'session_memory_load_failed',
        level: CoreLogLevel.warn,
      );
      return null;
    }
  }

  /// Убирает запись, если она ссылается на один из удалённых узлов.
  Future<void> clearIfMatches(Set<String> nodeIds) async {
    if (nodeIds.isEmpty) return;
    final record = await load();
    if (record == null) return;
    final matches = nodeIds.contains(record.node.id) ||
        (record.relay != null && nodeIds.contains(record.relay!.id)) ||
        record.candidates.any((node) => nodeIds.contains(node.id)) ||
        record.relayCandidates.any((node) => nodeIds.contains(node.id));
    if (matches) await clear();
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

  /// Переносит старую незашифрованную запись из Hive в защищённое хранилище
  /// и удаляет открытый текст с диска (компактируя файл бокса).
  ///
  /// Если в Hive записи нет, защищённое хранилище не затрагивается.
  static Future<void> migrateLegacyPlaintext({
    required KeyValueStorage legacy,
    required KeyValueStorage secure,
    Future<void> Function()? compactLegacy,
  }) async {
    try {
      final legacyRaw = await legacy.read(key: _kSessionKey);
      if (legacyRaw == null) return;
      if (legacyRaw.isNotEmpty) {
        final existing = await secure.read(key: _kSessionKey);
        if (existing == null || existing.isEmpty) {
          await secure.write(key: _kSessionKey, value: legacyRaw);
        }
      }
      await legacy.delete(key: _kSessionKey);
      await compactLegacy?.call();
    } catch (_) {
      // Не блокируем запуск: при следующем чтении/записи SecureStorage повторит перенос.
    }
  }
}
