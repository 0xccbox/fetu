import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Проверяет, что справочные документы не расходятся с примерами:
/// все JSON-блоки валидны, а `docs/examples` совпадают с тестовыми фикстурами.
void main() {
  const docs = <String>[
    'docs/reference/ФОРМАТ_КАБИНЕТА.md',
    'docs/reference/CABINET_API.md',
    'docs/reference/СПЕЦИФИКАЦИЯ_ПРОТОКОЛОВ.md',
    'docs/reference/УМНЫЙ_ВЫБОР_СЕРВЕРА.md',
  ];

  test('все JSON-блоки в docs/reference — валидный JSON-объект', () {
    for (final path in docs) {
      final file = File(path);
      // Часть справочников ведётся локально и не входит в публичный
      // репозиторий (см. .gitignore): в CI их нет, проверяем что есть.
      if (!file.existsSync()) continue;
      final text = file.readAsStringSync();
      final matches = RegExp(
        r'```json\s*\n(.*?)```',
        dotAll: true,
      ).allMatches(text);
      var index = 0;
      for (final match in matches) {
        final block = match.group(1)!;
        final dynamic decoded;
        try {
          decoded = jsonDecode(block);
        } on FormatException catch (error) {
          fail('JSON-блок №$index в $path невалиден: $error');
        }
        expect(
          decoded,
          isA<Map<String, dynamic>>(),
          reason: 'JSON-блок №$index в $path должен быть объектом',
        );
        index++;
      }
    }
  });

  test('docs/examples совпадают с test/fixtures/cabinet байт-в-байт', () {
    final docsDir = Directory('docs/examples');
    final fixturesDir = Directory('test/fixtures/cabinet');
    final docFiles = docsDir
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .toList()
      ..sort();
    final fixtureFiles = fixturesDir
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .toList()
      ..sort();
    expect(
      fixtureFiles,
      docFiles,
      reason: 'набор файлов в docs/examples и test/fixtures/cabinet',
    );
    for (final name in docFiles) {
      final docsText = File('docs/examples/$name').readAsStringSync();
      final fixtureText =
          File('test/fixtures/cabinet/$name').readAsStringSync();
      expect(
        fixtureText,
        docsText,
        reason: 'docs/examples/$name и test/fixtures/cabinet/$name разошлись — '
            'скопируйте обновлённый пример в фикстуру',
      );
    }
  });
}
