import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'platform_capabilities.dart';

const _androidChannel = MethodChannel('com.fetu.app/method_channel');
const _windowsChannel = MethodChannel('com.fetu.app/subscription_files');
const Duration _exportCleanupDelay = Duration(minutes: 2);
const Duration _staleExportMaxAge = Duration(minutes: 10);
const String _exportDirPrefix = 'fetu-export-';

final Set<String> _windowsReservedNames = <String>{
  'CON',
  'PRN',
  'AUX',
  'NUL',
  for (var i = 1; i <= 9; i++) 'COM$i',
  for (var i = 1; i <= 9; i++) 'LPT$i',
};

/// Исход системного выбора файла подписки или пакета `.fetu`.
enum SubscriptionFilePickStatus {
  /// Файл прочитан, содержимое в [SubscriptionFilePickResult.text].
  ok,

  /// Пользователь закрыл диалог выбора без файла или выбор недоступен на ОС.
  cancelled,

  /// Файл пустой, слишком большой или повреждён (не UTF-8).
  invalid,
}

/// Результат выбора файла подписки.
class SubscriptionFilePickResult {
  /// Создаёт результат выбора файла.
  const SubscriptionFilePickResult({required this.status, this.text});

  /// Код результата.
  final SubscriptionFilePickStatus status;

  /// Текст файла (при [SubscriptionFilePickStatus.ok]).
  final String? text;
}

/// Исход сохранения или передачи зашифрованного файла `.fetu`.
enum SubscriptionBundleExportStatus {
  /// Файл сохранён или передан системе без сбоя.
  saved,

  /// Пользователь отменил сохранение/меню «Поделиться».
  cancelled,

  /// ОС не подтвердила доставку (например, share-sheet закрыт без отчёта).
  unconfirmed,

  /// Ошибка записи или передачи файла.
  failed,
}

/// Возвращает безопасное имя файла `.fetu` (включая защиту от Windows-устройств).
String safeSubscriptionBundleFileName(String raw) {
  final base = raw.split(RegExp(r'[/\\]')).last.trim();
  var clean = base
      .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '')
      .replaceAll(RegExp(r'[. ]+$'), '');
  if (clean.isEmpty || clean.startsWith('.')) {
    return 'fetu-subscriptions.fetu';
  }
  final stem = clean.split('.').first.toUpperCase();
  if (_windowsReservedNames.contains(stem)) {
    clean = 'fetu-$clean';
  }
  return clean.toLowerCase().endsWith('.fetu') ? clean : '$clean.fetu';
}

/// Открывает системный выбор файла (Android SAF / Windows Win32).
Future<SubscriptionFilePickResult> pickSubscriptionFileText() async {
  final capabilities = PlatformCapabilities.current();
  if (!capabilities.supportsSubscriptionFilePicker) {
    return const SubscriptionFilePickResult(
      status: SubscriptionFilePickStatus.cancelled,
    );
  }
  final channel = capabilities.isWindows ? _windowsChannel : _androidChannel;
  try {
    final value = await channel.invokeMethod<String>('pickSubscriptionFile');
    if (value == null) {
      return const SubscriptionFilePickResult(
        status: SubscriptionFilePickStatus.cancelled,
      );
    }
    if (value.trim().isEmpty) {
      return const SubscriptionFilePickResult(
        status: SubscriptionFilePickStatus.invalid,
      );
    }
    return SubscriptionFilePickResult(
      status: SubscriptionFilePickStatus.ok,
      text: value,
    );
  } on PlatformException catch (e) {
    if (e.code == 'INVALID_FILE' || e.code == 'FILE_TOO_LARGE') {
      return const SubscriptionFilePickResult(
        status: SubscriptionFilePickStatus.invalid,
      );
    }
    return const SubscriptionFilePickResult(
      status: SubscriptionFilePickStatus.cancelled,
    );
  } on MissingPluginException {
    return const SubscriptionFilePickResult(
      status: SubscriptionFilePickStatus.cancelled,
    );
  } on FormatException {
    return const SubscriptionFilePickResult(
      status: SubscriptionFilePickStatus.invalid,
    );
  }
}

/// Сохраняет или отправляет зашифрованный файл-пакет `.fetu`.
///
/// На Windows открывает неблокирующий системный диалог «Сохранить как». На
/// остальных ОС создаёт отдельный приватный временный каталог (без предсказуемых
/// путей в `/tmp`) и чистит копию с задержкой, чтобы Android успел прочитать её.
Future<SubscriptionBundleExportStatus> exportSubscriptionBundleFile({
  required String contents,
  String fileName = 'fetu-subscriptions.fetu',
}) async {
  final safeName = safeSubscriptionBundleFileName(fileName);
  final capabilities = PlatformCapabilities.current();
  if (capabilities.isWindows) {
    try {
      final result = await _windowsChannel.invokeMethod<Object?>(
        'saveSubscriptionFile',
        <String, String>{
          'fileName': safeName,
          'contents': contents,
        },
      );
      if (result == 'saved' || result == true) {
        return SubscriptionBundleExportStatus.saved;
      }
      if (result == 'cancelled' || result == false) {
        return SubscriptionBundleExportStatus.cancelled;
      }
      return SubscriptionBundleExportStatus.failed;
    } on PlatformException {
      return SubscriptionBundleExportStatus.failed;
    } on MissingPluginException {
      return SubscriptionBundleExportStatus.failed;
    }
  }
  if (capabilities.isWeb) return SubscriptionBundleExportStatus.failed;
  Directory? privateDir;
  try {
    final baseDir = await getTemporaryDirectory();
    unawaited(_cleanupStaleExports(baseDir));
    privateDir = await baseDir.createTemp(_exportDirPrefix);
    final tempFile =
        File('${privateDir.path}${Platform.pathSeparator}$safeName');
    await tempFile.writeAsString(contents, flush: true);
    final result = await Share.shareXFiles(
      <XFile>[XFile(tempFile.path, mimeType: 'application/octet-stream')],
      subject: safeName,
    );
    return switch (result.status) {
      ShareResultStatus.success => SubscriptionBundleExportStatus.saved,
      ShareResultStatus.dismissed => SubscriptionBundleExportStatus.cancelled,
      ShareResultStatus.unavailable =>
        SubscriptionBundleExportStatus.unconfirmed,
    };
  } catch (_) {
    return SubscriptionBundleExportStatus.failed;
  } finally {
    if (privateDir != null) {
      final dirToRemove = privateDir;
      unawaited(
        Future<void>.delayed(_exportCleanupDelay, () async {
          try {
            if (await dirToRemove.exists()) {
              await dirToRemove.delete(recursive: true);
            }
          } catch (_) {}
        }),
      );
    }
  }
}

Future<void> _cleanupStaleExports(Directory baseDir) async {
  try {
    final cutoff = DateTime.now().subtract(_staleExportMaxAge);
    await for (final entity in baseDir.list(followLinks: false)) {
      if (entity is! Directory) continue;
      final name = entity.path.split(Platform.pathSeparator).last;
      if (!name.startsWith(_exportDirPrefix)) continue;
      final stat = await entity.stat();
      if (stat.modified.isBefore(cutoff)) {
        await entity.delete(recursive: true);
      }
    }
  } catch (_) {}
}
