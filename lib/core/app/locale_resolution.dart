import 'package:flutter/widgets.dart';

/// Выбирает первую поддерживаемую локаль из [preferredLocales].
///
/// Учитывает весь список предпочтений устройства, а не только первый язык:
/// при списке `[fr, en]` приложение откроется на английском. Если ни один
/// язык не поддерживается, возвращает русский (язык-шаблон), а при его
/// отсутствии — первую поддерживаемую локаль.
Locale resolveFetuLocale(
  List<Locale>? preferredLocales,
  Iterable<Locale> supportedLocales,
) {
  final supported = supportedLocales.toList(growable: false);
  if (preferredLocales != null) {
    for (final preferred in preferredLocales) {
      final language = preferred.languageCode.toLowerCase();
      for (final candidate in supported) {
        if (candidate.languageCode.toLowerCase() == language) {
          return candidate;
        }
      }
    }
  }
  for (final candidate in supported) {
    if (candidate.languageCode == 'ru') return candidate;
  }
  return supported.isNotEmpty ? supported.first : const Locale('ru');
}
