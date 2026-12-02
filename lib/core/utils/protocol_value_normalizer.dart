/// Безопасная нормализация строковых значений, портов и длительностей
/// для конфигураций протоколов (sing-box / URI / JSON v2).
library;

/// Утилиты нормализации параметров VPN-протоколов.
abstract final class ProtocolValueNormalizer {
  static final RegExp _digitsOnly = RegExp(r'^\d+$');
  static final RegExp _goDuration =
      RegExp(r'^(\d+(?:\.\d+)?(?:ns|us|µs|μs|ms|s|m|h))+$');
  static final RegExp _rangePattern = RegExp(r'^(\d+)[-:]+(\d+)$');

  /// Безопасно возвращает непустую строку, не бросая [TypeError] на нестроковых значениях.
  static String? nonEmptyString(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Преобразует значение в Go-длительность (`30` / `'30'` → `'30s'`, `'45s'` → `'45s'`).
  ///
  /// Возвращает `null`, если значение некорректно или неположительно.
  static String? duration(Object? raw) {
    if (raw is int) {
      return raw > 0 ? '${raw}s' : null;
    }
    if (raw is double) {
      if (!raw.isFinite || raw <= 0) return null;
      final rounded = raw.round();
      return rounded > 0 ? '${rounded}s' : null;
    }
    if (raw is! String) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (_digitsOnly.hasMatch(trimmed)) {
      final seconds = int.tryParse(trimmed);
      return (seconds != null && seconds > 0) ? '${seconds}s' : null;
    }
    return _goDuration.hasMatch(trimmed) ? trimmed : null;
  }

  /// Разбирает [raw] (`List` или строку через запятую) в список непустых строк.
  static List<String> stringList(Object? raw) {
    if (raw is List) {
      return [
        for (final item in raw)
          if (item != null && item.toString().trim().isNotEmpty)
            item.toString().trim(),
      ];
    }
    if (raw is String && raw.trim().isNotEmpty) {
      return [
        for (final part in raw.split(','))
          if (part.trim().isNotEmpty) part.trim(),
      ];
    }
    return const <String>[];
  }

  /// Нормализует диапазоны портов для Hysteria 2 `server_ports` (`a-b` → `a:b`, `p` → `p:p`)
  /// с проверкой границ `1 <= start <= end <= 65535`.
  static List<String> serverPorts(Object? raw) {
    final tokens = stringList(raw);
    final result = <String>[];
    for (final token in tokens) {
      if (_digitsOnly.hasMatch(token)) {
        final port = int.tryParse(token);
        if (port != null && port >= 1 && port <= 65535) {
          result.add('$port:$port');
        }
        continue;
      }
      final match = _rangePattern.firstMatch(token);
      if (match == null) continue;
      final start = int.tryParse(match.group(1)!);
      final end = int.tryParse(match.group(2)!);
      if (start != null &&
          end != null &&
          start >= 1 &&
          end <= 65535 &&
          start <= end) {
        result.add('$start:$end');
      }
    }
    return result;
  }
}
