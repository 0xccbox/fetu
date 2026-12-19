import 'dart:io';

import 'l10n/hardcoded_strings.dart';
import 'l10n/l10n_arb.dart';

/// Проверка локализации: паритет RU/EN, актуальность генерации и отсутствие
/// захардкоженных строк в UI.
///
/// Запуск: `dart run tools/l10n_check.dart`.
/// Эти же проверки выполняются в `test/l10n/l10n_guard_test.dart`, поэтому
/// обычный `flutter test` (и CI) не пропустит новый текст без перевода.
void main() {
  stdout.writeln('Проверка локализации (RU/EN/UR/TR/FA/AR/KK)...');
  final issues = <L10nIssue>[
    ...validateArbFiles(),
    ...findHardcodedUiStrings(),
  ];

  if (issues.isEmpty) {
    stdout.writeln('Локализация в порядке: все ключи переведены, '
        'захардкоженных строк в UI нет.');
    exit(0);
  }

  stderr.writeln('Найдены проблемы локализации (${issues.length}):');
  for (final issue in issues) {
    stderr.writeln('  - $issue');
  }
  stderr.writeln('');
  stderr.writeln('Как исправить: добавьте ключ в lib/l10n/app_ru.arb и во все '
      'остальные app_*.arb, затем выполните flutter gen-l10n.');
  exit(1);
}
