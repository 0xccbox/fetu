/// Нормализация списка имён процессов программы для правила Split Tunneling.
library;

import '../../../core/constants/split_tunnel_constants.dart';

/// Склеивает имена процессов без дублей, сохраняя порядок и лимиты правила.
abstract final class ProcessNameList {
  /// Убирает пустые и слишком длинные имена, дубли (без учёта регистра)
  /// и не даёт строке паттерна превысить лимит ядра.
  static List<String> merge(Iterable<String> names) {
    final seen = <String>{};
    final result = <String>[];
    var length = 0;
    for (final raw in names) {
      final name = raw.trim();
      if (name.isEmpty ||
          name.length > SplitTunnelConstants.maxProcessNameLength) {
        continue;
      }
      if (!seen.add(name.toLowerCase())) continue;
      final nextLength =
          result.isEmpty ? name.length : length + 2 + name.length;
      if (result.isNotEmpty &&
          nextLength > SplitTunnelConstants.maxPatternLength) {
        continue;
      }
      result.add(name);
      length = nextLength;
      if (result.length >= SplitTunnelConstants.maxProcessNamesPerApp) break;
    }
    return result;
  }
}
