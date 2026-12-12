/// Счётчики журнала выбора ядра: сколько подключений досталось каждому ядру
/// и по какой причине.
///
/// Только числа, дата первой записи и последний выбор — без узлов, адресов и
/// времени отдельных подключений, поэтому снимок безопасно показывать
/// в отчёте диагностики.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'tunnel_core.dart';
import 'tunnel_core_choice.dart';

/// Неизменяемый снимок счётчиков журнала выбора ядра (`TunnelCoreJournal`).
@immutable
class TunnelCoreJournalSummary {
  /// Создаёт снимок из счётчиков [counts], даты первой записи [since]
  /// и последнего выбора [last].
  const TunnelCoreJournalSummary({required this.counts, this.since, this.last});

  /// Пустой журнал.
  static const TunnelCoreJournalSummary empty =
      TunnelCoreJournalSummary(counts: <TunnelCoreChoice, int>{});

  /// Число подключений по парам «ядро + причина»; нулевых записей нет.
  final Map<TunnelCoreChoice, int> counts;

  /// Когда учтено первое подключение (null — журнал пуст).
  final DateTime? since;

  /// Последний учтённый выбор (null — подключений ещё не было).
  final TunnelCoreChoice? last;

  /// Всего учтённых подключений.
  int get total => counts.values.fold(0, (sum, count) => sum + count);

  /// Есть ли хотя бы одна запись.
  bool get isEmpty => counts.isEmpty;

  /// Число подключений, которые везло ядро [core] (по всем причинам).
  int countFor(TunnelCore core) => counts.entries
      .where((entry) => entry.key.core == core)
      .fold(0, (sum, entry) => sum + entry.value);

  /// Непустые записи в устойчивом порядке: ядро, затем причина — как в
  /// перечислениях, чтобы список не «прыгал» между отчётами.
  List<MapEntry<TunnelCoreChoice, int>> get entries {
    final sorted = counts.entries.toList()
      ..sort((a, b) {
        final byCore = a.key.core.index.compareTo(b.key.core.index);
        return byCore != 0
            ? byCore
            : a.key.reason.index.compareTo(b.key.reason.index);
      });
    return List.unmodifiable(sorted);
  }

  /// Строка для хранилища: версия формата, счётчики, даты и последний выбор.
  String encode() => jsonEncode({
        'v': 1,
        if (since != null) 'since': since!.toIso8601String(),
        if (last != null) 'last': last!.key,
        'counts': {
          for (final entry in counts.entries) entry.key.key: entry.value,
        },
      });

  /// Разбирает строку хранилища; `null` — запись пуста или повреждена.
  ///
  /// Незнакомые пары «ядро + причина» и нечисловые счётчики пропускаются:
  /// журнал вспомогательный и не должен ронять чтение после обновления.
  static TunnelCoreJournalSummary? decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final rawCounts = decoded['counts'];
      if (rawCounts is! Map) return null;
      final counts = <TunnelCoreChoice, int>{};
      for (final entry in rawCounts.entries) {
        final key = entry.key;
        final count = entry.value;
        if (key is! String || count is! int || count <= 0) continue;
        final choice = TunnelCoreChoice.fromKey(key);
        if (choice != null) counts[choice] = count;
      }
      final since = decoded['since'];
      final last = decoded['last'];
      return TunnelCoreJournalSummary(
        counts: Map.unmodifiable(counts),
        since: since is String ? DateTime.tryParse(since) : null,
        last: last is String ? TunnelCoreChoice.fromKey(last) : null,
      );
    } on FormatException {
      return null;
    }
  }
}
