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
/// При любой ошибке скачивания возвращается Last-Known-Good кэш.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/subscription_constants.dart';
import '../../../core/network/bounded_body_reader.dart';
import '../../../core/network/http_connection_pool.dart';
import '../../../core/storage/key_value_storage.dart';
import 'subscription_url_policy.dart';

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
    this.filePath,
  });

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

  /// Метаданные без бинарных данных (для дискового режима без раздувания Hive).
  Map<String, dynamic> toMetadataJson({required String path}) => {
        'etag': etag,
        'sha256': sha256,
        'cached_at': cachedAt.toIso8601String(),
        'size_bytes': bytes.length,
        'file_path': path,
      };

  /// Сериализует полную запись в JSON (fallback для сред без ФС/тестов).
  Map<String, dynamic> toJson() => {
        'etag': etag,
        'sha256': sha256,
        'cached_at': cachedAt.toIso8601String(),
        'data': base64Encode(bytes),
      };

  /// Восстанавливает запись из JSON (legacy или fallback без дискового кэша).
  static CachedRuleSet? fromJson(Map<String, dynamic> json) {
    final data = json['data'] as String?;
    if (data == null) return null;
    try {
      return CachedRuleSet(
        bytes: base64Decode(data),
        etag: json['etag'] as String? ?? '',
        sha256: json['sha256'] as String? ?? '',
        cachedAt: DateTime.tryParse(json['cached_at'] as String? ?? '') ??
            DateTime.now(),
      );
    } on FormatException {
      return null;
    }
  }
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
  })  : _storage = storage,
        _fetcher = fetcher ?? _defaultFetcher,
        _cacheDirProvider = cacheDirProvider;

  final KeyValueStorage? _storage;
  final RuleSetFetcher _fetcher;
  final RuleSetCacheDirProvider? _cacheDirProvider;

  /// Ключ хранилища для метаданных набора.
  static String storageKeyFor(String id) =>
      '${SubscriptionConstants.srsCacheKeyPrefix}$id';

  /// Безопасное имя `.srs`-файла на диске для [id].
  static String safeFileName(String id) =>
      '${id.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}.srs';

  /// Загружает rule-set с перебором зеркал, кэшированием по ETag и LKG-fallback.
  ///
  /// [id] — стабильный идентификатор набора; [url] — основной источник;
  /// [backupUrls] — резервные зеркала (используются при сбое основного);
  /// [expectedSha256] — ожидаемый sha256 (если задан — несовпавшие данные отбрасываются);
  /// [maxSizeKb] — лимит размера набора (ограничивается [SubscriptionConstants.srsHardMaxSizeKb]
  /// или [SubscriptionConstants.srsIosMaxSizeKb] на iOS).
  Future<RuleSetFetchResult> fetch({
    required String id,
    required String url,
    List<String> backupUrls = const <String>[],
    String? expectedSha256,
    int? maxSizeKb,
  }) async {
    final cached = await _loadCached(id);
    final effectiveMaxKb = clampMaxSizeKb(maxSizeKb);
    final mirrors = _dedupeMirrors(url, backupUrls);
    if (mirrors.isEmpty) {
      return _lkgOrFailure(cached, 'Не указан адрес набора правил');
    }

    String lastError = 'Сеть недоступна';
    for (var i = 0; i < mirrors.length; i++) {
      // If-None-Match отправляем только на первичное зеркало (ETag у зеркал разный).
      final etag = i == 0 ? cached?.etag : null;
      // Набор правил управляет маршрутизацией: принимаем только по TLS
      // (аудит H-2) — иначе MITM подменяет правила и выводит трафик в direct.
      if (!SubscriptionUrlPolicy.isSecureHttps(mirrors[i])) {
        lastError = 'Разрешён только https';
        continue;
      }
      final download = await _fetcher(mirrors[i], etag);

      if (download == null) {
        lastError = 'Сеть недоступна';
        continue;
      }
      if (download.statusCode == 304 && cached != null) {
        return RuleSetFetchResult(
          status: RuleSetFetchStatus.notModified,
          ruleSet: cached,
          usedMirrorIndex: i,
        );
      }
      if (download.statusCode != 200 || download.bytes == null) {
        lastError = 'Некорректный ответ сервера';
        continue;
      }

      final bytes = download.bytes!;
      if (bytes.length > effectiveMaxKb * 1024) {
        lastError = 'Набор превышает лимит $effectiveMaxKb KB';
        continue;
      }

      final sha256 = crypto.sha256.convert(bytes).toString();
      if (expectedSha256 != null &&
          expectedSha256.isNotEmpty &&
          sha256 != expectedSha256) {
        lastError = 'sha256 не совпал';
        continue;
      }

      final writtenPath = await _writeDiskFile(id, bytes);
      final fresh = CachedRuleSet(
        bytes: bytes,
        etag: download.etag ?? '',
        sha256: sha256,
        cachedAt: DateTime.now(),
        filePath: writtenPath,
      );
      await _storeMetadata(id, fresh);

      return RuleSetFetchResult(
        status: RuleSetFetchStatus.updated,
        ruleSet: fresh,
        usedMirrorIndex: i,
      );
    }

    return _lkgOrFailure(cached, lastError);
  }

  /// Возвращает кэшированный набор без сети (LKG).
  Future<CachedRuleSet?> cachedSet(String id) => _loadCached(id);

  /// Удаляет кэш набора (метаданные и файл на диске).
  Future<void> invalidate(String id) async {
    final storage = _storage;
    if (storage != null) {
      await storage.delete(key: storageKeyFor(id));
    }
    final dir = await _resolveCacheDir();
    if (dir != null) {
      final file =
          File('${dir.path}${Platform.pathSeparator}${safeFileName(id)}');
      if (file.existsSync()) {
        try {
          await file.delete();
        } catch (_) {}
      }
    }
  }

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

  static List<String> _dedupeMirrors(String primary, List<String> backups) {
    final seen = <String>{};
    final result = <String>[];
    for (final candidate in [primary, ...backups]) {
      final trimmed = candidate.trim();
      if (trimmed.isEmpty || !seen.add(trimmed)) continue;
      result.add(trimmed);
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

  Future<Directory?> _resolveCacheDir() async {
    final provider = _cacheDirProvider;
    if (provider == null) return null;
    try {
      final dir = await provider();
      if (dir == null) return null;
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  /// Атомарно записывает `.srs` на диск через временный файл `.tmp` → rename.
  Future<String?> _writeDiskFile(String id, Uint8List bytes) async {
    final dir = await _resolveCacheDir();
    if (dir == null) return null;
    final targetPath =
        '${dir.path}${Platform.pathSeparator}${safeFileName(id)}';
    final tmpFile = File('$targetPath.tmp');
    try {
      await tmpFile.writeAsBytes(bytes, flush: true);
      final target = File(targetPath);
      if (target.existsSync()) {
        await target.delete();
      }
      await tmpFile.rename(targetPath);
      return targetPath;
    } catch (_) {
      try {
        if (tmpFile.existsSync()) await tmpFile.delete();
      } catch (_) {}
      return null;
    }
  }

  Future<CachedRuleSet?> _loadCached(String id) async {
    final storage = _storage;
    if (storage == null) return null;
    try {
      final raw = await storage.read(key: storageKeyFor(id));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      // 1. Дисковый формат (только метаданные в KeyValueStorage, байты на диске).
      final filePath = decoded['file_path'] as String?;
      if (filePath != null && filePath.isNotEmpty) {
        final file = File(filePath);
        if (!file.existsSync()) return null;
        final bytes = await file.readAsBytes();
        final storedSha = decoded['sha256'] as String? ?? '';
        final actualSha = crypto.sha256.convert(bytes).toString();
        if (storedSha.isNotEmpty && actualSha != storedSha) {
          return null;
        }
        return CachedRuleSet(
          bytes: bytes,
          etag: decoded['etag'] as String? ?? '',
          sha256: storedSha.isNotEmpty ? storedSha : actualSha,
          cachedAt: DateTime.tryParse(decoded['cached_at'] as String? ?? '') ??
              DateTime.now(),
          filePath: filePath,
        );
      }

      // 2. Fallback / legacy-формат с base64 в хранилище (для сред без ФС и миграции).
      final cached = CachedRuleSet.fromJson(decoded);
      if (cached == null) return null;
      final actualSha = crypto.sha256.convert(cached.bytes).toString();
      if (cached.sha256.isNotEmpty && actualSha != cached.sha256) {
        return null;
      }
      // Если дисковый кэш уже доступен — мигрируем запись на диск, очищая Hive от base64.
      final migratedPath = await _writeDiskFile(id, cached.bytes);
      if (migratedPath != null) {
        final migrated = CachedRuleSet(
          bytes: cached.bytes,
          etag: cached.etag,
          sha256: cached.sha256.isNotEmpty ? cached.sha256 : actualSha,
          cachedAt: cached.cachedAt,
          filePath: migratedPath,
        );
        await _storeMetadata(id, migrated);
        return migrated;
      }
      return cached;
    } catch (_) {
      return null;
    }
  }

  Future<void> _storeMetadata(String id, CachedRuleSet ruleSet) async {
    final storage = _storage;
    if (storage == null) return;
    try {
      final payload = ruleSet.filePath != null
          ? ruleSet.toMetadataJson(path: ruleSet.filePath!)
          : ruleSet.toJson();
      await storage.write(
        key: storageKeyFor(id),
        value: jsonEncode(payload),
      );
    } catch (_) {
      // Кэш — оптимизация: сбой записи не должен ломать обновление.
    }
  }

  /// Сетевой загрузчик по умолчанию: Dio из общего пула (правило 3).
  static Future<RuleSetDownload?> _defaultFetcher(
    String url,
    String? etag,
  ) async {
    try {
      final response =
          await HttpConnectionPool.instance.client.get<ResponseBody>(
        url,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: SubscriptionConstants.srsDownloadTimeout,
          validateStatus: (status) => status == 200 || status == 304,
          headers: {
            if (etag != null && etag.isNotEmpty) 'If-None-Match': etag,
          },
        ),
      );
      final body = response.data;
      // Тело читается потоком с обрывом по жёсткому лимиту (аудит H-6).
      final bytes = body == null || response.statusCode == 304
          ? null
          : await readBoundedBody(
              body,
              SubscriptionConstants.srsHardMaxSizeKb * 1024,
            );
      return RuleSetDownload(
        statusCode: response.statusCode ?? 0,
        etag: response.headers.value('etag'),
        bytes: bytes == null || bytes.isEmpty ? null : bytes,
      );
    } on DioException {
      return null;
    } on ResponseTooLargeException {
      return null;
    }
  }
}
