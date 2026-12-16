/// Короткоживущий кэш TCP-рукопожатий до `host:port`.
///
/// Пинг узла и выбор канала («Авто»/умный подбор) проверяют одни и те же
/// порты с интервалом меньше TTL — повторное рукопожатие только добавляет
/// задержку и лишний трафик.
library;

import '../../../core/constants/server_constants.dart';

/// Ограниченный по размеру кэш RTT рукопожатия с истечением по TTL.
class EndpointRttCache {
  /// Создаёт кэш с TTL [ttl] иёмкостью [capacity] записей.
  EndpointRttCache({
    DateTime Function()? clock,
    Duration ttl = ServerConstants.endpointRttCacheTtl,
    this.capacity = 2048,
  })  : _clock = clock ?? DateTime.now,
        _ttl = ttl;

  final DateTime Function() _clock;
  final Duration _ttl;

  /// Максимальное число записей (защита памяти после смены подписки).
  final int capacity;

  final _entries = <String, ({Duration rtt, DateTime measuredAt})>{};
  DateTime? _lastPruneAt;

  /// Возвращает свежий RTT для [key] или null, если запись истекла.
  Duration? get(String key) {
    final entry = _entries[key];
    if (entry == null) return null;
    final age = _clock().difference(entry.measuredAt);
    if (age < Duration.zero || age >= _ttl) {
      _entries.remove(key);
      return null;
    }
    return entry.rtt;
  }

  /// Удаляет запись (рукопожатие перестало отвечать).
  void remove(String key) => _entries.remove(key);

  /// Сохраняет RTT рукопожатия; просроченные записи чистятся не чаще TTL.
  void put(String key, Duration rtt) {
    final now = _clock();
    if (_entries.length >= capacity && !_entries.containsKey(key)) {
      final last = _lastPruneAt;
      if (last == null || now.difference(last) >= _ttl) {
        _lastPruneAt = now;
        _entries.removeWhere(
          (_, entry) => now.difference(entry.measuredAt) >= _ttl,
        );
      }
      if (_entries.length >= capacity) {
        _entries.remove(_entries.keys.first);
      }
    }
    _entries[key] = (rtt: rtt, measuredAt: now);
  }

  /// Полностью очищает кэш.
  void clear() {
    _entries.clear();
    _lastPruneAt = null;
  }
}
