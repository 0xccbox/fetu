/// Безопасный менеджер кэша бинарных `.srs` rule-set'ов.
///
/// AGENTS.md, правило 32: крупные списки правил НЕ передаются инлайн
/// в JSON-конфиг sing-box — они скачиваются как сжатые бинарные `.srs`
/// файлы с предзагрузкой по `ETag`, проверкой `sha256`, поддержкой
/// резервных зеркал (`backupUrls`) и лимитом `max_size_kb`.
///
/// При переданном [cacheDirProvider] бинарные данные хранятся только
/// файлом на диске (атомарная запись `.tmp` → rename), а в
/// [KeyValueStorage] пишутся лишь лёгкие метаданные (без Base64 в Hive).
/// При ошибке скачивания используется только проверенный Last-Known-Good кэш.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:crypto/crypto.dart' as crypto;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/network_constants.dart';
import '../../../core/constants/subscription_constants.dart';
import '../../../core/network/bounded_body_reader.dart';
import '../../../core/network/http_connection_pool.dart';
import '../../../core/storage/key_value_storage.dart';
import 'subscription_url_policy.dart';

part 'ruleset_cache_storage.dart';
part 'ruleset_download.dart';

/// Итоговый статус загрузки rule-set'а.
enum RuleSetFetchStatus {
  /// Скачан новый набор (ETag изменился).
  updated,

  /// Сервер вернул 304 — актуален кэш.
  notModified,

  /// Скачивание не удалось, отдан Last-Known-Good кэш.
  lkgFallback,

  /// Скачать и вернуть нечего.
  failed,
}

/// Результат загрузки rule-set'а.
class RuleSetFetchResult {
  /// Создаёт результат.
  const RuleSetFetchResult({
    required this.status,
    this.ruleSet,
    this.error,
    this.usedMirrorIndex = 0,
  });

  /// Статус загрузки.
  final RuleSetFetchStatus status;

  /// Данные (null только при [RuleSetFetchStatus.failed]).
  final CachedRuleSet? ruleSet;

  /// Причина сбоя (для UI/логов, без URL — правило 16).
  final String? error;

  /// Индекс сработавшего зеркала (0 = основной URL, >0 = резервное зеркало).
  final int usedMirrorIndex;

  /// Есть ли рабочие данные.
  bool get isAvailable =>
      status != RuleSetFetchStatus.failed && ruleSet != null;
}

/// Кэшированный бинарный rule-set с метаданными проверки.
class CachedRuleSet {
  /// Создаёт запись кэша.
  const CachedRuleSet({
    required this.bytes,
    required this.etag,
    required this.sha256,
    required this.cachedAt,
    required this.cacheKey,
    required String sourceHash,
    this.filePath,
  }) : _sourceHash = sourceHash;

  /// Бинарные данные `.srs`.
  final Uint8List bytes;

  /// ETag последней успешной загрузки.
  final String etag;

  /// sha256 данных.
  final String sha256;

  /// Время кэширования.
  final DateTime cachedAt;

  /// Абсолютный путь к `.srs`-файлу на диске (если используется дисковый кэш).
  final String? filePath;

  /// Размер в килобайтах.
  int get sizeKb => (bytes.length / 1024).ceil();

  /// Идентификатор файла, отделённый от тега правил ядра.
  final String cacheKey;

  final String _sourceHash;
}

/// Ответ сетевого загрузчика (только для внутренних нужд менеджера).
class RuleSetDownload {
  /// Создаёт ответ загрузчика.
  const RuleSetDownload({
    required this.statusCode,
    this.bytes,
    this.etag,
  });

  /// HTTP-статус (200/304).
  final int statusCode;

  /// Тело ответа (null при 304).
  final Uint8List? bytes;

  /// ETag ответа.
  final String? etag;
}

/// Инъектируемый загрузчик rule-set'ов (для тестов).
typedef RuleSetFetcher = Future<RuleSetDownload?> Function(
  String url,
  String? etag,
);

