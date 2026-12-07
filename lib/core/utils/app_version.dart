/// Версия установленного приложения и сравнение версий для проверки обновлений.
library;

import 'package:package_info_plus/package_info_plus.dart';

import '../constants/app_constants.dart';

/// Информация о текущей версии приложения (из метаданных сборки с фолбэком).
abstract final class AppVersionResolver {
  static String _version = AppConstants.appVersion;
  static String _buildNumber = '';

  /// Версия формата `MAJOR.MINOR.PATCH` (без номера сборки).
  static String get version => _version;

  /// Номер сборки (например `'8'`), либо пустая строка.
  static String get buildNumber => _buildNumber;

  /// Строка версии для UI (`1.0.5` или `1.0.5+8` при наличии сборки).
  static String get fullVersion =>
      _buildNumber.isEmpty ? _version : '$_version+$_buildNumber';

  /// Загружает фактическую версию установленного пакета ОС.
  ///
  /// В тестах или на платформах без реализации плагина безопасно сохраняет
  /// значение из [AppConstants.appVersion].
  static Future<void> initialize({
    Future<PackageInfo> Function()? loader,
  }) async {
    try {
      final info = await (loader ?? PackageInfo.fromPlatform)();
      final cleanVersion = info.version.trim();
      final cleanBuild = info.buildNumber.trim();
      if (cleanVersion.isNotEmpty) {
        _version = cleanVersion;
      }
      _buildNumber = cleanBuild;
    } catch (_) {
      // Фолбэк на AppConstants.appVersion при отсутствии платформенного канала.
    }
  }

  /// Сравнивает семантические версии (поддерживает префикс `v` и `+build`).
  ///
  /// Возвращает `true`, если [candidate] строго новее [current].
  static bool isNewerVersion(String current, String candidate) {
    final cur = _ParsedVersion.parse(current);
    final next = _ParsedVersion.parse(candidate);
    if (cur == null || next == null) return false;
    final len = cur.parts.length > next.parts.length
        ? cur.parts.length
        : next.parts.length;
    for (var i = 0; i < len; i++) {
      final a = i < cur.parts.length ? cur.parts[i] : 0;
      final b = i < next.parts.length ? next.parts[i] : 0;
      if (b != a) return b > a;
    }
    if (cur.isPreRelease != next.isPreRelease) {
      return cur.isPreRelease && !next.isPreRelease;
    }
    return false;
  }
}

class _ParsedVersion {
  const _ParsedVersion(this.parts, this.isPreRelease);

  final List<int> parts;
  final bool isPreRelease;

  static _ParsedVersion? parse(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return null;
    if (s.startsWith('v') || s.startsWith('V')) {
      s = s.substring(1).trim();
    }
    final plusIdx = s.indexOf('+');
    if (plusIdx != -1) s = s.substring(0, plusIdx);
    final dashIdx = s.indexOf('-');
    final preRelease = dashIdx != -1;
    if (dashIdx != -1) s = s.substring(0, dashIdx);
    final segments = s.split('.');
    if (segments.isEmpty) return null;
    final nums = <int>[];
    for (final seg in segments) {
      final parsed = int.tryParse(seg);
      if (parsed == null || parsed < 0) return null;
      nums.add(parsed);
    }
    return _ParsedVersion(nums, preRelease);
  }
}
