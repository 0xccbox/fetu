/// Объединяет установленные программы и запущенные процессы в «пакеты
/// приложений»: человеческое имя, иконка, связанные процессы и маска папки.
///
/// Для Steam дополнительно читаются папки библиотек из `libraryfolders.vdf`,
/// чтобы правило покрывало игры и на других дисках.
library;

import 'dart:io';

import '../../../core/constants/split_tunnel_constants.dart';
import '../../../core/platform/desktop_apps_channel.dart';
import '../models/desktop_app_entry.dart';
import 'desktop_app_catalog.dart';
import 'desktop_path_pattern.dart';

/// Чтение текстового файла (подменяется в тестах).
typedef DesktopTextReader = Future<String?> Function(String path);

/// Сканер программ и процессов компьютера в записи для UI.
class DesktopAppResolver {
  /// Создаёт резолвер; параметры переопределяются в тестах.
  DesktopAppResolver({
    bool? caseInsensitivePaths,
    String? homeDirectory,
    DesktopTextReader? readTextFile,
  })  : caseInsensitivePaths = caseInsensitivePaths ?? Platform.isWindows,
        _homeDirectory = homeDirectory ?? _defaultHome(),
        _readTextFile = readTextFile ?? _defaultReadText;

  /// Регистр путей не важен (Windows).
  final bool caseInsensitivePaths;
  final String? _homeDirectory;
  final DesktopTextReader _readTextFile;

  static final RegExp _noiseProgram = RegExp(
    r'^(?:unins.*|uninstall.*|setup.*|.*setup\.exe|update\.exe|updater.*|'
    r'.*updater\.exe|crash.*|.*reporter\.exe|readme.*|help.*|website.*|'
    r'eula.*|license.*|vcredist.*|vc_redist.*|dxsetup.*|dotnet.*|'
    r'msiexec.*|rundll32.*|windowsdesktop-runtime.*|winsdksetup.*|'
    r'.*redistributable.*|.*-(?:amd64|x64|x86)\.exe)$',
    caseSensitive: false,
  );

  static final RegExp _squirrelFolder = RegExp(
    r'^app-\d',
    caseSensitive: false,
  );

  static const Set<String> _ownProcesses = <String>{
    'fetu.exe',
    'fetu',
    'sing-box.exe',
    'sing-box',
    'fetu-service.exe',
    'fetu-service',
  };

  static const Set<String> _pseudoProcesses = <String>{
    'system',
    'system idle process',
    'registry',
    'memcompression',
    'secure system',
    'idle',
  };

