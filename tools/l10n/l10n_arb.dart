import 'dart:convert';
import 'dart:io';

/// Каталог с ARB-словарями и каталог сгенерированных классов.
const String arbDir = 'lib/l10n';

/// Локаль-шаблон: с неё начинается каждый новый ключ.
const String templateLocale = 'ru';

/// Найденное нарушение локализации (файл, строка, описание).
class L10nIssue {
  /// Создаёт описание нарушения.
  const L10nIssue(this.file, this.line, this.message);

  /// Путь к файлу, в котором найдено нарушение.
  final String file;

  /// Номер строки (0 — нарушение относится к файлу целиком).
  final int line;

  /// Понятное человеку описание проблемы.
  final String message;

  @override
  String toString() => line > 0 ? '$file:$line — $message' : '$file — $message';
}

/// Разобранный ARB-словарь одной локали.
class ArbCatalog {
  /// Создаёт каталог.
  const ArbCatalog(this.file, this.locale, this.messages, this.raw);

  /// Путь к ARB-файлу.
  final String file;

  /// Локаль из поля `@@locale` (или из имени файла).
  final String locale;

  /// Только переводимые сообщения (без метаданных `@key`).
  final Map<String, String> messages;

  /// Полное содержимое ARB (включая метаданные плейсхолдеров).
  final Map<String, dynamic> raw;

  /// Читает и разбирает ARB-файл.
  static ArbCatalog read(File file) {
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('${file.path}: ожидался JSON-объект');
    }
    final messages = <String, String>{};
    for (final entry in decoded.entries) {
      if (entry.key.startsWith('@')) continue;
      final value = entry.value;
      messages[entry.key] = value is String ? value : value?.toString() ?? '';
    }
    final locale =
        decoded['@@locale']?.toString() ?? _localeFromFileName(file.path) ?? '';
    return ArbCatalog(file.path, locale, messages, decoded);
  }
}

