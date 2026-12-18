/// Пути программ компьютера и маска папки для `process_path_regex`.
///
/// Ядро sing-box-lx сравнивает полный путь исполняемого файла с регулярным
/// выражением Go. Здесь собирается безопасная маска: литеральная папка
/// экранируется, на Windows регистр не важен (`(?i)`), якорь `^` не даёт
/// случайных совпадений внутри чужого пути.
library;

import '../../../core/constants/split_tunnel_constants.dart';

/// Чистые операции с путями Windows/Linux и сборка маски папки.
abstract final class DesktopPathPattern {
  /// Собирает регулярное выражение для списка папок [folders].
  ///
  /// Пустые, корневые и дублирующиеся папки отбрасываются; слишком длинный
  /// список обрезается по [SplitTunnelConstants.maxPathRegexLength].
  static String? build(
    Iterable<String> folders, {
    required bool caseInsensitive,
  }) {
    final normalized = <String>[];
    final seen = <String>{};
    for (final raw in folders) {
      final folder = normalizeFolder(raw);
      if (folder == null) continue;
      final key = caseInsensitive ? folder.toLowerCase() : folder;
      if (seen.add(key)) normalized.add(folder);
    }
    if (normalized.isEmpty) return null;

    final prefix = caseInsensitive ? '(?i)' : '';
    final parts = <String>[];
    for (final folder in normalized) {
      final part = '${escapeLiteral(folder)}${_separatorRegex(folder)}';
      final candidate = '$prefix^(?:${[...parts, part].join('|')})';
      if (candidate.length > SplitTunnelConstants.maxPathRegexLength) break;
      parts.add(part);
    }
    if (parts.isEmpty) return null;
    return '$prefix^(?:${parts.join('|')})';
  }

  /// Экранирует литеральную строку для регулярного выражения Go/Dart.
  static String escapeLiteral(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final char = String.fromCharCode(rune);
      if (r'\.^$*+?()[]{}|'.contains(char)) buffer.write(r'\');
      buffer.write(char);
    }
    return buffer.toString();
  }

  /// Нормализует папку: убирает хвостовые разделители; `null` — корень.
  static String? normalizeFolder(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return null;
    final isWindows =
        value.contains(r'\') || RegExp(r'^[A-Za-z]:').hasMatch(value);
    // Смешанные разделители приводим к одному виду до обрезки хвоста.
    if (isWindows) value = value.replaceAll('/', r'\');
    while (value.length > 1 && (value.endsWith(r'\') || value.endsWith('/'))) {
      if (RegExp(r'^[A-Za-z]:[\\/]$').hasMatch(value)) break;
      value = value.substring(0, value.length - 1);
    }
    if (value == '/' || value == r'\') return null;
    if (RegExp(r'^[A-Za-z]:[\\/]?$').hasMatch(value)) return null;
    return value;
  }

  /// Родительская папка файла [path] (без хвостового разделителя).
  static String? parentFolder(String path) {
    final trimmed = _trimTrailingSeparators(path.trim());
    if (trimmed.isEmpty) return null;
    final index = _lastSeparatorIndex(trimmed);
    if (index <= 0) return null;
    final parent = trimmed.substring(0, index);
    // Корень диска `C:` превращается в `C:\` и отбрасывается как корень.
    if (RegExp(r'^[A-Za-z]:$').hasMatch(parent)) return null;
    return parent;
  }

  /// Базовое имя файла в пути [path] (`steam.exe`).
  static String baseName(String path) {
    final trimmed = _trimTrailingSeparators(path.trim());
    if (trimmed.isEmpty) return '';
    final index = _lastSeparatorIndex(trimmed);
    return index == -1 ? trimmed : trimmed.substring(index + 1);
  }

  /// Лежит ли файл [path] внутри папки [folder] (с учётом вложенности).
  static bool isInsideFolder(
    String path,
    String folder, {
    required bool caseInsensitive,
  }) {
    final cleanFolder = normalizeFolder(folder);
    if (cleanFolder == null) return false;
    var cleanPath = path.trim();
    var cleanRoot = cleanFolder;
    if (cleanRoot.contains(r'\')) {
      cleanPath = cleanPath.replaceAll('/', r'\');
    }
    if (caseInsensitive) {
      cleanPath = cleanPath.toLowerCase();
      cleanRoot = cleanRoot.toLowerCase();
    }
    if (cleanPath == cleanRoot) return true;
    final sep = cleanRoot.contains(r'\') ? r'\' : '/';
    final prefix = cleanRoot.endsWith(sep) ? cleanRoot : '$cleanRoot$sep';
    return cleanPath.startsWith(prefix);
  }

  static String _separatorRegex(String folder) =>
      folder.contains(r'\') ? r'\\' : '/';

  static String _trimTrailingSeparators(String value) {
    var result = value;
    while (
        result.length > 1 && (result.endsWith(r'\') || result.endsWith('/'))) {
      if (RegExp(r'^[A-Za-z]:[\\/]$').hasMatch(result)) break;
      result = result.substring(0, result.length - 1);
    }
    return result;
  }

  static int _lastSeparatorIndex(String value) {
    for (var i = value.length - 1; i >= 0; i--) {
      final unit = value.codeUnitAt(i);
      if (unit == 0x5c || unit == 0x2f) return i; // '\' или '/'
    }
    return -1;
  }
}
