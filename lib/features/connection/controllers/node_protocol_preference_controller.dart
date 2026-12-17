/// Выбор предпочитаемого протокола для узлов подписки.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/constants/settings_constants.dart';
import '../../../core/storage/key_value_storage.dart';
import '../models/node_channel.dart';
import '../models/server_node.dart';

/// Хранит и публикует выбор пользователя «какой канал использовать».
///
/// Ключ — стабильный `SubscriptionNode.id`, значение — ключ канала
/// (протокол + транспорт) или отсутствие записи (`null`), что означает
/// автоматический выбор и failover. Старые сохранённые значения — просто имя
/// [ProtocolType] — по-прежнему читаются и трактуются как первый канал этого
/// типа. Хранятся только идентификаторы узлов и ключи, без credentials.
class NodeProtocolPreferenceController extends ChangeNotifier {
  /// Создаёт контроллер выбора протоколов.
  ///
  /// [storage] — необязательное хранилище для персистентности.
  NodeProtocolPreferenceController({KeyValueStorage? storage})
      : _storage = storage;

  final KeyValueStorage? _storage;
  final Map<String, String> _choices = <String, String>{};
  bool _initialized = false;

  /// Загружает сохранённые выборы из хранилища.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    final storage = _storage;
    if (storage == null) return;
    try {
      final raw = await storage.read(
        key: SettingsConstants.nodeProtocolChoiceStorageKey,
      );
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      for (final entry in decoded.entries) {
        final nodeId = entry.key;
        final protocolName = entry.value;
        if (nodeId is! String || nodeId.trim().isEmpty) continue;
        if (protocolName is! String) continue;
        final key = protocolName.trim();
        if (key.isNotEmpty) _choices[nodeId] = key;
      }
      notifyListeners();
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[NodeProtocolPreferenceController] read failed: '
          '${error.runtimeType}',
        );
      }
    }
  }

  /// Ключ выбранного канала или null для автоматического режима.
  String? channelPreferenceFor(String nodeId) => _choices[nodeId];

  /// Есть ли закреплённый канал (включая legacy-значение).
  bool hasPreference(String nodeId) => _choices.containsKey(nodeId);

  /// Выбранный тип протокола (legacy-чтение для старых вызовов).
  ProtocolType? preferenceFor(String nodeId) {
    final key = _choices[nodeId];
    if (key == null) return null;
    final parsed = NodeChannelKey.protocolOf(key);
    if (parsed != null) return parsed;
    return _protocolByName(key);
  }

  /// Сохраняет выбор по типу протокола (legacy-путь).
  Future<void> setPreference(String nodeId, ProtocolType? protocol) =>
      setChannelPreference(nodeId, protocol?.name);

  /// Сохраняет точный ключ канала; null возвращает узел в режим «Авто».
  Future<void> setChannelPreference(
    String nodeId,
    String? channelKey,
  ) async {
    final id = nodeId.trim();
    if (id.isEmpty) return;
    final key = channelKey?.trim();
    final normalized = key == null || key.isEmpty ? null : key;
    if (_choices[id] == normalized) return;
    if (normalized == null) {
      _choices.remove(id);
    } else {
      _choices[id] = normalized;
    }
    notifyListeners();
    await _persist();
  }

  /// Забывает сохранённый выбор для узла.
  Future<void> forget(String nodeId) => setPreference(nodeId, null);

  /// Забывает выбор для списка узлов (например, удалённого провайдера).
  Future<void> forgetMany(Iterable<String> nodeIds) async {
    var changed = false;
    for (final raw in nodeIds) {
      final id = raw.trim();
      if (id.isEmpty) continue;
      if (_choices.remove(id) != null) changed = true;
    }
    if (!changed) return;
    notifyListeners();
    await _persist();
  }

  /// Сбрасывает все выборы протоколов в памяти (после очистки хранилища).
  void resetToDefaults() {
    _choices.clear();
    _initialized = false;
    notifyListeners();
  }

  Future<void> _persist() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      if (_choices.isEmpty) {
        await storage.delete(
          key: SettingsConstants.nodeProtocolChoiceStorageKey,
        );
        return;
      }
      await storage.write(
        key: SettingsConstants.nodeProtocolChoiceStorageKey,
        value: jsonEncode({
          for (final entry in _choices.entries) entry.key: entry.value,
        }),
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[NodeProtocolPreferenceController] write failed: '
          '${error.runtimeType}',
        );
      }
    }
  }

  static ProtocolType? _protocolByName(String name) {
    for (final protocol in ProtocolType.values) {
      if (protocol.name == name) return protocol;
    }
    return null;
  }
}