  /// Собирает список установленных программ и запущенных процессов.
  Future<DesktopAppCollection> resolve({
    required List<DesktopProgramRecord> programs,
    required List<DesktopProcessRecord> processes,
  }) async {
    final builders = <String, _AppBuilder>{};

    for (final program in programs) {
      final exe = program.executablePath.trim();
      final primary = DesktopPathPattern.baseName(exe);
      if (primary.isEmpty || _isIgnoredProgram(primary, exe)) continue;
      final preset = DesktopAppCatalog.forProcess(primary);
      final label = program.label.trim().isNotEmpty
          ? program.label.trim()
          : (preset?.name ?? primary);
      final key = primary.toLowerCase();
      final existing = builders[key];
      if (existing == null) {
        builders[key] = _AppBuilder(
          primary: primary,
          label: label,
          executablePath: exe,
          iconKey: program.iconKey ?? exe,
          preset: preset,
        );
      } else {
        existing.absorbInstalled(label, exe, program.iconKey);
      }
    }

    final runningByKey = <String, DesktopProcessRecord>{};
    for (final process in processes) {
      final exe = process.executablePath.trim();
      final primary = process.name.trim().isNotEmpty
          ? process.name.trim()
          : DesktopPathPattern.baseName(exe);
      if (primary.isEmpty || _isIgnoredProcess(primary, exe)) continue;
      final key = primary.toLowerCase();
      final previous = runningByKey[key];
      if (previous == null ||
          (previous.executablePath.isEmpty && exe.isNotEmpty)) {
        runningByKey[key] = process;
      }
      final builder = builders[key];
      if (builder != null) {
        builder.isRunning = true;
        if (builder.executablePath.isEmpty && exe.isNotEmpty) {
          builder.executablePath = exe;
        }
        if (builder.iconKey == null && exe.isNotEmpty) builder.iconKey = exe;
      }
    }

    // Помощники из той же папки установленной программы (только один уровень)
    // и признак «программа запущена» для любого процесса внутри её папки.
    for (final builder in builders.values) {
      final folder = DesktopPathPattern.parentFolder(builder.executablePath);
      if (folder == null) continue;
      final root = _installRoot(builder.executablePath) ?? folder;
      for (final process in runningByKey.values) {
        final path = process.executablePath.trim();
        if (path.isEmpty) continue;
        final insideRoot = DesktopPathPattern.isInsideFolder(
          path,
          root,
          caseInsensitive: caseInsensitivePaths,
        );
        if (!insideRoot) continue;
        builder.isRunning = true;
        final parent = DesktopPathPattern.parentFolder(path);
        if (parent != null && _sameFolder(parent, folder)) {
          builder.addDiscoveredName(DesktopPathPattern.baseName(path));
        }
      }
    }

    final apps = <DesktopAppEntry>[];
    for (final builder in builders.values) {
      apps.add(await _buildEntry(builder, isKnownApp: true));
    }
    apps.sort(_byLabel);

    final covered = <String>{
      for (final app in apps)
        for (final name in app.processNames) name.toLowerCase(),
    };
    final installedKeys = builders.keys.toSet();
    final running = <DesktopAppEntry>[];
    for (final entry in runningByKey.entries) {
      if (installedKeys.contains(entry.key) || covered.contains(entry.key)) {
        continue;
      }
      final process = entry.value;
      final primary = process.name.trim().isNotEmpty
          ? process.name.trim()
          : DesktopPathPattern.baseName(process.executablePath.trim());
      if (primary.isEmpty) continue;
      final preset = DesktopAppCatalog.forProcess(primary);
      final description = process.description?.trim() ?? '';
      final label =
          preset?.name ?? (description.isNotEmpty ? description : primary);
      final builder = _AppBuilder(
        primary: primary,
        label: label,
        executablePath: process.executablePath.trim(),
        preset: preset,
        isRunning: true,
      );
      running.add(await _buildEntry(builder, isKnownApp: preset != null));
    }
    running.sort(_byLabel);

    return DesktopAppCollection(
      apps: List.unmodifiable(apps),
      running: List.unmodifiable(running),
    );
  }

