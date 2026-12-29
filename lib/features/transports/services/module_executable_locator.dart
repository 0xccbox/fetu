/// Поиск исполняемого файла внешнего модуля (desktop sidecar / Android jniLibs).
library;

import 'dart:io';

import '../../../core/platform/vpn_method_channel.dart';

/// Возвращает путь к бинарнику модуля или `null`, если он не найден.
typedef ModuleExecutableLocator = Future<String?> Function(String moduleId);

/// desktop ищет бинарники в окружении и рядом с приложением. На Android
/// разрешён только `nativeLibraryDir`: запуск из записываемого каталога
/// запрещён политикой Android 10+ и открывал бы обход этой защиты.
class ModuleExecutableResolver {
  /// Создаёт резолвер; параметры нужны для тестов.
  ModuleExecutableResolver({
    Map<String, String>? environment,
    Future<String?> Function()? nativeLibraryDir,
    List<String>? searchDirectories,
    bool? isAndroid,
  })  : _environment = environment ?? Platform.environment,
        _nativeLibraryDir = nativeLibraryDir,
        _searchDirectories = searchDirectories,
        _isAndroid = isAndroid ?? Platform.isAndroid;

  final Map<String, String> _environment;
  final Future<String?> Function()? _nativeLibraryDir;
  final List<String>? _searchDirectories;
  final bool _isAndroid;

  /// Ищет бинарник [moduleId].
  Future<String?> locate(String moduleId) async {
    if (_isAndroid) {
      final dir = (await _readNativeLibraryDir())?.trim();
      if (dir == null || dir.isEmpty) return null;
      final candidate = '$dir${Platform.pathSeparator}lib$moduleId.so';
      return File(candidate).existsSync() ? candidate : null;
    }

    final envKey = 'FETU_${moduleId.toUpperCase()}_BIN';
    final envPath = _environment[envKey]?.trim();
    if (envPath != null && envPath.isNotEmpty) return envPath;

    final modulesDir = _environment['FETU_MODULES_DIR']?.trim();
    if (modulesDir != null && modulesDir.isNotEmpty) {
      final found = _checkDir(modulesDir, moduleId);
      if (found != null) return found;
    }

    for (final dir in _searchDirectories ?? _defaultDesktopDirs()) {
      final found = _checkDir(dir, moduleId);
      if (found != null) return found;
    }
    return null;
  }

  Future<String?> _readNativeLibraryDir() async {
    final reader = _nativeLibraryDir;
    if (reader != null) return reader();
    try {
      return await VpnMethodChannel.instance.getNativeLibraryDir();
    } catch (_) {
      return null;
    }
  }

  String? _checkDir(String dir, String moduleId) {
    final names = Platform.isWindows
        ? ['$moduleId.exe', moduleId]
        : [moduleId, '$moduleId.exe'];
    for (final name in names) {
      final path = '$dir${Platform.pathSeparator}$name';
      if (File(path).existsSync()) return path;
    }
    return null;
  }

  List<String> _defaultDesktopDirs() {
    final executableDir = File(Platform.resolvedExecutable).parent.path;
    final sep = Platform.pathSeparator;
    return [
      '$executableDir${sep}modules',
      executableDir,
      if (Platform.isLinux) ...['/opt/fetu/app/modules', '/opt/fetu/app'],
      if (Platform.isLinux) ...[
        '/usr/lib/fetu/modules',
        '/usr/local/lib/fetu/modules',
      ],
      if (Platform.isMacOS) ...[
        '$executableDir$sep..${sep}Resources${sep}modules',
        '/Applications/Fetu.app/Contents/Resources/modules',
      ],
      if (Platform.isWindows) '$executableDir${sep}modules',
    ];
  }
}
