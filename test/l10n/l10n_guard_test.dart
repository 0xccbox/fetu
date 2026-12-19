import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tools/l10n/hardcoded_strings.dart';
import '../../tools/l10n/l10n_arb.dart';

/// Автоматический контроль локализации после любой доработки UI.
///
/// Если добавили экран/виджет с новым текстом и не завели перевод,
/// этот тест упадёт с указанием файла и строки.
void main() {
  group('Локализация: словари и генерация', () {
    test('ключи, плейсхолдеры и переводы всех локалей совпадают', () {
      final issues = validateArbFiles();
      expect(
        issues,
        isEmpty,
        reason: 'Проблемы локализации:\n${issues.join('\n')}',
      );
    });

    test('в UI нет захардкоженных строк', () {
      final issues = findHardcodedUiStrings();
      expect(
        issues,
        isEmpty,
        reason: 'Найдены строки вне ARB-словаря:\n${issues.join('\n')}',
      );
    });
  });

  group('Страж ловит новые строки (самопроверка)', () {
    late Directory temp;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('fetu_l10n_guard_');
    });

    tearDown(() {
      temp.deleteSync(recursive: true);
    });

    void writeWidget(String source) {
      final file = File('${temp.path}/lib/features/demo/widgets/demo.dart');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(source);
    }

    List<L10nIssue> scan() => findHardcodedUiStrings(root: '${temp.path}/lib');

    test('находит английский текст в Text()', () {
      writeWidget('Widget f() => Text("Settings");');
      expect(scan(), hasLength(1));
    });

    test('находит русский текст в Text()', () {
      writeWidget("Widget f() => Text('Настройки');");
      expect(scan(), hasLength(1));
    });

    test('находит английский заголовок в title:', () {
      writeWidget("Widget f() => AppBar(title: Text('Server list'));");
      expect(scan(), isNotEmpty);
    });

    test('не считает комментарии и технические термины нарушением', () {
      writeWidget('''
// Русский комментарий не является текстом экрана.
/// Документация тоже на русском.
Widget f() => Text('Fetu');
''');
      expect(scan(), isEmpty);
    });

    test('пропускает строку с осознанной меткой l10n:ignore', () {
      writeWidget(
        "Widget f() => Text('Settings'); // l10n:ignore: технический пример",
      );
      expect(scan(), isEmpty);
    });
  });
}
