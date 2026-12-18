/// Контроллер списка программ компьютера для вкладки «Приложения».
///
/// Загружает установленные программы и запущенные процессы по требованию,
/// объединяет их в «пакеты приложений» и ищет по названию, алиасам и именам
/// процессов (включая раскладку и опечатки).
library;

import 'package:flutter/foundation.dart';

import '../../../core/platform/desktop_apps_channel.dart';
import '../models/desktop_app_entry.dart';
import '../models/split_rule.dart';
import '../services/desktop_app_catalog.dart';
import '../services/desktop_app_resolver.dart';
import '../services/smart_search_matcher.dart';

/// Загружает программы и иконки по требованию (без кэша на диске).
class DesktopAppPickerController extends ChangeNotifier {
  /// Создаёт контроллер; загрузчики переопределяются в тестах.
  DesktopAppPickerController({
    DesktopAppsChannel? channel,
    Future<List<DesktopProgramRecord>> Function()? loadPrograms,
    Future<List<DesktopProcessRecord>> Function()? loadProcesses,
    Future<Uint8List?> Function(String key)? loadIcon,
    DesktopAppResolver? resolver,
  })  : _loadPrograms = loadPrograms ??
            (() => channel != null
                ? channel.listInstalledPrograms()
                : Future<List<DesktopProgramRecord>>.value(
                    const <DesktopProgramRecord>[],
                  )),
        _loadProcesses = loadProcesses ??
            (() => channel != null
                ? channel.listRunningProcesses()
                : Future<List<DesktopProcessRecord>>.value(
                    const <DesktopProcessRecord>[],
                  )),
        _loadIcon = loadIcon ??
            ((key) => channel != null
                ? channel.getProgramIcon(key)
                : Future<Uint8List?>.value(null)),
        _resolver = resolver ?? DesktopAppResolver();

  final Future<List<DesktopProgramRecord>> Function() _loadPrograms;
  final Future<List<DesktopProcessRecord>> Function() _loadProcesses;
  final Future<Uint8List?> Function(String key) _loadIcon;
  final DesktopAppResolver _resolver;

  List<DesktopAppEntry> _apps = const <DesktopAppEntry>[];
  List<DesktopAppEntry> _running = const <DesktopAppEntry>[];
  final Map<String, Future<Uint8List?>> _iconFutures =
      <String, Future<Uint8List?>>{};
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _loadFailed = false;
  bool _showRunning = false;
  bool _disposed = false;
  int _loadGeneration = 0;
  String _searchQuery = '';

  /// Идёт ли загрузка списка программ.
  bool get isLoading => _isLoading;

  /// Была ли уже попытка загрузки (чтобы не сканировать заново при смене вкладки).
  bool get hasLoaded => _hasLoaded;

  /// Последняя загрузка завершилась ошибкой хотя бы одного источника.
  bool get loadFailed => _loadFailed;

  /// Показан ли список запущенных процессов вместо установленных программ.
  bool get showRunning => _showRunning;

  /// Текущая строка поиска.
  String get searchQuery => _searchQuery;

  /// Установленные программы.
  List<DesktopAppEntry> get apps => _apps;

  /// Запущенные процессы, не вошедшие в установленные программы.
  List<DesktopAppEntry> get running => _running;

  /// Отфильтрованные установленные программы.
  List<DesktopAppEntry> get filteredApps => _filter(_apps);

  /// Отфильтрованные запущенные процессы.
  List<DesktopAppEntry> get filteredRunning => _filter(_running);

  List<DesktopAppEntry> _filter(List<DesktopAppEntry> source) {
    final prepared = SmartSearchMatcher.prepare(_searchQuery);
    if (prepared.isEmpty) return List.unmodifiable(source);
    final scored = <({DesktopAppEntry entry, int score})>[];
    for (final entry in source) {
      final score = scoreEntry(entry, prepared);
      if (score > 0) scored.add((entry: entry, score: score));
    }
    scored.sort((a, b) {
      final cmp = b.score.compareTo(a.score);
      return cmp != 0
          ? cmp
          : a.entry.label.toLowerCase().compareTo(b.entry.label.toLowerCase());
    });
    return List.unmodifiable([for (final item in scored) item.entry]);
  }

