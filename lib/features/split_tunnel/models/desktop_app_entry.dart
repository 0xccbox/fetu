/// Программа компьютера для вкладки «Приложения» (Windows/Linux).
///
/// Объединяет установленную программу, её известные процессы и маску папки:
/// одно правило покрывает саму программу, её службы, обновления и игры.
library;

import 'package:meta/meta.dart';

/// Описание программы компьютера для списка и правила.
@immutable
class DesktopAppEntry {
  /// Создаёт запись программы.
  const DesktopAppEntry({
    required this.id,
    required this.label,
    required this.processNames,
    this.executablePath = '',
    this.pathRegex,
    this.iconKey,
    this.searchTerms = const <String>[],
    this.isRunning = false,
    this.isKnownApp = true,
  });

  /// Стабильный ключ строки списка (`proc:steam.exe`).
  final String id;

  /// Отображаемое название (`Steam`).
  final String label;

  /// Основное имя процесса и связанные процессы (`steam.exe`, ...).
  final List<String> processNames;

  /// Полный путь к исполняемому файлу (пустой для правила без установленной программы).
  final String executablePath;

  /// Маска папки программы для `process_path_regex` (может отсутствовать).
  final String? pathRegex;

  /// Ключ иконки для нативного загрузчика.
  final String? iconKey;

  /// Дополнительные слова для поиска (алиасы, бренд, синонимы).
  final List<String> searchTerms;

  /// Запущена ли программа сейчас (для раздела «Запущенные»).
  final bool isRunning;

  /// Известна ли программа каталогу или списку установленных (а не случайный процесс).
  final bool isKnownApp;

  /// Основное имя процесса (первое в [processNames]).
  String get primaryProcess => processNames.isEmpty ? '' : processNames.first;

  /// Есть ли маска папки программы.
  bool get hasFolder => pathRegex != null && pathRegex!.isNotEmpty;

  /// Покрывает ли запись хотя бы один из процессов [names] (без учёта регистра).
  bool matchesProcessNames(Iterable<String> names) {
    final own = {for (final name in processNames) name.toLowerCase()};
    for (final name in names) {
      if (own.contains(name.trim().toLowerCase())) return true;
    }
    return false;
  }

  /// Копия записи с заменёнными полями.
  DesktopAppEntry copyWith({
    String? id,
    String? label,
    List<String>? processNames,
    String? executablePath,
    String? pathRegex,
    bool clearPathRegex = false,
    String? iconKey,
    List<String>? searchTerms,
    bool? isRunning,
    bool? isKnownApp,
  }) =>
      DesktopAppEntry(
        id: id ?? this.id,
        label: label ?? this.label,
        processNames: processNames ?? this.processNames,
        executablePath: executablePath ?? this.executablePath,
        pathRegex: clearPathRegex ? null : (pathRegex ?? this.pathRegex),
        iconKey: iconKey ?? this.iconKey,
        searchTerms: searchTerms ?? this.searchTerms,
        isRunning: isRunning ?? this.isRunning,
        isKnownApp: isKnownApp ?? this.isKnownApp,
      );

  @override
  bool operator ==(Object other) =>
      other is DesktopAppEntry &&
      other.id == id &&
      other.label == label &&
      other.executablePath == executablePath &&
      other.pathRegex == pathRegex &&
      other.iconKey == iconKey &&
      other.isRunning == isRunning &&
      other.isKnownApp == isKnownApp &&
      _listEquals(other.processNames, processNames) &&
      _listEquals(other.searchTerms, searchTerms);

  @override
  int get hashCode => Object.hash(
        id,
        label,
        executablePath,
        pathRegex,
        iconKey,
        isRunning,
        isKnownApp,
        Object.hashAll(processNames),
        Object.hashAll(searchTerms),
      );

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Результат сканирования: установленные программы и отдельный список
/// запущенных процессов, не вошедших в установленные программы.
@immutable
class DesktopAppCollection {
  /// Создаёт снимок списка программ.
  const DesktopAppCollection({
    required this.apps,
    required this.running,
  });

  /// Установленные программы (с иконками и масками папок).
  final List<DesktopAppEntry> apps;

  /// Запущенные процессы, которых нет среди установленных программ.
  final List<DesktopAppEntry> running;

  /// Пустой снимок.
  static const empty = DesktopAppCollection(
    apps: <DesktopAppEntry>[],
    running: <DesktopAppEntry>[],
  );
}