  /// Достаёт пути библиотек из `libraryfolders.vdf` (значения `"path"`).
  static List<String> parseVdfLibraryPaths(String text) {
    final result = <String>[];
    final regex = RegExp(r'"path"\s+"([^"]+)"');
    for (final match in regex.allMatches(text)) {
      final raw = match.group(1)!.replaceAll(r'\\', r'\').trim();
      if (raw.isNotEmpty) result.add(raw);
    }
    return result;
  }

  Future<DesktopAppEntry> _buildEntry(
    _AppBuilder builder, {
    required bool isKnownApp,
  }) async {
    final preset = builder.preset;
    final names = _mergeProcessNames([
      builder.primary,
      ...?preset?.processNames,
      ...builder.extraNames,
    ]);
    final folders = await _foldersFor(builder.executablePath, preset);
    final pathRegex = DesktopPathPattern.build(
      folders,
      caseInsensitive: caseInsensitivePaths,
    );
    final label = builder.label.trim().isNotEmpty
        ? builder.label.trim()
        : (preset?.name ?? builder.primary);
    return DesktopAppEntry(
      id: 'proc:${builder.primary.toLowerCase()}',
      label: label,
      processNames: names,
      executablePath: builder.executablePath,
      pathRegex: pathRegex,
      iconKey: builder.iconKey,
      searchTerms: DesktopAppCatalog.searchTerms(
        preset: preset,
        label: label,
        processNames: names,
      ),
      isRunning: builder.isRunning,
      isKnownApp: isKnownApp,
    );
  }

  Future<List<String>> _foldersFor(
    String exePath,
    DesktopAppPreset? preset,
  ) async {
    final root = _installRoot(exePath);
    if (root == null) return const <String>[];
    final folders = <String>[
      if (!_isSharedFolder(root)) root,
    ];
    if (preset?.id == 'steam') {
      for (final library in await _steamLibraryFolders(root)) {
        if (!_isSharedFolder(library)) folders.add(library);
      }
    }
    return folders;
  }

  /// Общие папки, маска которых накрыла бы чужие программы.
  ///
  /// Например, `/usr/bin` или `C:\Program Files`: для таких программ маска
  /// папки не строится, правило работает по именам процессов.
  bool _isSharedFolder(String folder) {
    final normalized = DesktopPathPattern.normalizeFolder(folder);
    if (normalized == null) return true;
    if (caseInsensitivePaths) {
      final lower = normalized.toLowerCase();
      const shared = <String>{
        r'c:\program files',
        r'c:\program files (x86)',
        r'c:\program files\common files',
        r'c:\program files (x86)\common files',
        r'c:\windows',
        r'c:\programdata',
        r'c:\users',
      };
      if (shared.contains(lower)) return true;
      if (RegExp(r'^[a-z]:\\users\\[^\\]+$').hasMatch(lower)) return true;
      if (RegExp(r'^[a-z]:\\users\\[^\\]+\\appdata(\\[^\\]+)?$')
          .hasMatch(lower)) {
        return true;
      }
      if (RegExp(r'^[a-z]:\\users\\[^\\]+\\(desktop|downloads|documents)$')
          .hasMatch(lower)) {
        return true;
      }
      if (lower.startsWith('c:\\windows\\') ||
          lower.contains(r'\windowsapps')) {
        return true;
      }
      return false;
    }
    const unixShared = <String>{
      '/usr',
      '/usr/bin',
      '/usr/sbin',
      '/usr/lib',
      '/usr/lib64',
      '/usr/local',
      '/usr/local/bin',
      '/usr/share',
      '/bin',
      '/sbin',
      '/lib',
      '/lib64',
      '/opt',
      '/snap',
      '/snap/bin',
      '/var',
      '/tmp',
      '/etc',
      '/home',
      '/root',
      '/run',
    };
    if (unixShared.contains(normalized)) return true;
    if (normalized.startsWith('/snap/')) return true;
    if (RegExp(r'^/home/[^/]+$').hasMatch(normalized)) return true;
    if (RegExp(r'^/home/[^/]+/(Desktop|Downloads|Documents)$')
        .hasMatch(normalized)) {
      return true;
    }
    return false;
  }

  /// Корень установки программы: для Squirrel-папок `app-x.y.z` — уровнем выше.
  String? _installRoot(String exePath) {
    if (exePath.isEmpty) return null;
    final parent = DesktopPathPattern.parentFolder(exePath);
    if (parent == null) return null;
    if (_squirrelFolder.hasMatch(DesktopPathPattern.baseName(parent))) {
      return DesktopPathPattern.parentFolder(parent) ?? parent;
    }
    return parent;
  }

  Future<List<String>> _steamLibraryFolders(String steamRoot) async {
    final sep = steamRoot.contains(r'\') ? r'\' : '/';
    final candidates = <String>[
      '$steamRoot${sep}steamapps${sep}libraryfolders.vdf',
    ];
    final home = _homeDirectory;
    if (home != null && home.isNotEmpty && !caseInsensitivePaths) {
      candidates.addAll(<String>[
        '$home/.steam/steam/steamapps/libraryfolders.vdf',
        '$home/.steam/debian-installation/steamapps/libraryfolders.vdf',
        '$home/.local/share/Steam/steamapps/libraryfolders.vdf',
      ]);
    }
    final libraries = <String>[];
    final seen = <String>{};
    for (final vdfPath in candidates) {
      if (!seen.add(vdfPath)) continue;
      String? text;
      try {
        text = await _readTextFile(vdfPath);
      } on Object {
        text = null;
      }
      if (text == null || text.isEmpty) continue;
      for (final raw in parseVdfLibraryPaths(text)) {
        final libSep = raw.contains(r'\') ? r'\' : '/';
        final trimmed = raw.endsWith(libSep) || raw.endsWith('/')
            ? raw.substring(0, raw.length - 1)
            : raw;
        if (trimmed.isEmpty) continue;
        libraries.add('$trimmed${libSep}steamapps');
      }
    }
    return [
      ...libraries,
      '$steamRoot${sep}steamapps',
    ];
  }

  List<String> _mergeProcessNames(Iterable<String> names) {
    final result = <String>[];
    final seen = <String>{};
    var length = 0;
    for (final raw in names) {
      final name = raw.trim();
      if (name.isEmpty) continue;
      if (!seen.add(name.toLowerCase())) continue;
      final nextLength =
          result.isEmpty ? name.length : length + 2 + name.length;
      if (result.isNotEmpty &&
          nextLength > SplitTunnelConstants.maxPatternLength) {
        break;
      }
      result.add(name);
      length = nextLength;
      if (result.length >= SplitTunnelConstants.maxProcessNamesPerApp) break;
    }
    return List.unmodifiable(result);
  }

  bool _isIgnoredProgram(String primary, String exePath) {
    if (_isIgnoredProcess(primary, exePath)) return true;
    if (_noiseProgram.hasMatch(primary)) return true;
    if (caseInsensitivePaths && !exePath.toLowerCase().endsWith('.exe')) {
      return true;
    }
    return false;
  }

  bool _isIgnoredProcess(String name, String exePath) {
    final lowerName = name.toLowerCase();
    if (_ownProcesses.contains(lowerName)) return true;
    if (_pseudoProcesses.contains(lowerName)) return true;
    final lowerPath = exePath.replaceAll('/', r'\').toLowerCase();
    if (RegExp(r'^[a-z]:\\windows\\').hasMatch(lowerPath)) return true;
    if (lowerPath.contains(r'\windowsapps\')) return true;
    final unixPath = exePath.toLowerCase();
    const ignoredUnixPrefixes = <String>[
      '/usr/lib/systemd/',
      '/lib/systemd/',
      '/usr/sbin/',
      '/sbin/',
      '/proc/',
      '/sys/',
    ];
    for (final prefix in ignoredUnixPrefixes) {
      if (unixPath.startsWith(prefix)) return true;
    }
    return false;
  }

  bool _sameFolder(String a, String b) {
    final left = DesktopPathPattern.normalizeFolder(a);
    final right = DesktopPathPattern.normalizeFolder(b);
    if (left == null || right == null) return false;
    return caseInsensitivePaths
        ? left.toLowerCase() == right.toLowerCase()
        : left == right;
  }

  static int _byLabel(DesktopAppEntry a, DesktopAppEntry b) {
    final byLabel = a.label.toLowerCase().compareTo(b.label.toLowerCase());
    return byLabel != 0 ? byLabel : a.id.compareTo(b.id);
  }

  static String? _defaultHome() {
    if (Platform.isWindows) {
      final profile = Platform.environment['USERPROFILE'];
      if (profile != null && profile.isNotEmpty) return profile;
    }
    final home = Platform.environment['HOME'];
    return home != null && home.isNotEmpty ? home : null;
  }

  static Future<String?> _defaultReadText(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      return await file.readAsString();
    } on Object {
      return null;
    }
  }
}

class _AppBuilder {
  _AppBuilder({
    required this.primary,
    required this.label,
    required this.executablePath,
    this.iconKey,
    this.preset,
    this.isRunning = false,
  });

  final String primary;
  String label;
  String executablePath;
  String? iconKey;
  final DesktopAppPreset? preset;
  bool isRunning;
  final List<String> extraNames = <String>[];

  void absorbInstalled(String nextLabel, String exe, String? iconKey) {
    if (label.trim().isEmpty && nextLabel.trim().isNotEmpty) {
      label = nextLabel.trim();
    }
    if (executablePath.isEmpty && exe.isNotEmpty) executablePath = exe;
    if (this.iconKey == null && iconKey != null && iconKey.isNotEmpty) {
      this.iconKey = iconKey;
    }
  }

  void addDiscoveredName(String name) {
    if (name.isEmpty) return;
    if (!extraNames.any((item) => item.toLowerCase() == name.toLowerCase())) {
      extraNames.add(name);
    }
  }
}
