/// Platform channel `com.fetu.app/desktop_apps`: установленные программы,
/// запущенные процессы и PNG-иконки для вкладки «Приложения» на Windows/Linux.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../constants/desktop_constants.dart';
import 'platform_capabilities.dart';

/// Установленная программа компьютера (из ярлыков и списка установленных).
@immutable
class DesktopProgramRecord {
  /// Создаёт запись программы.
  const DesktopProgramRecord({
    required this.label,
    required this.executablePath,
    this.iconKey,
    this.description,
  });

  /// Человеческое название программы (`Steam`).
  final String label;

  /// Полный путь к исполняемому файлу.
  final String executablePath;

  /// Ключ для загрузки иконки (обычно путь к exe или имя иконки в теме).
  final String? iconKey;

  /// Описание из метаданных файла (необязательно).
  final String? description;

  @override
  bool operator ==(Object other) =>
      other is DesktopProgramRecord &&
      other.label == label &&
      other.executablePath == executablePath &&
      other.iconKey == iconKey &&
      other.description == description;

  @override
  int get hashCode => Object.hash(label, executablePath, iconKey, description);
}

/// Запущенный процесс компьютера.
@immutable
class DesktopProcessRecord {
  /// Создаёт запись процесса.
  const DesktopProcessRecord({
    required this.name,
    required this.executablePath,
    this.description,
  });

  /// Имя процесса (базовое имя исполняемого файла).
  final String name;

  /// Полный путь к исполняемому файлу (пустой, если недоступен).
  final String executablePath;

  /// Описание файла (например, `Steam Client Bootstrapper`).
  final String? description;

  @override
  bool operator ==(Object other) =>
      other is DesktopProcessRecord &&
      other.name == name &&
      other.executablePath == executablePath &&
      other.description == description;

  @override
  int get hashCode => Object.hash(name, executablePath, description);
}

/// Тонкая обёртка над каналом `com.fetu.app/desktop_apps`.
///
/// На неподдерживаемых платформах канал не создаётся — методы возвращают
/// пустые списки и `null`, чтобы UI мог безопасно работать без нативного слоя.
class DesktopAppsChannel {
  /// Создаёт канал; [channel] и [capabilities] переопределяются в тестах.
  DesktopAppsChannel({
    @visibleForTesting MethodChannel? channel,
    @visibleForTesting PlatformCapabilities? capabilities,
  }) : _channel = channel ??
            _defaultChannel(capabilities ?? PlatformCapabilities.current());

  final MethodChannel? _channel;

  /// Поддерживает ли текущая ОС нативный список программ (Windows/Linux).
  static bool get isSupportedPlatform =>
      PlatformCapabilities.current().supportsDesktopApps;

  static MethodChannel? _defaultChannel(PlatformCapabilities capabilities) =>
      capabilities.supportsDesktopApps
          ? const MethodChannel(DesktopConstants.appsChannelName)
          : null;

  /// Загружает установленные программы (ярлыки, реестр, .desktop-файлы).
  Future<List<DesktopProgramRecord>> listInstalledPrograms() async {
    final raw = await _invoke<List<dynamic>>('listInstalledPrograms');
    if (raw == null) return const <DesktopProgramRecord>[];
    final result = <DesktopProgramRecord>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final path = entry['path'];
      if (path is! String || path.isEmpty) continue;
      final label = entry['label'];
      final iconKey = entry['iconKey'];
      final description = entry['description'];
      result.add(
        DesktopProgramRecord(
          label: label is String && label.trim().isNotEmpty
              ? label.trim()
              : _baseName(path),
          executablePath: path,
          iconKey: iconKey is String && iconKey.isNotEmpty ? iconKey : null,
          description: description is String && description.trim().isNotEmpty
              ? description.trim()
              : null,
        ),
      );
    }
    return List.unmodifiable(result);
  }

  /// Загружает запущенные процессы, у которых известен путь к файлу.
  Future<List<DesktopProcessRecord>> listRunningProcesses() async {
    final raw = await _invoke<List<dynamic>>('listRunningProcesses');
    if (raw == null) return const <DesktopProcessRecord>[];
    final result = <DesktopProcessRecord>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final path = entry['path'];
      final name = entry['name'];
      final cleanPath = path is String ? path.trim() : '';
      final cleanName = name is String ? name.trim() : '';
      if (cleanName.isEmpty && cleanPath.isEmpty) continue;
      final description = entry['description'];
      result.add(
        DesktopProcessRecord(
          name: cleanName.isNotEmpty ? cleanName : _baseName(cleanPath),
          executablePath: cleanPath,
          description: description is String && description.trim().isNotEmpty
              ? description.trim()
              : null,
        ),
      );
    }
    return List.unmodifiable(result);
  }

  /// Загружает PNG-иконку программы по ключу [key].
  Future<Uint8List?> getProgramIcon(String key) =>
      _invoke<Uint8List>('getProgramIcon', {'key': key});

  static String _baseName(String path) {
    final normalized = path.replaceAll(r'\', '/');
    final trimmed = normalized.endsWith('/')
        ? normalized.substring(0, normalized.length - 1)
        : normalized;
    final index = trimmed.lastIndexOf('/');
    return index == -1 ? trimmed : trimmed.substring(index + 1);
  }

  Future<T?> _invoke<T>(String method, [Map<String, Object?>? args]) async {
    final channel = _channel;
    if (channel == null) return null;
    try {
      return await channel.invokeMethod<T>(method, args);
    } on PlatformException catch (error) {
      if (kDebugMode) {
        debugPrint('[DesktopAppsChannel] $method: ${error.code}');
      }
      return null;
    } on MissingPluginException {
      // Нативный слой старой сборки — список программ недоступен.
      return null;
    }
  }
}
