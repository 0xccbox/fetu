part of 'ruleset_cache_manager.dart';

/// Хранит байты и метаданные проверенного набора, восстанавливая путь из ключа.
final class _RuleSetCacheStorage {
  const _RuleSetCacheStorage(this._storage, this._directoryProvider);

  final KeyValueStorage? _storage;
  final RuleSetCacheDirProvider? _directoryProvider;
  static final _digestPattern = RegExp(r'^[a-f0-9]{64}$');
  static final _cacheKeyPattern = RegExp(r'^v2-[a-f0-9]{64}$');

  Future<CachedRuleSet?> read(
    String cacheKey,
    int maxBytes,
    String? expected,
    Set<String> allowedSources,
  ) async {
    try {
      final metadata = await _readMetadata(cacheKey);
      if (metadata == null) return null;
      final source = metadata['source_hash'];
      final sha = metadata['sha256'];
      if (source is! String ||
          !allowedSources.contains(source) ||
          sha is! String ||
          !_digestPattern.hasMatch(sha) ||
          (expected != null && expected != sha)) {
        return null;
      }
      final fileName =
          metadata['on_disk'] == true ? _fileName(cacheKey, sha) : null;
      final (bytes, path) = await _readBytes(metadata, fileName, maxBytes);
      if (bytes == null || _hash(bytes) != sha) return null;
      return CachedRuleSet(
        cacheKey: cacheKey,
        sourceHash: source,
        bytes: bytes,
        etag: _text(metadata, 'etag'),
        sha256: sha,
        cachedAt: _cachedAt(metadata),
        filePath: path,
      );
    } on Object {
      // Недоступные или повреждённые записи восстанавливаются из сети.
      return null;
    }
  }

  Future<CachedRuleSet?> migrate(
    String legacyId,
    String cacheKey,
    int maxBytes,
    String expected,
    String source,
  ) async {
    if (!_digestPattern.hasMatch(expected)) return null;
    try {
      final metadata = await _readMetadata(legacyId);
      if (metadata == null || metadata.containsKey('source_hash')) return null;
      // В старых записях URL не хранился. Метаданные указывают лишь режим
      // хранения, а файл ищем по старому имени внутри того же каталога.
      final legacyFileName = metadata['file_path'] is String
          ? '${legacyId.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}.srs'
          : null;
      final (bytes, _) = await _readBytes(metadata, legacyFileName, maxBytes);
      if (bytes == null || _hash(bytes) != expected) return null;
      // ETag старой записи нельзя связать с конкретным зеркалом.
      return await save(
        cacheKey,
        source,
        bytes,
        expected,
        '',
        _cachedAt(metadata),
      );
    } on Object {
      return null;
    }
  }

  Future<CachedRuleSet> save(
    String cacheKey,
    String source,
    Uint8List bytes,
    String sha,
    String etag,
    DateTime cachedAt,
  ) async {
    final directory = await _directory();
    final path = directory == null
        ? null
        : await writeFile(directory, cacheKey, sha, bytes);
    try {
      await _storage?.write(
        key: RuleSetCacheManager.storageKeyFor(cacheKey),
        value: jsonEncode({
          'source_hash': source,
          'sha256': sha,
          'etag': etag,
          'cached_at': cachedAt.toIso8601String(),
          'size_bytes': bytes.length,
          if (path != null) 'on_disk': true else 'data': base64Encode(bytes),
        }),
      );
    } on Object {
      // Ошибка записи метаданных не отменяет проверку сетевого ответа.
    }
    return CachedRuleSet(
      cacheKey: cacheKey,
      sourceHash: source,
      bytes: bytes,
      etag: etag,
      sha256: sha,
      cachedAt: cachedAt,
      filePath: path,
    );
  }

