/// Контроллер загрузки и фильтрации Android-приложений для Split Tunneling.
library;

import 'package:flutter/foundation.dart';

import '../../../core/platform/android_shell_channel.dart';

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
  final Map<String, Future<Uint8List?>> _iconFutures =
      <String, Future<Uint8List?>>{};
  bool _includeSystem = false;
  bool _isLoading = false;
  String _searchQuery = '';
  bool _disposed = false;
  int _loadGeneration = 0;

  /// Идёт ли загрузка списка приложений.
  bool get isLoading => _isLoading;

  /// Включён ли показ системных приложений.
  bool get includeSystem => _includeSystem;

  /// Текущая строка поиска.
  String get searchQuery => _searchQuery;

  /// Загруженный список приложений.
  List<InstalledAppInfo> get apps => _apps;

  /// Отфильтрованный по [searchQuery] список приложений.
  List<InstalledAppInfo> get filteredApps {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _apps;
    return List.unmodifiable(
      _apps.where(
        (app) =>
            app.label.toLowerCase().contains(q) ||
            app.packageName.toLowerCase().contains(q),
      ),
    );
  }

  /// Загружает или перезагружает список установленных приложений.
  Future<void> load() async {
    if (_disposed) return;
    final gen = ++_loadGeneration;
    _isLoading = true;
    notifyListeners();
    try {
      final result = await _loadApps(includeSystem: _includeSystem);
      if (_disposed || gen != _loadGeneration) return;
      _apps = result;
    } on Object {
      if (_disposed || gen != _loadGeneration) return;
      _apps = const <InstalledAppInfo>[];
    } finally {
      if (!_disposed && gen == _loadGeneration) {
        _isLoading = false;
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
  Future<Uint8List?> iconFor(String packageName) =>
      _iconFutures.putIfAbsent(packageName, () => _loadIcon(packageName));

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
