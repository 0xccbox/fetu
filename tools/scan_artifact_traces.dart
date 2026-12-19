// Ищет личные следы автора в уже собранных файлах (APK/AAB/exe/
// fetu-service/архивах). Сами шаблоны в репозиторий не кладутся: они приходят
// из переменной окружения TRACE_PATTERNS (GitHub Secret), по одному в строке.
//
// Запуск:
//   dart run tools/scan_artifact_traces.dart <файл или каталог> [...]
//
// Найденные строки не печатаются — только номер шаблона и путь, чтобы секрет
// не попал в лог CI. Код возврата 1 при находке, 0 при чистоте или если
// TRACE_PATTERNS не задан (проверка тогда пропускается с предупреждением).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

Future<void> main(List<String> args) async {
  final patterns = _readPatterns();
  if (patterns.isEmpty) {
    stdout.writeln(
      'TRACE_PATTERNS не задан — проверка артефактов на личные следы '
      'пропущена. Задайте список строк (по одной в строке) в секрете или '
      'переменной окружения TRACE_PATTERNS.',
    );
    exit(0);
  }
  if (args.isEmpty) {
    stderr.writeln(
      'Использование: dart run tools/scan_artifact_traces.dart '
      '<файл или каталог> [...]',
    );
    exit(64);
  }

  final scanner = _TraceScanner(patterns);
  final missing = <String>[];
  for (final path in args) {
    final type = FileSystemEntity.typeSync(path);
    if (type == FileSystemEntityType.notFound) {
      missing.add(path);
      continue;
    }
    if (type == FileSystemEntityType.directory) {
      await scanner.scanDirectory(Directory(path));
    } else {
      await scanner.scanFile(File(path), path);
    }
  }

  if (missing.isNotEmpty) {
    stderr.writeln('Не найдены пути для проверки: ${missing.join(', ')}');
    exit(66);
  }
  if (scanner.findings.isEmpty) {
    stdout.writeln(
      'Следов из TRACE_PATTERNS не найдено (шаблонов: ${patterns.length}, '
      'файлов проверено: ${scanner.filesScanned}).',
    );
    exit(0);
  }
  stderr.writeln(
    'Найдены следы из TRACE_PATTERNS (${scanner.findings.length}):',
  );
  for (final finding in scanner.findings) {
    stderr.writeln(
      '  - ${finding.path} → шаблон #${finding.patternIndex + 1} '
      '(${finding.encoding})',
    );
  }
  exit(1);
}

List<String> _readPatterns() {
  final raw = Platform.environment['TRACE_PATTERNS'] ?? '';
  final seen = <String>{};
  final patterns = <String>[];
  for (final line in raw.split(RegExp(r'\r?\n'))) {
    final value = line.trim();
    // Слишком короткие строки дают ложные срабатывания в любых бинарниках.
    if (value.length < 3) continue;
    if (seen.add(value)) patterns.add(value);
  }
  return patterns;
}

class _Finding {
  _Finding(this.path, this.patternIndex, this.encoding);

  final String path;
  final int patternIndex;
  final String encoding;
}

class _Needle {
  _Needle(this.value, int index) {
    final utf8Bytes = utf8.encode(value);
    utf8Text = latin1.decode(utf8Bytes);
    final utf16Bytes = BytesBuilder(copy: false);
    for (final unit in value.codeUnits) {
      utf16Bytes
        ..addByte(unit & 0xff)
        ..addByte((unit >> 8) & 0xff);
    }
    utf16Text = latin1.decode(utf16Bytes.takeBytes());
  }

  final String value;
  late final String utf8Text;
  late final String utf16Text;
}

class _TraceScanner {
  _TraceScanner(this.patterns)
      : _needles = [
          for (var i = 0; i < patterns.length; i++) _Needle(patterns[i], i),
        ];

  final List<String> patterns;
  final List<_Needle> _needles;
  final List<_Finding> findings = <_Finding>[];
  final Set<String> _reported = <String>{};
  int filesScanned = 0;

  Future<void> scanDirectory(Directory directory) async {
    final entries = directory.listSync(recursive: true, followLinks: false)
      ..sort((a, b) => a.path.compareTo(b.path));
    for (final entry in entries) {
      if (entry is File) await scanFile(entry, entry.path);
    }
  }

  Future<void> scanFile(File file, String label) async {
    filesScanned++;
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } on Object catch (error) {
      stdout.writeln(
        'Пропущен файл $label (${error.runtimeType})',
      );
      return;
    }
    final lower = label.toLowerCase();
    if (lower.endsWith('.zip') ||
        lower.endsWith('.apk') ||
        lower.endsWith('.aab') ||
        lower.endsWith('.jar')) {
      if (_scanZip(bytes, label)) return;
    } else if (lower.endsWith('.tar.gz') || lower.endsWith('.tgz')) {
      if (_scanTarGz(bytes, label)) return;
    }
    _scanBytes(bytes, label);
  }

  bool _scanZip(Uint8List bytes, String label) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: false);
    } on Object {
      return false;
    }
    for (final entry in archive) {
      if (!entry.isFile) continue;
      final entryLabel = '$label!${entry.name}';
      _scanName(entry.name, entryLabel);
      final content = entry.content;
      if (content is List<int>) {
        _scanBytes(Uint8List.fromList(content), entryLabel);
      }
    }
    return true;
  }

  bool _scanTarGz(Uint8List bytes, String label) {
    final Archive archive;
    try {
      final tarBytes = gzip.decode(bytes);
      archive = TarDecoder().decodeBytes(tarBytes);
    } on Object {
      return false;
    }
    for (final entry in archive) {
      if (!entry.isFile) continue;
      final entryLabel = '$label!${entry.name}';
      _scanName(entry.name, entryLabel);
      final content = entry.content;
      if (content is List<int>) {
        _scanBytes(Uint8List.fromList(content), entryLabel);
      }
    }
    return true;
  }

  void _scanName(String name, String label) {
    for (var i = 0; i < _needles.length; i++) {
      if (name.contains(_needles[i].value)) {
        _report(label, i, 'имя файла');
      }
    }
  }

  void _scanBytes(Uint8List bytes, String label) {
    if (bytes.isEmpty) return;
    final haystack = latin1.decode(bytes);
    for (var i = 0; i < _needles.length; i++) {
      final needle = _needles[i];
      if (haystack.contains(needle.utf8Text)) {
        _report(label, i, 'UTF-8');
      } else if (haystack.contains(needle.utf16Text)) {
        _report(label, i, 'UTF-16LE');
      }
    }
  }

  void _report(String path, int index, String encoding) {
    final key = '$path|$index|$encoding';
    if (!_reported.add(key)) return;
    findings.add(_Finding(path, index, encoding));
  }
}
