/// Санитизация списка ISO-2 кодов стран для предпросмотра при обмене подписками.
library;

import '../../../core/constants/subscription_constants.dart';

/// Возвращает уникальные 2-буквенные коды стран в верхнем регистре (до лимита).
///
/// Отбрасывает всё, кроме ASCII `[A-Za-z]{2}`: в пакет передачи никогда не
/// попадают IP-адреса, домены или произвольный текст узлов.
List<String> sanitizeShareCountries(Iterable<Object?> raw) {
  final result = <String>[];
  final seen = <String>{};
  for (final entry in raw) {
    if (entry is! String) continue;
    final trimmed = entry.trim();
    if (trimmed.length != 2) continue;
    final c0 = trimmed.codeUnitAt(0);
    final c1 = trimmed.codeUnitAt(1);
    final ok0 = (c0 >= 0x41 && c0 <= 0x5A) || (c0 >= 0x61 && c0 <= 0x7A);
    final ok1 = (c1 >= 0x41 && c1 <= 0x5A) || (c1 >= 0x61 && c1 <= 0x7A);
    if (!ok0 || !ok1) continue;
    final code = trimmed.toUpperCase();
    if (seen.add(code)) {
      result.add(code);
      if (result.length >= SubscriptionConstants.tvShareMaxCountriesPreview) {
        break;
      }
    }
  }
  return List.unmodifiable(result);
}