  /// Релевантность записи [entry] подготовленному запросу [query].
  static int scoreEntry(DesktopAppEntry entry, PreparedSearchQuery query) =>
      SmartSearchMatcher.score(
        query,
        primaryTexts: [entry.label, ...entry.searchTerms],
        secondaryTexts: [
          entry.primaryProcess,
          if (entry.executablePath.isNotEmpty) entry.executablePath,
        ],
      );

  /// Загружает или перезагружает программы и запущенные процессы.
  Future<void> load() async {
    if (_disposed) return;
    final generation = ++_loadGeneration;
    _isLoading = true;
    _loadFailed = false;
    notifyListeners();
    List<DesktopProgramRecord>? programs;
    List<DesktopProcessRecord>? processes;
    try {
      programs = await _guard(_loadPrograms);
      processes = await _guard(_loadProcesses);
      if (_disposed || generation != _loadGeneration) return;
      _loadFailed = programs == null || processes == null;
      final collection = await _resolver.resolve(
        programs: programs ?? const <DesktopProgramRecord>[],
        processes: processes ?? const <DesktopProcessRecord>[],
      );
      if (_disposed || generation != _loadGeneration) return;
      _apps = collection.apps;
      _running = collection.running;
    } on Object {
      if (_disposed || generation != _loadGeneration) return;
      _loadFailed = true;
      if (programs == null && processes == null) {
        _apps = const <DesktopAppEntry>[];
        _running = const <DesktopAppEntry>[];
      }
    } finally {
      if (!_disposed && generation == _loadGeneration) {
        _isLoading = false;
        _hasLoaded = true;
        notifyListeners();
      }
    }
  }

  static Future<T?> _guard<T>(Future<T> Function() task) async {
    try {
      return await task();
    } on Object {
      return null;
    }
  }

  /// Изменяет строку фильтрации.
  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  /// Переключает список «Программы» ↔ «Запущенные».
  void setShowRunning(bool value) {
    if (_showRunning == value) return;
    _showRunning = value;
    notifyListeners();
  }

  /// Запись для сохранённого правила: из загруженных списков или запасная.
  DesktopAppEntry entryForRule(SplitRule rule) {
    final names = SplitRule.splitProcessNames(rule.pattern);
    for (final entry in _apps) {
      if (entry.matchesProcessNames(names)) return entry;
    }
    for (final entry in _running) {
      if (entry.matchesProcessNames(names)) return entry;
    }
    final primary = names.isEmpty ? '' : names.first;
    final preset = DesktopAppCatalog.forProcess(primary);
    final label = preset?.name ?? (primary.isEmpty ? rule.id : primary);
    return DesktopAppEntry(
      id: 'proc:${primary.toLowerCase()}',
      label: label,
      processNames: List.unmodifiable(names),
      pathRegex: rule.pathRegex,
      searchTerms: DesktopAppCatalog.searchTerms(
        preset: preset,
        label: label,
        processNames: names,
      ),
      isKnownApp: preset != null,
    );
  }

  /// Возвращает кэшированный future PNG-иконки для [iconKey].
  ///
  /// Неудачный результат не кэшируется навсегда: при следующем показе
  /// строки иконку можно запросить повторно.
  Future<Uint8List?> iconFor(String? iconKey) {
    if (iconKey == null || iconKey.isEmpty) {
      return Future<Uint8List?>.value(null);
    }
    final cached = _iconFutures[iconKey];
    if (cached != null) return cached;
    final future = _loadIcon(iconKey).then<Uint8List?>(
      (bytes) {
        if (bytes == null || bytes.isEmpty) _iconFutures.remove(iconKey);
        return bytes;
      },
      onError: (Object _) {
        _iconFutures.remove(iconKey);
        return null;
      },
    );
    _iconFutures[iconKey] = future;
    return future;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
