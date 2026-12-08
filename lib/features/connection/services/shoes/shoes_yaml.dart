/// Минимальный детерминированный эмиттер YAML для конфигурации shoes.
///
/// Почему не `package:yaml`: он не входит в прямые зависимости `pubspec.yaml`,
/// а добавлять зависимости ради dev-флаги нельзя (AGENTS.md §6). Эмиттер
/// пишет только блочный стиль — так же, как валидные примеры shoes. Правила
/// shoes всегда блочные (`conditions:` → `all:` → список), потому что
/// встроенная форма `{network: udp, protocol: [...]}` не парсится в TUN.
///
/// Поддерживает `Map`, `List`, `String`, `int`, `bool` и [ShoesRawScalar]
/// (строка без кавычек — для плейсхолдеров, которые заменяет нативный слой).
library;

import 'dart:convert';

/// Скаляр, который эмиттер пишет в YAML как есть, без кавычек.
///
/// Используется для `device_fd`: Dart подставляет токен, нативный слой
/// заменяет его числом до передачи конфига в ядро.
class ShoesRawScalar {
  const ShoesRawScalar(this.text);

  /// Текст, который попадёт в YAML без изменений.
  final String text;

  @override
  String toString() => text;
}

/// Детерминированный YAML-эмиттер (блочный стиль, 2 пробела).
abstract final class ShoesYaml {
  /// Кодирует [root] (обычно `List<Map>`) в YAML-строку.
  static String encode(Object? root) {
    final out = StringBuffer();
    _node(out, root, 0, '');
    return out.toString();
  }

  /// Пишет [value] на строке с отступом [indent]; [first] — префикс первой
  /// строки (пусто для обычной строки, `'- '`, когда узел — элемент списка).
  static void _node(StringBuffer out, Object? value, int indent, String first) {
    if (value is Map) {
      _mapping(out, value, indent, first);
    } else if (value is List) {
      _sequence(out, value, indent, first);
    } else {
      out.write(first);
      out.write(_scalar(value));
      out.write('\n');
    }
  }

  static void _mapping(
    StringBuffer out,
    Map<dynamic, dynamic> map,
    int indent,
    String first,
  ) {
    final pad = ' ' * indent;
    final entries = map.entries.where((e) => e.value != null).toList();
    if (entries.isEmpty) {
      out.write(first);
      out.write('{}\n');
      return;
    }
    var prefix = first;
    for (final entry in entries) {
      final value = entry.value;
      final key = '$prefix${_key(entry.key)}:';
      prefix = pad;
      if (value is Map) {
        if (value.isEmpty) {
          out.write('$key {}\n');
        } else {
          out.write('$key\n');
          _mapping(out, value, indent + 2, '$pad  ');
        }
      } else if (value is List) {
        if (value.isEmpty) {
          out.write('$key []\n');
        } else {
          out.write('$key\n');
          _sequence(out, value, indent + 2, '$pad  - ');
        }
      } else {
        out.write('$key ${_scalar(value)}\n');
      }
    }
  }

  static void _sequence(
    StringBuffer out,
    List<dynamic> list,
    int indent,
    String first,
  ) {
    final pad = ' ' * indent;
    if (list.isEmpty) {
      out.write(first);
      out.write('[]\n');
      return;
    }
    var prefix = first;
    for (final item in list) {
      if (item is Map) {
        _mapping(out, item, indent + 2, prefix.isEmpty ? '- ' : prefix);
      } else if (item is List) {
        _sequence(out, item, indent + 2, prefix.isEmpty ? '- ' : prefix);
      } else {
        out.write(prefix.isEmpty ? '- ' : prefix);
        out.write(_scalar(item));
        out.write('\n');
      }
      prefix = '$pad- ';
    }
  }

  static final RegExp _plainScalar = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._/@+-]*$');
  static final RegExp _numericLike = RegExp(
    r'^(?:[-+]?(\d+\.?\d*|\.\d+)([eE][-+]?\d+)?|0[xob][0-9a-f]+)$',
    caseSensitive: false,
  );
  static const Set<String> _yamlKeywords = {
    'true',
    'false',
    'null',
    'yes',
    'no',
    'on',
    'off',
    '~',
  };

  static String _scalar(Object? value) {
    if (value == null) return 'null';
    if (value is ShoesRawScalar) return value.text;
    if (value is bool || value is num) return value.toString();
    final text = value.toString();
    final plain = _plainScalar.hasMatch(text) &&
        !_numericLike.hasMatch(text) &&
        !_yamlKeywords.contains(text.toLowerCase());
    return plain ? text : jsonEncode(text);
  }

  static String _key(Object? key) {
    final text = key.toString();
    if (!_plainScalar.hasMatch(text)) {
      throw ArgumentError.value(
        key,
        'key',
        'YAML key must be a plain identifier',
      );
    }
    return text;
  }
}
