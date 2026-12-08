// ignore_for_file: avoid_print

import 'dart:io';

/// Проверяет, что все верхнеуровневые папки `core/` и фичи `features/`
/// отражены в компактной карте `docs/CODEBASE_MAP.md`.
void main() {
  final mapFile = File('docs/CODEBASE_MAP.md');
  if (!mapFile.existsSync()) {
    print('❌ Файл docs/CODEBASE_MAP.md не найден.');
    exit(1);
  }

  final mapText = mapFile.readAsStringSync();
  final missing = <String>[];

  void checkSubdirs(String rootPath, String labelPrefix) {
    final dir = Directory(rootPath);
    if (!dir.existsSync()) return;
    final subdirs = dir
        .listSync()
        .whereType<Directory>()
        .map((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last)
        .where((name) => !name.startsWith('.'))
        .toList()
      ..sort();

    for (final name in subdirs) {
      if (!mapText.contains(name)) {
        missing.add('$labelPrefix$name/');
      }
    }
  }

  checkSubdirs('lib/features', 'lib/features/');
  checkSubdirs('lib/core', 'lib/core/');
  checkSubdirs('lib/design_system', 'lib/design_system/');

  if (missing.isEmpty) {
    print('✅ docs/CODEBASE_MAP.md актуален: все фичи и модули учтены.');
    exit(0);
  }

  print('⚠️ В docs/CODEBASE_MAP.md не упомянуты папки:');
  for (final item in missing) {
    print('  - $item');
  }
  print('Добавь строку описания в docs/CODEBASE_MAP.md вручную.');
  exit(1);
}
