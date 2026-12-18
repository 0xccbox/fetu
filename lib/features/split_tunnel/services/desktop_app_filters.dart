/// Фильтры служебных программ, процессов и общих папок для вкладки «Приложения».
library;

import '../../../core/constants/split_tunnel_constants.dart';
import 'desktop_path_pattern.dart';

/// Чистые правила отбора: что не показывать в списке программ и какие папки
/// нельзя превращать в маску `process_path_regex`.
abstract final class DesktopAppFilters {
  static final RegExp _noiseProgram = RegExp(
    r'^(?:unins.*|uninstall.*|setup.*|.*setup\.exe|update\.exe|updater.*|'
    r'.*updater\.exe|crash.*|.*reporter\.exe|readme.*|help.*|website.*|'
    r'eula.*|license.*|vcredist.*|vc_redist.*|dxsetup.*|dotnet.*|'
    r'msiexec.*|rundll32.*|windowsdesktop-runtime.*|winsdksetup.*|'
    r'.*redistributable.*|.*-(?:amd64|x64|x86)\.exe)$',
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

  /// Отбрасывает шумные установленные записи (unins/setup/readme и т.п.).
  static bool isIgnoredProgram(
    String primary,
    String exePath, {
    required bool caseInsensitivePaths,
  }) {
    if (isIgnoredProcess(primary, exePath)) return true;
    if (_noiseProgram.hasMatch(primary)) return true;
    if (caseInsensitivePaths && !exePath.toLowerCase().endsWith('.exe')) {
      return true;
    }
    return false;
  }

  /// Отбрасывает собственные и системные процессы.
  static bool isIgnoredProcess(String name, String exePath) {
    final lowerName = name.toLowerCase();
    if (_ownProcesses.contains(lowerName)) return true;
    if (_pseudoProcesses.contains(lowerName)) return true;
    var lowerPath = exePath.replaceAll('/', r'\').toLowerCase();
    if (lowerPath.startsWith(r'\\?\')) lowerPath = lowerPath.substring(4);
    if (RegExp(r'^[a-z]:\\windows(\\|$)').hasMatch(lowerPath)) return true;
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

  /// Общие папки, маска которых накрыла бы чужие программы.
  static bool isSharedFolder(
    String folder, {
    required bool caseInsensitivePaths,
  }) {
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
      if (RegExp(r'^[a-z]:\\windows(\\|$)').hasMatch(lower)) return true;
      if (RegExp(
        r'^[a-z]:\\(program files|program files \(x86\)|programdata)$',
      ).hasMatch(lower)) {
        return true;
      }
      if (RegExp(r'^[a-z]:\\users\\[^\\]+$').hasMatch(lower)) return true;
      if (RegExp(r'^[a-z]:\\users\\[^\\]+\\appdata(\\[^\\]+)?$')
          .hasMatch(lower)) {
        return true;
      }
      if (RegExp(r'^[a-z]:\\users\\[^\\]+\\(desktop|downloads|documents)$')
          .hasMatch(lower)) {
        return true;
      }
      if (lower.contains(r'\windowsapps')) return true;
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
    if (RegExp(r'^/home/[^/]+/\.local(/bin|/share)?$').hasMatch(normalized)) {
      return true;
    }
    if (RegExp(r'^/home/[^/]+/(Desktop|Downloads|Documents)$')
        .hasMatch(normalized)) {
      return true;
    }
    return false;
  }

  /// Проверяет длину имени процесса для правила.
  static bool isValidProcessNameLength(String name) =>
      name.length <= SplitTunnelConstants.maxProcessNameLength;
}
