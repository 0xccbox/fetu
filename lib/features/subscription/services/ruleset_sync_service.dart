/// Сервис синхронизации внешних `.srs`-наборов подписки и каталога геобаз.
///
/// Выделен из [SubscriptionController] для соблюдения SRP (AGENTS.md #1).
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../../connection/models/local_rule_set_ref.dart';
import '../../split_tunnel/models/routing_pack.dart';
import '../../split_tunnel/models/rule_set_source_spec.dart';
import '../models/subscription_split_tunnel.dart';
import 'ruleset_cache_manager.dart';

/// Инъектируемая запись бинарного `.srs`-набора на диск для sing-box.
typedef RuleSetFileWriter = Future<String?> Function(
  String cacheKey,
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

  /// Есть ли хотя бы один активный или синхронизируемый набор.
  bool get hasData =>
      hasPendingRetries || statuses.isNotEmpty || ruleSets.isNotEmpty;
}

/// Оркестратор загрузки `.srs`-наборов с поддержкой зеркал и LKG-fallback.
class RuleSetSyncService {
  /// Создаёт сервис синхронизации.
  const RuleSetSyncService({
    required RuleSetCacheManager manager,
    RuleSetFileWriter? fileWriter,
  })  : _manager = manager,
        _fileWriter = fileWriter ?? defaultFileWriter;

  /// Создаёт сервис только при наличии менеджера кэша.
  static RuleSetSyncService? maybeCreate(
    RuleSetCacheManager? manager, {
    RuleSetFileWriter? fileWriter,
  }) =>
      manager == null
          ? null
          : RuleSetSyncService(manager: manager, fileWriter: fileWriter);

  final RuleSetCacheManager _manager;
  final RuleSetFileWriter _fileWriter;

