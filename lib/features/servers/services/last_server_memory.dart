/// Память последнего выбранного сервера: «Старт» запускает его без ручного выбора.
library;

import '../../../core/constants/server_constants.dart';
import '../../../core/storage/key_value_storage.dart';

/// Хранит идентификатор последнего узла, к которому запускалось подключение.
///
/// В хранилище попадает только ID узла из подписки (не адрес и не ключи).
class LastServerMemory {
  /// Создаёт память; без [storage] значение живёт только в сеансе.
  LastServerMemory({KeyValueStorage? storage}) : _storage = storage;

  final KeyValueStorage? _storage;
  String? _nodeId;

  /// Идентификатор последнего узла или null, если выбора ещё не было.
  String? get nodeId => _nodeId;

  /// Загружает сохранённый идентификатор; сбой чтения не блокирует запуск.
  Future<void> initialize() async {
    try {
      final raw =
          await _storage?.read(key: ServerConstants.lastServerStorageKey);
      if (raw != null && raw.isNotEmpty) _nodeId = raw;
    } catch (_) {
      // Без сохранённого выбо��а используется первый сервер подписки.
    }
  }

  /// Запоминает [nodeId] и сохраняет его в хранилище.
  Future<void> save(String nodeId) async {
    if (nodeId.isEmpty || _nodeId == nodeId) return;
    _nodeId = nodeId;
    try {
      await _storage?.write(
        key: ServerConstants.lastServerStorageKey,
        value: nodeId,
      );
    } catch (_) {
      // Запись необязательна: выбор останется в памяти до перезапуска.
    }
  }

  /// Очищает выбор, если последний сервер принадлежал удалённому провайдеру.
  Future<void> clearIfNodeIn(Set<String> nodeIds) async {
    final current = _nodeId;
    if (current == null || !nodeIds.contains(current)) return;
    await clear();
  }

  /// Очищает память последнего сервера в RAM и хранилище.
  Future<void> clear() async {
    _nodeId = null;
    try {
      await _storage?.delete(key: ServerConstants.lastServerStorageKey);
    } catch (_) {}
  }
}
