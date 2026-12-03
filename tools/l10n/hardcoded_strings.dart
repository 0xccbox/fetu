import 'dart:io';

import 'l10n_arb.dart';

/// Ищет пользовательские строки, зашитые в код вместо ARB-словаря.
///
/// Проверяются два сценария:
/// 1. Любая кириллица в UI-файлах (`screens/`, `widgets/`, `design_system/`)
///    либо в аргументах, которые отображаются на экране (`label:`, `title:`,
///    `tooltip:`, `Text(...)` и т.п.) — даже если файл лежит в `services/`.
/// 2. Англоязычная «фраза» (два и более слов), переданная в UI-аргумент.
///
/// Технические значения (URL, идентификаторы, `Base64`, `HTTP 204`) не
/// считаются переводом и не блокируют проверку. Осознанное исключение
/// помечается комментарием `// l10n:ignore: причина` в той же строке.
List<L10nIssue> findHardcodedUiStrings({String root = 'lib'}) {
  final issues = <L10nIssue>[];
  final directory = Directory(root);
  if (!directory.existsSync()) return issues;

  final files = directory
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  for (final file in files) {
    final path = _normalize(file.path);
    if (path.contains('/l10n/')) continue;
    if (path.endsWith('.g.dart') || path.endsWith('.freezed.dart')) continue;

    final source = file.readAsStringSync();
    final lines = source.split('\n');
    for (final literal in _DartScanner(source).scan()) {
      final lineText = literal.line > 0 && literal.line <= lines.length
          ? lines[literal.line - 1]
          : '';
      if (lineText.contains('l10n:ignore')) continue;
      if (_isDirective(source, literal.offset)) continue;

      final value = _stripInterpolations(literal.value).trim();
      if (!_hasLetters(value)) continue;

      final uiFile = _isUiPath(path);
      final directText =
          uiFile && _isDirectTextArgument(source, literal.offset);
      final humanArgument =
          uiFile && _isHumanFacingArgument(source, literal.offset);
      final uiArgument =
          directText || humanArgument || _isUiArgument(source, literal.offset);
      final hasCyrillic = _cyrillic.hasMatch(value);
      final untranslatedEnglish = uiFile &&
          uiArgument &&
          !_isTechnicalValue(
            value,
            strict: directText || humanArgument,
          ) &&
          (_looksLikeSentence(value) || directText || humanArgument);

      if (hasCyrillic && (uiFile || uiArgument)) {
        issues.add(
          L10nIssue(
            path,
            literal.line,
            'Текст «$value» не локализован. Добавьте ключ в '
            'lib/l10n/app_ru.arb и app_en.arb, затем используйте '
            'AppLocalizations.of(context)!.key.',
          ),
        );
      } else if (untranslatedEnglish) {
        issues.add(
          L10nIssue(
            path,
            literal.line,
            'Английский текст «$value» не локализован. Добавьте ключ в '
            'lib/l10n/app_ru.arb и app_en.arb (или пометьте техническую '
            'строку // l10n:ignore: причина).',
          ),
        );
      }
    }
  }
  return issues;
}

bool _isUiPath(String path) =>
    path.startsWith('lib/design_system/') ||
    path == 'lib/app.dart' ||
    path.contains('/screens/') ||
    path.contains('/widgets/');

bool _isUiArgument(String source, int offset) {
  final before = _beforeLiteral(source, offset);
  final widget = RegExp(
    r'(?:^|[ (,])(?:const )?(?:Text|SelectableText|RichText|TextSpan)'
    r'(?:\.rich)?\s*\(\s*$',
  );
  final named = RegExp(
    r'(?:^|[ (,])(?:tooltip|hintText|helperText|semanticsLabel|labelText|'
    r'errorText|title|label|message|description|counterText)\s*:\s*$',
  );
  return widget.hasMatch(before) || named.hasMatch(before);
}

/// Строка передаётся прямо в `Text(...)` / `SelectableText(...)`.
bool _isDirectTextArgument(String source, int offset) => RegExp(
      r'(?:^|[ (,])(?:const )?(?:Text|SelectableText|RichText)'
      r'(?:\.rich)?\s*\(\s*$',
    ).hasMatch(_beforeLiteral(source, offset));

/// Аргумент, который видит пользователь: подсказки, заголовки, a11y.
bool _isHumanFacingArgument(String source, int offset) => RegExp(
      r'(?:^|[ (,])(?:tooltip|hintText|helperText|semanticsLabel|labelText|'
      r'errorText|title|message|description|counterText)\s*:\s*$',
    ).hasMatch(_beforeLiteral(source, offset));

String _beforeLiteral(String source, int offset) {
  final start = offset > 240 ? offset - 240 : 0;
  return source.substring(start, offset).replaceAll(RegExp(r'\s+'), ' ');
}

bool _looksLikeSentence(String value) =>
    RegExp(r'[A-Za-z]{2,}[^\S\n]+[A-Za-z]{2,}').hasMatch(value);

/// Технические значения не требуют перевода.
///
/// [strict] — для прямых `Text(...)`/подсказок: одиночное английское слово
/// («Settings») уже считается нарушением, кроме брендов и протоколов.
bool _isTechnicalValue(String value, {required bool strict}) {
  if (RegExp(r'^(?:https?|vpn|ws|wss)://').hasMatch(value)) return true;
  if (value.startsWith('package:')) return true;
  if (_technicalTokens.contains(value)) return true;
  if (!strict && RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(value)) return true;
  if (RegExp(r'^[A-Z0-9 .:/+#&()\-·]+$').hasMatch(value)) return true;
  if (!strict && !value.contains(' ')) return true;
  return false;
}

