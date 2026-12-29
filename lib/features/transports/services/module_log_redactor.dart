/// Потоковое редактирование секретов в логах внешнего модуля.
///
/// Секрет может прийти несколькими TCP/pipe-чанками (`secret-` + `key`),
/// поэтому хвост, совпадающий с префиксом секрета, придерживается до
/// следующего чанка и не публикуется в статусе частями.
library;

/// Редактор логов с ограниченным хвостом и удержанием префиксов секретов.
class ModuleLogRedactor {
  ModuleLogRedactor({
    required Iterable<String> secrets,
    required this.maxChars,
  }) : _secrets = _sortedSecrets(secrets);

  static List<String> _sortedSecrets(Iterable<String> secrets) {
    final unique = <String>{
      for (final secret in secrets)
        if (secret.isNotEmpty) secret,
    }.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    return unique;
  }

  final List<String> _secrets;
  final int maxChars;
  String _pending = '';
  String _tail = '';

  /// Безопасный хвост лога (секреты заменены на `***`).
  String get tail => _tail;

  /// Добавляет [chunk] и возвращает обновлённый безопасный хвост.
  String append(String chunk) {
    if (chunk.isEmpty) return _tail;
    _pending += chunk;
    for (final secret in _secrets) {
      if (_pending.contains(secret)) {
        _pending = _pending.replaceAll(secret, '***');
      }
    }
    final holdback = _holdbackLength(_pending);
    final emitLength = _pending.length - holdback;
    if (emitLength > 0) {
      _appendTail(_pending.substring(0, emitLength));
      _pending = _pending.substring(emitLength);
    }
    return _tail;
  }

  int _holdbackLength(String text) {
    var hold = 0;
    for (final secret in _secrets) {
      final maxPrefix = secret.length - 1;
      if (maxPrefix <= hold) continue;
      final limit = maxPrefix < text.length ? maxPrefix : text.length;
      for (var length = limit; length > hold; length--) {
        if (text.endsWith(secret.substring(0, length))) {
          hold = length;
          break;
        }
      }
    }
    return hold;
  }

  void _appendTail(String text) {
    _tail += text;
    if (maxChars <= 0) {
      _tail = '';
    } else if (_tail.length > maxChars) {
      _tail = _tail.substring(_tail.length - maxChars);
    }
  }
}
