/// Контроллер загрузки и фильтрации Android-приложений для Split Tunneling.
library;

import 'package:flutter/foundation.dart';

import '../../../core/platform/android_shell_channel.dart';
import '../services/smart_search_matcher.dart';
import '../services/smart_service_catalog.dart';

/// Загружает установленные приложения по требованию (без сохранения кэша на диск).
class AppPickerController extends ChangeNotifier {
  /// Создаёт контроллер; [loadApps] и [loadIcon] переопределяются в тестах.
  AppPickerController({
    AndroidShellChannel? shell,
    Future<List<InstalledAppInfo>> Function({bool includeSystem})? loadApps,
    Future<Uint8List?> Function(String packageName)? loadIcon,
  })  : _loadApps = loadApps ??
            (({bool includeSystem = false}) => shell != null
                ? shell.getInstalledApps(includeSystem: includeSystem)
                : Future<List<InstalledAppInfo>>.value(
                    const <InstalledAppInfo>[],
                  )),
        _loadIcon = loadIcon ??
            ((pkg) => shell != null
                ? shell.getAppIcon(pkg)
                : Future<Uint8List?>.value(null));

  final Future<List<InstalledAppInfo>> Function({bool includeSystem}) _loadApps;
  final Future<Uint8List?> Function(String packageName) _loadIcon;

  List<InstalledAppInfo> _apps = const <InstalledAppInfo>[];
  final Map<String, InstalledAppInfo> _knownApps = <String, InstalledAppInfo>{};
  final Map<String, Future<Uint8List?>> _iconFutures =
      <String, Future<Uint8List?>>{};
  bool _includeSystem = false;
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _loadFailed = false;
  String _searchQuery = '';
  bool _disposed = false;
  int _loadGeneration = 0;

  /// Идёт ли загрузка списка приложений.
  bool get isLoading => _isLoading;

  /// Была ли уже попытка загрузки (для переиспользования между вкладками).
  bool get hasLoaded => _hasLoaded;

  /// Последняя загрузка не удалась.
  bool get loadFailed => _loadFailed;

  /// Включён ли показ только системных компонентов (отдельно от обычных).
  bool get includeSystem => _includeSystem;

  /// Текущая строка поиска.
  String get searchQuery => _searchQuery;

  /// Загруженный список приложений.
  List<InstalledAppInfo> get apps => _apps;

  /// Возвращает известные метаданные приложения даже при смене фильтра «Мои/Системные».
  InstalledAppInfo? appInfoFor(String packageName) => _knownApps[packageName];

  /// Пополняет кэш метаданных (например, системными именами без переключения списка).
  void mergeKnownApps(Iterable<InstalledAppInfo> apps) {
    var added = false;
    for (final app in apps) {
      if (_knownApps[app.packageName] != app) {
        _knownApps[app.packageName] = app;
        added = true;
      }
    }
    if (added && !_disposed) notifyListeners();
  }

  /// Отфильтрованный список: отдельно обычные (`!isSystem`) или системные (`isSystem`),
  /// с умным двуязычным/нечётким поиском по названию, алиасам и раскладке.
  List<InstalledAppInfo> get filteredApps {
    final scoped = _apps.where((app) => app.isSystem == _includeSystem);
    final prepared = SmartSearchMatcher.prepare(_searchQuery);
    if (prepared.isEmpty) return List.unmodifiable(scoped);
    final scored = <({InstalledAppInfo app, int score})>[];
    for (final app in scoped) {
      final score = scoreAppMatch(app, prepared);
      if (score > 0) scored.add((app: app, score: score));
    }
    scored.sort((a, b) {
      final cmp = b.score.compareTo(a.score);
      return cmp != 0 ? cmp : a.app.label.compareTo(b.app.label);
    });
    return List.unmodifiable([for (final item in scored) item.app]);
  }

  /// Релевантность приложения [app] подготовленному поисковому запросу [query].
  static int scoreAppMatch(
    InstalledAppInfo app,
    PreparedSearchQuery query,
  ) =>
      SmartSearchMatcher.score(
        query,
        primaryTexts: [
          app.label,
          ...SmartServiceCatalog.extraSearchTermsForApp(
            app.packageName,
            app.label,
          ),
        ],
        secondaryTexts: [app.packageName],
      );

  /// Загружает или перезагружает список установленных приложений.
  Future<void> load() async {
    if (_disposed) return;
    final gen = ++_loadGeneration;
    _isLoading = true;
    _loadFailed = false;
    notifyListeners();
    try {
      final result = await _loadApps(includeSystem: _includeSystem);
      if (_disposed || gen != _loadGeneration) return;
      _apps = result;
      for (final app in result) {
        _knownApps[app.packageName] = app;
      }
    } on Object {
      if (_disposed || gen != _loadGeneration) return;
      _loadFailed = true;
    } finally {
      if (!_disposed && gen == _loadGeneration) {
        _isLoading = false;
        _hasLoaded = true;
        notifyListeners();
      }
    }
  }

  /// Изменяет строку фильтрации.
  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  /// Переключает отображение системных приложений.
  Future<void> setIncludeSystem(bool value) async {
    if (_includeSystem == value) return;
    _includeSystem = value;
    await load();
  }

  /// Возвращает кэшированный future PNG-иконки для [packageName].
  ///
  /// Ошибка или пустой ответ не закрепляются в кэше навсегда.
  Future<Uint8List?> iconFor(String packageName) {
    final cached = _iconFutures[packageName];
    if (cached != null) return cached;
    final future = _loadIcon(packageName).then<Uint8List?>(
      (bytes) {
        if (bytes == null || bytes.isEmpty) _iconFutures.remove(packageName);
        return bytes;
      },
      onError: (Object _) {
        _iconFutures.remove(packageName);
        return null;
      },
    );
    _iconFutures[packageName] = future;
    return future;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
