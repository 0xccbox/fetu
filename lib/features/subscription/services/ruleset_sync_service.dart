/// Сервис синхронизации внешних `.srs`-наборов подписки.
///
/// Выделен из [SubscriptionController] для соблюдения SRP (AGENTS.md #1).
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../../connection/models/local_rule_set_ref.dart';
import '../../split_tunnel/models/routing_pack.dart';
import '../models/subscription_split_tunnel.dart';
import 'ruleset_cache_manager.dart';

/// Инъектируемая запись бинарного `.srs`-набора на диск для sing-box.
typedef RuleSetFileWriter = Future<String?> Function(
  String id,
  Uint8List bytes,
);

/// Результат синхронизации `.srs`-наборов подписки.
class RuleSetSyncOutcome {
  /// Создаёт результат синхронизации.
  const RuleSetSyncOutcome({
    required this.ruleSets,
    required this.statuses,
    required this.hasPendingRetries,
  });

  /// Пустой результат (нет наборов).
  static const empty = RuleSetSyncOutcome(
    ruleSets: <LocalRuleSetRef>[],
    statuses: <String, PackSyncStatus>{},
    hasPendingRetries: false,
  );

  /// Готовые локальные ссылки на `.srs`-файлы для sing-box.
  final List<LocalRuleSetRef> ruleSets;

  /// Статус каждого набора (ключ `provider:<id>`).
  final Map<String, PackSyncStatus> statuses;

  /// Есть ли наборы для фоновой докачки после подключения VPN.
  final bool hasPendingRetries;
}

/// Оркестратор загрузки `.srs`-наборов с поддержкой зеркал и LKG-fallback.
class RuleSetSyncService {
  /// Создаёт сервис синхронизации.
  const RuleSetSyncService({
    required RuleSetCacheManager manager,
    RuleSetFileWriter? fileWriter,
  })  : _manager = manager,
        _fileWriter = fileWriter ?? defaultFileWriter;

  final RuleSetCacheManager _manager;
  final RuleSetFileWriter _fileWriter;

  /// Загружает все [descriptors] с перебором зеркал и проверкой `sha256`.
  Future<RuleSetSyncOutcome> syncAll(
    List<SubscriptionRuleSet> descriptors,
  ) async {
    if (descriptors.isEmpty) return RuleSetSyncOutcome.empty;

    final resolved = <LocalRuleSetRef>[];
    final statuses = <String, PackSyncStatus>{};
    var needsRetry = false;

    for (final d in descriptors) {
      if (d.id.isEmpty || d.url.isEmpty) continue;
      final res = await _manager.fetch(
        id: d.id,
        url: d.url,
        backupUrls: d.backupUrls,
        expectedSha256: d.sha256,
        maxSizeKb: d.maxSizeKb,
      );
      statuses['provider:${d.id}'] = switch (res.status) {
        RuleSetFetchStatus.updated ||
        RuleSetFetchStatus.notModified =>
          PackSyncStatus.ready,
        RuleSetFetchStatus.lkgFallback => PackSyncStatus.lkgFallback,
        RuleSetFetchStatus.failed => PackSyncStatus.failed,
      };
      if (res.status == RuleSetFetchStatus.failed ||
          res.status == RuleSetFetchStatus.lkgFallback) {
        needsRetry = true;
      }
      final cached = res.ruleSet;
      if (!res.isAvailable || cached == null) continue;
      final existingPath = cached.filePath;
      final path = (existingPath != null && existingPath.isNotEmpty)
          ? existingPath
          : await _fileWriter(d.id, cached.bytes);
      if (path != null && path.isNotEmpty) {
        resolved.add(
          LocalRuleSetRef(
            tag: d.id,
            path: path,
            action: d.action,
            isIpOnly: d.isIpOnly,
          ),
        );
      }
    }

    return RuleSetSyncOutcome(
      ruleSets: List.unmodifiable(resolved),
      statuses: Map.unmodifiable(statuses),
      hasPendingRetries: needsRetry,
    );
  }

  /// Записывает `.srs` на диск в каталог поддержки приложения (fallback).
  static Future<String?> defaultFileWriter(
    String id,
    Uint8List bytes,
  ) async {
    try {
      final dir = await getApplicationSupportDirectory();
      final safeId = id.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final rulesDir = Directory('${dir.path}${Platform.pathSeparator}rulesets')
        ..createSync(recursive: true);
      final file = File('${rulesDir.path}${Platform.pathSeparator}$safeId.srs');
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }
}