/// Все ARB-файлы приложения, отсортированные по имени.
List<File> discoverArbFiles() {
  final dir = Directory(arbDir);
  if (!dir.existsSync()) return const [];
  return dir
      .listSync()
      .whereType<File>()
      .where((file) => file.path.endsWith('.arb'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}

/// Полная проверка словарей: паритет ключей, плейсхолдеры, пустые
/// значения, кириллица в не-русских локалях и актуальность генерации.
List<L10nIssue> validateArbFiles() {
  final issues = <L10nIssue>[];
  final files = discoverArbFiles();
  if (files.isEmpty) {
    return const [
      L10nIssue(arbDir, 0, 'Не найдены ARB-файлы локализации.'),
    ];
  }

  final templateFile = files.where(
    (file) => _localeFromFileName(file.path) == templateLocale,
  );
  if (templateFile.isEmpty) {
    return const [
      L10nIssue(
        '$arbDir/app_$templateLocale.arb',
        0,
        'Нет файла-шаблона локализации (локаль "$templateLocale").',
      ),
    ];
  }

  final template = ArbCatalog.read(templateFile.first);
  _checkCatalog(template, issues, isTemplate: true);

  for (final file in files) {
    if (file.path == templateFile.first.path) continue;
    final catalog = ArbCatalog.read(file);
    _checkCatalog(catalog, issues, isTemplate: false);
    _checkParity(template, catalog, issues);
    _checkGenerated(catalog, issues);
  }
  _checkGenerated(template, issues);

  return issues;
}

/// Пробегает по всем ключам одного словаря.
void _checkCatalog(
  ArbCatalog catalog,
  List<L10nIssue> issues, {
  required bool isTemplate,
}) {
  if (catalog.locale.isEmpty) {
    issues.add(L10nIssue(catalog.file, 0, 'Не указана локаль @@locale.'));
  }
  for (final entry in catalog.messages.entries) {
    final key = entry.key;
    final value = entry.value;
    if (value.trim().isEmpty) {
      issues.add(
        L10nIssue(
          catalog.file,
          _lineOf(catalog.file, key),
          'Пустой перевод "$key".',
        ),
      );
    }
    if (!isTemplate &&
        !_cyrillicLocales.contains(catalog.locale) &&
        _cyrillic.hasMatch(value)) {
      issues.add(
        L10nIssue(
          catalog.file,
          _lineOf(catalog.file, key),
          'В локали "${catalog.locale}" перевод "$key" содержит '
          'непереведённую кириллицу: «$value».',
        ),
      );
    }
    // Метаданные плейсхолдеров обязательны только в файле-шаблоне:
    // остальные локали берут типы из него.
    if (isTemplate) {
      final declared = _declaredPlaceholders(catalog.raw, key);
      for (final name in _placeholders(value)) {
        if (!declared.contains(name)) {
          issues.add(
            L10nIssue(
              catalog.file,
              _lineOf(catalog.file, key),
              'В "$key" используется плейсхолдер {$name}, но он не объявлен '
              'в "@$key".placeholders.',
            ),
          );
        }
      }
    }
  }
}

/// Сверяет ключи и плейсхолдеры локали с шаблоном.
void _checkParity(
  ArbCatalog template,
  ArbCatalog catalog,
  List<L10nIssue> issues,
) {
  final missing = template.messages.keys
      .where((key) => !catalog.messages.containsKey(key))
      .toList();
  final extra = catalog.messages.keys
      .where((key) => !template.messages.containsKey(key))
      .toList();

  for (final key in missing) {
    issues.add(
      L10nIssue(
        catalog.file,
        _lineOf(catalog.file, key),
        'Нет перевода "$key" для локали "${catalog.locale}". '
        'Добавьте ключ из ${template.file}.',
      ),
    );
  }
  for (final key in extra) {
    issues.add(
      L10nIssue(
        catalog.file,
        _lineOf(catalog.file, key),
        'Ключ "$key" отсутствует в шаблоне ${template.file}.',
      ),
    );
  }

  for (final key in template.messages.keys) {
    final right = catalog.messages[key];
    if (right == null) continue;
    final expected = _placeholders(template.messages[key]!).toList()..sort();
    final actual = _placeholders(right).toList()..sort();
    if (expected.join(',') != actual.join(',')) {
      issues.add(
        L10nIssue(
          catalog.file,
          _lineOf(catalog.file, key),
          'Плейсхолдеры "$key" не совпадают с шаблоном: '
          'ожидалось {${expected.join('}, {')}}, '
          'получено {${actual.join('}, {')}}.',
        ),
      );
    }
  }
}

/// Проверяет, что сгенерированный класс содержит ключ и актуальный текст.
void _checkGenerated(ArbCatalog catalog, List<L10nIssue> issues) {
  final generated = File('$arbDir/app_localizations_${catalog.locale}.dart');
  if (!generated.existsSync()) {
    issues.add(
      L10nIssue(
        generated.path,
        0,
        'Нет сгенерированного класса для локали "${catalog.locale}". '
        'Запустите: flutter gen-l10n.',
      ),
    );
    return;
  }
  final source = generated.readAsStringSync();
  final declarations = <String, int>{};
  for (final match in _generatedDeclarationPattern.allMatches(source)) {
    declarations.putIfAbsent(match.group(1)!, () => match.start);
  }
  final values = <String, String>{};
  for (final match in _generatedLiteralPattern.allMatches(source)) {
    values.putIfAbsent(
      match.group(1)!,
      () => _unescapeDart(match.group(2)!),
    );
  }
  for (final entry in catalog.messages.entries) {
    final key = entry.key;
    final declarationStart = declarations[key];
    if (declarationStart == null) {
      issues.add(
        L10nIssue(
          generated.path,
          0,
          'Ключ "$key" есть в ${catalog.file}, но отсутствует в '
          'сгенерированном классе. Запустите: flutter gen-l10n.',
        ),
      );
      continue;
    }
    if (entry.value.contains('{') || entry.value.contains('\n')) continue;
    final generatedValue = values[key];
    // Многострочная склейка или нестандартная запись — не проверяем.
    if (generatedValue == null) continue;
    if (generatedValue != entry.value) {
      issues.add(
        L10nIssue(
          generated.path,
          _lineAt(source, declarationStart),
          'Сгенерированный текст "$key" устарел. '
          'Запустите: flutter gen-l10n.',
        ),
      );
    }
  }
}

final RegExp _generatedDeclarationPattern =
    RegExp(r'String (?:get )?([A-Za-z_][A-Za-z0-9_]*)\b');

final RegExp _generatedLiteralPattern = RegExp(
  'String (?:get )?([A-Za-z_][A-Za-z0-9_]*)\\b\\s*'
  '(?:=>|\\([^)]*\\)\\s*\\{\\s*return)\\s*'
  '\x27((?:[^\x27\\\\]|\\\\.)*)\x27',
);

String _unescapeDart(String value) {
  final buffer = StringBuffer();
  for (var i = 0; i < value.length; i++) {
    final char = value[i];
    if (char != r'\' || i + 1 >= value.length) {
      buffer.write(char);
      continue;
    }
    final next = value[++i];
    switch (next) {
      case 'n':
        buffer.write('\n');
      case 't':
        buffer.write('\t');
      case 'r':
        buffer.write('\r');
      case r'\':
        buffer.write(r'\');
      case "'":
        buffer.write("'");
      case '"':
        buffer.write('"');
      case r'$':
        buffer.write(r'$');
      default:
        buffer.write(next);
    }
  }
  return buffer.toString();
}

/// Плейсхолдеры вида `{name}` в тексте перевода.
Set<String> _placeholders(String value) => _placeholderPattern
    .allMatches(value)
    .map((match) => match.group(1)!)
    .toSet();

final RegExp _placeholderPattern = RegExp(r'\{([A-Za-z_]\w*)\}');

/// Плейсхолдеры, объявленные в метаданных `@key`.
Set<String> _declaredPlaceholders(Map<String, dynamic> raw, String key) {
  final meta = raw['@$key'];
  if (meta is! Map) return const {};
  final placeholders = meta['placeholders'];
  if (placeholders is! Map) return const {};
  return placeholders.keys.map((name) => name.toString()).toSet();
}

/// Номер строки ключа в ARB (для понятных сообщений).
int _lineOf(String path, String key) {
  final file = File(path);
  if (!file.existsSync()) return 0;
  final lines = file.readAsLinesSync();
  final pattern = RegExp('"$key"\\s*:');
  for (var i = 0; i < lines.length; i++) {
    if (pattern.hasMatch(lines[i])) return i + 1;
  }
  return 0;
}

int _lineAt(String source, int offset) {
  var line = 1;
  for (var i = 0; i < offset && i < source.length; i++) {
    if (source[i] == '\n') line++;
  }
  return line;
}

String? _localeFromFileName(String path) {
  final name = path.replaceAll(r'\', '/').split('/').last;
  final match = RegExp(r'^app_([a-zA-Z_]+)\.arb$').firstMatch(name);
  return match?.group(1);
}

/// Локали, где кириллица — родная письменность (не признак неперевода).
const Set<String> _cyrillicLocales = {'ru', 'kk'};

final RegExp _cyrillic = RegExp('[\u0400-\u04FF]');