  Future<void> invalidate(String cacheKey) async {
    Map<String, dynamic>? metadata;
    try {
      metadata = await _readMetadata(cacheKey);
    } on FormatException {
      // Повреждённые метаданные тоже можно удалить.
    }
    await _storage?.delete(key: RuleSetCacheManager.storageKeyFor(cacheKey));
    final sha = metadata?['sha256'];
    final directory = await _directory();
    if (directory == null || sha is! String || !_digestPattern.hasMatch(sha)) {
      return;
    }
    final file = _localFile(directory, _fileName(cacheKey, sha));
    if (await FileSystemEntity.type(file.path, followLinks: false) ==
        FileSystemEntityType.file) {
      await file.delete();
    }
  }

  Future<void> clearDirectory() async {
    final directory = await _directory();
    if (directory == null) return;
    try {
      await for (final entity in directory.list(followLinks: false)) {
        await entity.delete(recursive: true);
      }
    } on Object {
      // Отсутствующий или занятый кэш не должен срывать полный сброс.
    }
  }

  Future<Map<String, dynamic>?> _readMetadata(String cacheKey) async {
    final raw =
        await _storage?.read(key: RuleSetCacheManager.storageKeyFor(cacheKey));
    if (raw == null) return null;
    final metadata = jsonDecode(raw);
    return metadata is Map<String, dynamic> ? metadata : null;
  }

  Future<(Uint8List?, String?)> _readBytes(
    Map<String, dynamic> metadata,
    String? fileName,
    int maxBytes,
  ) async {
    if (fileName != null) {
      final directory = await _directory();
      if (directory == null) return (null, null);
      final file = _localFile(directory, fileName);
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file ||
          await file.length() > maxBytes) {
        return (null, null);
      }
      final value = await _readFile(file, maxBytes);
      return (value, file.path);
    }
    final encoded = metadata['data'];
    if (encoded is! String || encoded.length > ((maxBytes + 2) ~/ 3) * 4) {
      return (null, null);
    }
    final bytes = base64Decode(encoded);
    return (bytes.isEmpty || bytes.length > maxBytes ? null : bytes, null);
  }

  static Future<Uint8List?> _readFile(File file, int maxBytes) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in file.openRead()) {
      if (chunk.length > maxBytes - builder.length) return null;
      builder.add(chunk);
    }
    return builder.isEmpty ? null : builder.takeBytes();
  }

  Future<Directory?> _directory() async {
    try {
      final directory = await _directoryProvider?.call();
      return directory == null ? null : await _privateDirectory(directory);
    } on Object {
      return null;
    }
  }

  static Future<Directory?> _privateDirectory(Directory directory) async {
    final full = directory.absolute;
    final type = await FileSystemEntity.type(full.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      await full.create(recursive: true);
    }
    return await FileSystemEntity.type(full.path, followLinks: false) ==
            FileSystemEntityType.directory
        ? full
        : null;
  }

  static Future<String?> writeFile(
    Directory directory,
    String cacheKey,
    String sha,
    Uint8List bytes,
  ) async {
    if (!_cacheKeyPattern.hasMatch(cacheKey) || !_digestPattern.hasMatch(sha)) {
      return null;
    }
    Directory? staging;
    try {
      final private = await _privateDirectory(directory);
      if (private == null) return null;
      final target = _localFile(private, _fileName(cacheKey, sha));
      final type = await FileSystemEntity.type(target.path, followLinks: false);
      if (type != FileSystemEntityType.notFound &&
          type != FileSystemEntityType.file) {
        return null;
      }
      staging = await private.createTemp('.srs-');
      final temp = _localFile(staging, 'data');
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(target.path);
      return target.path;
    } on Object {
      return null;
    } finally {
      try {
        await staging?.delete(recursive: true);
      } on FileSystemException {
        // Приложение может очистить временный каталог при следующем обслуживании.
      }
    }
  }

  static String _fileName(String cacheKey, String sha) => '$cacheKey-$sha.srs';

  static File _localFile(Directory directory, String fileName) =>
      File('${directory.path}${Platform.pathSeparator}$fileName');

  static String _text(Map<String, dynamic> map, String key) =>
      map[key] is String ? map[key] as String : '';

  static DateTime _cachedAt(Map<String, dynamic> map) =>
      DateTime.tryParse(_text(map, 'cached_at')) ?? DateTime.now();
}