/// Бренды, протоколы и термины, которые одинаковы в RU/EN.
const Set<String> _technicalTokens = {
  'Fetu',
  'Telegram',
  'Base64',
  'LKG',
  'sing-box',
  'HTTP',
  'HTTPS',
  'DNS',
  'DoH',
  'DoT',
  'TLS',
  'TCP',
  'UDP',
  'VPN',
  'MTU',
  'CIDR',
  'SNI',
  'uTLS',
  'XHTTP',
  'Reality',
  'VLESS',
  'Naive',
  'Mieru',
  'AnyTLS',
  'AWG',
  'HY2',
  'Hysteria 2',
  'AmneziaWG',
};

bool _hasLetters(String value) =>
    RegExp('[A-Za-z\u0400-\u04FF]').hasMatch(value);

String _stripInterpolations(String value) => value
    .replaceAll(RegExp(r'\$\{[^}]*\}'), '')
    .replaceAll(RegExp(r'\$[A-Za-z_]\w*'), '');

bool _isDirective(String source, int offset) {
  final lineStart = source.lastIndexOf('\n', offset - 1) + 1;
  final prefix = source.substring(lineStart, offset).trimLeft();
  return prefix.startsWith('import ') ||
      prefix.startsWith('export ') ||
      prefix.startsWith('part ');
}

String _normalize(String path) => path.replaceAll(r'\', '/');

final RegExp _cyrillic = RegExp('[\u0400-\u04FF]');

/// Один строковый литерал исходника.
class _StringLiteral {
  const _StringLiteral(this.value, this.line, this.offset);

  final String value;
  final int line;
  final int offset;
}

/// Минимальный лексер Dart: собирает строковые литералы и пропускает
/// комментарии, чтобы документация на русском не считалась нарушением.
class _DartScanner {
  _DartScanner(this.source);

  final String source;
  final List<_StringLiteral> literals = [];
  int _index = 0;
  int _line = 1;

  List<_StringLiteral> scan() {
    while (_index < source.length) {
      final char = source[_index];
      if (char == '/' && _peek(1) == '/') {
        _skipLineComment();
      } else if (char == '/' && _peek(1) == '*') {
        _skipBlockComment();
      } else if (_isRawStringStart()) {
        _advance();
        _readString(raw: true);
      } else if (char == "'" || char == '"') {
        _readString(raw: false);
      } else {
        _advance();
      }
    }
    return literals;
  }

  bool _isRawStringStart() {
    if (source[_index] != 'r') return false;
    final next = _peek(1);
    if (next != "'" && next != '"') return false;
    if (_index == 0) return false;
    return !RegExp(r'[A-Za-z0-9_$]').hasMatch(source[_index - 1]);
  }

  void _readString({required bool raw}) {
    final quote = source[_index];
    final triple = _peek(1) == quote && _peek(2) == quote;
    final startLine = _line;
    final startOffset = _index;

    _advance();
    if (triple) {
      _advance();
      _advance();
    }

    final buffer = StringBuffer();
    while (_index < source.length) {
      final char = source[_index];
      if (triple) {
        if (char == quote && _peek(1) == quote && _peek(2) == quote) {
          _advance();
          _advance();
          _advance();
          break;
        }
      } else if (char == quote) {
        _advance();
        break;
      }

      if (!raw && char == r'\') {
        buffer.write(char);
        _advance();
        if (_index < source.length) {
          buffer.write(source[_index]);
          _advance();
        }
        continue;
      }

      if (!raw && char == r'$') {
        final next = _peek(1);
        if (next == '{') {
          buffer.write(r'${');
          _advance();
          _advance();
          _skipInterpolation();
          buffer.write('}');
          continue;
        }
        if (next != null && RegExp(r'[A-Za-z_]').hasMatch(next)) {
          buffer.write(r'$');
          _advance();
          while (_index < source.length &&
              RegExp(r'[A-Za-z0-9_]').hasMatch(source[_index])) {
            buffer.write(source[_index]);
            _advance();
          }
          continue;
        }
      }

      buffer.write(char);
      _advance();
    }

    literals.add(_StringLiteral(buffer.toString(), startLine, startOffset));
  }

  void _skipInterpolation() {
    var depth = 1;
    while (_index < source.length && depth > 0) {
      final char = source[_index];
      if (char == "'" || char == '"') {
        _readString(raw: false);
        continue;
      }
      if (char == '/' && _peek(1) == '/') {
        _skipLineComment();
        continue;
      }
      if (char == '/' && _peek(1) == '*') {
        _skipBlockComment();
        continue;
      }
      if (char == '{') {
        depth++;
      } else if (char == '}') {
        depth--;
        if (depth == 0) {
          _advance();
          break;
        }
      }
      _advance();
    }
  }

  void _skipLineComment() {
    while (_index < source.length && source[_index] != '\n') {
      _advance();
    }
  }

  void _skipBlockComment() {
    var depth = 0;
    while (_index < source.length) {
      if (source[_index] == '/' && _peek(1) == '*') {
        depth++;
        _advance();
        _advance();
        continue;
      }
      if (source[_index] == '*' && _peek(1) == '/') {
        depth--;
        _advance();
        _advance();
        if (depth == 0) return;
        continue;
      }
      _advance();
    }
  }

  String? _peek(int distance) {
    final index = _index + distance;
    return index < source.length ? source[index] : null;
  }

  void _advance() {
    if (_index >= source.length) return;
    if (source[_index] == '\n') _line++;
    _index++;
  }
}