/// Провайдер директории дискового кэша `.srs`-файлов.
typedef RuleSetCacheDirProvider = Future<Directory?> Function();

/// Менеджер безопасного кэша `.srs` rule-set'ов с поддержкой зеркал.
class RuleSetCacheManager {
  /// Создаёт менеджер.
  ///
  /// [storage] — хранилище метаданных; [fetcher] — сетевой загрузчик
  /// (по умолчанию Dio из [HttpConnectionPool], правило 3);
  /// [cacheDirProvider] — директория для атомарного хранения `.srs` на диске.
  RuleSetCacheManager({
    KeyValueStorage? storage,
    RuleSetFetcher? fetcher,
    RuleSetCacheDirProvider? cacheDirProvider,
  })  : _cache = _RuleSetCacheStorage(storage, cacheDirProvider),
        _fetcher = fetcher;

  final _RuleSetCacheStorage _cache;
  final RuleSetFetcher? _fetcher;

  /// Полный ключ записи метаданных по физическому ключу кэша.
  static String storageKeyFor(String cacheKey) =>
      '${SubscriptionConstants.srsCacheKeyPrefix}$cacheKey';

  /// Хеш пары (тег, HTTPS URL). Ссылка не записывается в метаданные открыто.
  static String cacheKeyFor(String id, Uri source) => 'v2-${_hash(
        utf8.encode(
          jsonEncode([
            id,
            source.removeFragment().toString(),
          ]),
        ),
      )}';

  /// Сохраняет проверенный набор для ядра в частном каталоге приложения.
  static Future<String?> writeFileForCore(
    Directory directory,
    String cacheKey,
    Uint8List bytes,
  ) =>
      _RuleSetCacheStorage.writeFile(directory, cacheKey, _hash(bytes), bytes);

  /// Загружает набор с ограничением размера и проверкой хеша перед использованием.
  Future<RuleSetFetchResult> fetch({
    required String id,
    required String url,
    List<String> backupUrls = const <String>[],
    String? expectedSha256,
    int? maxSizeKb,
  }) async {
    final mirrors = _dedupeMirrors(url, backupUrls);
    if (mirrors.isEmpty) return _lkgOrFailure(null, 'Разрешён только https');

    final maxKb = clampMaxSizeKb(maxSizeKb);
    final maxBytes = maxKb * 1024;
    final expected = _normalizeHash(expectedSha256);
    final cacheKey = cacheKeyFor(id, mirrors.first.url);
    final sources = {for (final mirror in mirrors) _sourceHash(mirror.url)};
    var cached = await _cache.read(cacheKey, maxBytes, expected, sources);
    if (cached == null && expected != null) {
      cached =
          await _cache.migrate(id, cacheKey, maxBytes, expected, sources.first);
    }

    String lastError = 'Сеть недоступна';
    for (final mirror in mirrors) {
      final source = _sourceHash(mirror.url);
      final etag = cached != null &&
              cached._sourceHash == source &&
              cached.etag.isNotEmpty
          ? cached.etag
          : null;
      final RuleSetDownload? download;
      try {
        final customFetcher = _fetcher;
        download = customFetcher == null
            ? await _downloadRuleSet(mirror.url, etag, maxBytes)
            : await customFetcher(mirror.url.toString(), etag);
      } on ResponseTooLargeException {
        lastError = 'Набор превышает лимит $maxKb KB';
        continue;
      }
      if (download == null) {
        lastError = 'Сеть недоступна';
        continue;
      }
      if (download.statusCode == 304 && cached != null && etag != null) {
        return RuleSetFetchResult(
          status: RuleSetFetchStatus.notModified,
          ruleSet: cached,
          usedMirrorIndex: mirror.index,
        );
      }
      final bytes = download.bytes;
      if (download.statusCode != 200 || bytes == null || bytes.isEmpty) {
        lastError = 'Некорректный ответ сервера';
        continue;
      }
      if (bytes.length > maxBytes) {
        lastError = 'Набор превышает лимит $maxKb KB';
        continue;
      }
      final sha256 = _hash(bytes);
      if (expected != null && sha256 != expected) {
        lastError = 'sha256 не совпал';
        continue;
      }
      final fresh = await _cache.save(
        cacheKey,
        source,
        bytes,
        sha256,
        download.etag ?? '',
        DateTime.now(),
      );
      return RuleSetFetchResult(
        status: RuleSetFetchStatus.updated,
        ruleSet: fresh,
        usedMirrorIndex: mirror.index,
      );
    }
    return _lkgOrFailure(cached, lastError);
  }

  /// Возвращает проверенный кэш указанного HTTPS-источника (или зеркала) без сети.
  Future<CachedRuleSet?> cachedSet(
    String id, {
    required String url,
    List<String> backupUrls = const <String>[],
    String? expectedSha256,
    int? maxSizeKb,
  }) async {
    final mirrors = _dedupeMirrors(url, backupUrls);
    if (mirrors.isEmpty) return null;
    return _cache.read(
      cacheKeyFor(id, mirrors.first.url),
      clampMaxSizeKb(maxSizeKb) * 1024,
      _normalizeHash(expectedSha256),
      {for (final mirror in mirrors) _sourceHash(mirror.url)},
    );
  }

  /// Удаляет кэш конкретного HTTPS-источника и тега.
  Future<void> invalidate(String id, {required String url}) async {
    final source = _parseSource(url);
    if (source != null) await _cache.invalidate(cacheKeyFor(id, source));
  }

  /// Удаляет все кэшированные `.srs`-файлы и временные каталоги на диске.
  Future<void> clearDirectory() => _cache.clearDirectory();

  /// Вычисляет верхнюю границу `.srs` в КБ с учётом лимита памяти iOS NetworkExtension.
  @visibleForTesting
  static int clampMaxSizeKb(int? requested, {bool? isIosOverride}) {
    final isIos = isIosOverride ?? Platform.isIOS;
    final defaultLimit = isIos
        ? SubscriptionConstants.srsIosMaxSizeKb
        : SubscriptionConstants.srsMaxSizeKb;
    final hardLimit = isIos
        ? SubscriptionConstants.srsIosMaxSizeKb
        : SubscriptionConstants.srsHardMaxSizeKb;
    final target = requested ?? defaultLimit;
    if (target <= 0) return defaultLimit;
    return target > hardLimit ? hardLimit : target;
  }

  static List<({int index, Uri url})> _dedupeMirrors(
    String primary,
    List<String> backups,
  ) {
    final seen = <Uri>{};
    final result = <({int index, Uri url})>[];
    final candidates = [primary, ...backups];
    for (var i = 0; i < candidates.length; i++) {
      final uri = _parseSource(candidates[i]);
      if (uri == null || !seen.add(uri)) continue;
      result.add((index: i, url: uri));
      if (result.length >= SubscriptionConstants.srsMaxMirrors) break;
    }
    return result;
  }

  static RuleSetFetchResult _lkgOrFailure(
    CachedRuleSet? cached,
    String error,
  ) =>
      cached == null
          ? RuleSetFetchResult(
              status: RuleSetFetchStatus.failed,
              error: error,
            )
          : RuleSetFetchResult(
              status: RuleSetFetchStatus.lkgFallback,
              ruleSet: cached,
              error: error,
            );
}

Uri? _parseSource(String raw) =>
    SubscriptionUrlPolicy.parse(raw.trim(), allowHttpInDebug: false)
        ?.removeFragment();

String _sourceHash(Uri source) => _hash(utf8.encode(source.toString()));

String _hash(List<int> bytes) => crypto.sha256.convert(bytes).toString();

String? _normalizeHash(String? hash) {
  final normalized = hash?.trim().toLowerCase();
  return normalized == null || normalized.isEmpty ? null : normalized;
}