  /// Загружает все [descriptors] подписки с перебором зеркал и проверкой `sha256`.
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
      statuses['provider:${d.id}'] = _mapStatus(res.status);
      if (res.status == RuleSetFetchStatus.failed ||
          res.status == RuleSetFetchStatus.lkgFallback) {
        needsRetry = true;
      }
      final cached = res.ruleSet;
      if (!res.isAvailable || cached == null) continue;
      final path = await _ensureFilePath(cached);
      if (path == null || path.isEmpty) {
        // Набор скачан, но файл для ядра не записался. Это не «готово»:
        // показываем ошибку и повторим после подключения VPN (B77).
        statuses['provider:${d.id}'] = PackSyncStatus.failed;
        needsRetry = true;
        continue;
      }
      resolved.add(
        LocalRuleSetRef(
          tag: d.id,
          path: path,
          action: d.action,
          isIpOnly: d.isIpOnly,
        ),
      );
    }

    return RuleSetSyncOutcome(
      ruleSets: List.unmodifiable(resolved),
      statuses: Map.unmodifiable(statuses),
      hasPendingRetries: needsRetry,
    );
  }

  /// Загружает (или читает из локального кэша при [cacheOnly]) набор геобаз.
  ///
  /// При сетевой загрузке обрабатывает по [_batchSize] файлов за раз, чтобы
  /// не держать десятки бинарных буферов в памяти одновременно (особенно на iOS).
  static const int _batchSize = 3;

  Future<RuleSetBatchSyncResult> syncSpecs(
    List<RuleSetSourceSpec> specs, {
    bool cacheOnly = false,
  }) async {
    if (specs.isEmpty) return RuleSetBatchSyncResult.empty;

    final entries = <({
      String id,
      PackSyncStatus status,
      LocalRuleSetRef? ref,
      int? sizeKb,
      bool needsRetry,
    })?>[];
    for (var i = 0; i < specs.length; i += _batchSize) {
      final chunk = specs.sublist(
        i,
        i + _batchSize > specs.length ? specs.length : i + _batchSize,
      );
      entries.addAll(
        await Future.wait([
          for (final spec in chunk) _syncSingleSpec(spec, cacheOnly: cacheOnly),
        ]),
      );
    }

    final refs = <String, LocalRuleSetRef>{};
    final statuses = <String, PackSyncStatus>{};
    final sizesKb = <String, int>{};
    var needsRetry = false;

    for (final item in entries) {
      if (item == null) continue;
      statuses[item.id] = item.status;
      if (item.ref != null) refs[item.id] = item.ref!;
      if (item.sizeKb != null) sizesKb[item.id] = item.sizeKb!;
      if (item.needsRetry) needsRetry = true;
    }

    return RuleSetBatchSyncResult(
      ruleSetRefs: Map.unmodifiable(refs),
      statuses: Map.unmodifiable(statuses),
      sizesKb: Map.unmodifiable(sizesKb),
      hasPendingRetries: needsRetry,
    );
  }

  Future<
      ({
        String id,
        PackSyncStatus status,
        LocalRuleSetRef? ref,
        int? sizeKb,
        bool needsRetry,
      })?> _syncSingleSpec(
    RuleSetSourceSpec spec, {
    required bool cacheOnly,
  }) async {
    if (spec.id.isEmpty || spec.primaryUrl.isEmpty) return null;

    if (cacheOnly) {
      final cached = await _manager.cachedSet(
        spec.id,
        url: spec.primaryUrl,
        backupUrls: spec.backupUrls,
        expectedSha256: spec.sha256,
        maxSizeKb: spec.maxSizeKb,
      );
      if (cached == null) {
        return (
          id: spec.id,
          status: PackSyncStatus.pending,
          ref: null,
          sizeKb: null,
          needsRetry: false,
        );
      }
      final path = await _ensureFilePath(cached);
      if (path == null || path.isEmpty) {
        // Кэш есть, но файл для ядра не записался — честная ошибка с
        // повторной попыткой (B77).
        return (
          id: spec.id,
          status: PackSyncStatus.failed,
          ref: null,
          sizeKb: null,
          needsRetry: true,
        );
      }
      return (
        id: spec.id,
        status: PackSyncStatus.ready,
        ref: LocalRuleSetRef(
          tag: spec.id,
          path: path,
          action: spec.action,
          isIpOnly: spec.isIpOnly,
        ),
        sizeKb: cached.sizeKb,
        needsRetry: false,
      );
    }

    final res = await _manager.fetch(
      id: spec.id,
      url: spec.primaryUrl,
      backupUrls: spec.backupUrls,
      expectedSha256: spec.sha256,
      maxSizeKb: spec.maxSizeKb,
    );
    final status = _mapStatus(res.status);
    final needsRetry = res.status == RuleSetFetchStatus.failed ||
        res.status == RuleSetFetchStatus.lkgFallback;
    final cached = res.ruleSet;
    if (!res.isAvailable || cached == null) {
      return (
        id: spec.id,
        status: status,
        ref: null,
        sizeKb: null,
        needsRetry: needsRetry,
      );
    }
    final path = await _ensureFilePath(cached);
    final written = path != null && path.isNotEmpty;
    return (
      id: spec.id,
      // Файл не записался — это сбой, а не готовый набор (B77).
      status: written ? status : PackSyncStatus.failed,
      ref: written
          ? LocalRuleSetRef(
              tag: spec.id,
              path: path,
              action: spec.action,
              isIpOnly: spec.isIpOnly,
            )
          : null,
      sizeKb: cached.sizeKb,
      needsRetry: written ? needsRetry : true,
    );
  }

  Future<String?> _ensureFilePath(CachedRuleSet cached) async {
    final existingPath = cached.filePath;
    if (existingPath != null && existingPath.isNotEmpty) return existingPath;
    return _fileWriter(cached.cacheKey, cached.bytes);
  }

  static PackSyncStatus _mapStatus(RuleSetFetchStatus status) =>
      switch (status) {
        RuleSetFetchStatus.updated ||
        RuleSetFetchStatus.notModified =>
          PackSyncStatus.ready,
        RuleSetFetchStatus.lkgFallback => PackSyncStatus.lkgFallback,
        RuleSetFetchStatus.failed => PackSyncStatus.failed,
      };

  /// Записывает `.srs` на диск в каталог поддержки приложения (fallback).
  static Future<String?> defaultFileWriter(
    String cacheKey,
    Uint8List bytes,
  ) async {
    try {
      final dir = await getApplicationSupportDirectory();
      final rulesDir =
          Directory('${dir.path}${Platform.pathSeparator}rulesets');
      return await RuleSetCacheManager.writeFileForCore(
        rulesDir,
        cacheKey,
        bytes,
      );
    } catch (_) {
      return null;
    }
  }
}
