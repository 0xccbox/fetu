/// Выбор предпочитаемого протокола для узлов подписки.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/constants/settings_constants.dart';
import '../../../core/storage/key_value_storage.dart';
import '../models/server_node.dart';

/// Хранит и публикует выбор пользователя «какой канал использовать».
///
/// Ключ — стабильный `SubscriptionNode.id`, значение — [ProtocolType] или
/// отсутствие записи (`null`), что означает автоматический выбор и failover.
/// Хранятся только идентификаторы узлов и имена enum, без credentials.
class NodeProtocolPreferenceController extends ChangeNotifier {
  /// Создаёт контроллер выбора протоколов.
  ///
  /// [storage] — необязательное хранилище для персистентности.
  NodeProtocolPreferenceController({KeyValueStorage? storage})
      : _storage = storage;

  final KeyValueStorage? _storage;
  final Map<String, ProtocolType> _choices = <String, ProtocolType>{};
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
        final protocol = _protocolByName(protocolName);
        if (protocol != null) _choices[nodeId] = protocol;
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

  /// Выбранный протокол узла или null для автоматического режима.
  ProtocolType? preferenceFor(String nodeId) => _choices[nodeId];

  /// Сохраняет выбор протокола; null возвращает узел в автоматический режим.
  Future<void> setPreference(String nodeId, ProtocolType? protocol) async {
    if (nodeId.trim().isEmpty) return;
    if (_choices[nodeId] == protocol) return;
    if (protocol == null) {
      _choices.remove(nodeId);
    } else {
      _choices[nodeId] = protocol;
    }
    notifyListeners();
    await _persist();
  }

  /// Забывает сохранённый выбор для узла.
  Future<void> forget(String nodeId) => setPreference(nodeId, null);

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
          for (final entry in _choices.entries) entry.key: entry.value.name,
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
