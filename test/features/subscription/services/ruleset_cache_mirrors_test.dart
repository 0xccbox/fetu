import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/features/subscription/services/ruleset_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  late TestStorage storage;
  late Directory tempDir;

  setUp(() async {
    storage = TestStorage();
    tempDir = await Directory.systemTemp.createTemp('fetu_srs_disk_test_');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('RuleSetCacheManager — дисковое хранение и зеркала', () {
    test(
        'сохраняет .srs атомарно на диск, а в KeyValueStorage — только метаданные без Base64',
        () async {
      final bytes = Uint8List.fromList([11, 22, 33, 44, 55]);
      final manager = RuleSetCacheManager(
        storage: storage,
        cacheDirProvider: () async => tempDir,
        fetcher: (url, etag) async => RuleSetDownload(
          statusCode: 200,
          bytes: bytes,
          etag: 'etag-1',
        ),
      );

      final result = await manager.fetch(
        id: 'geo-ru',
        url: 'https://cdn.example/geo-ru.srs',
      );

      expect(result.status, RuleSetFetchStatus.updated);
      expect(result.ruleSet!.filePath, isNotNull);
      final file = File(result.ruleSet!.filePath!);
      expect(file.existsSync(), isTrue);
      expect(await file.readAsBytes(), bytes);

      // В Hive/storage не должно быть base64 поля data.
      final rawMeta = await storage.read(
        key: RuleSetCacheManager.storageKeyFor(
          RuleSetCacheManager.cacheKeyFor(
            'geo-ru',
            Uri.parse('https://cdn.example/geo-ru.srs'),
          ),
        ),
      );
      final decodedMeta = jsonDecode(rawMeta!) as Map<String, dynamic>;
      expect(decodedMeta.containsKey('data'), isFalse);
      expect(decodedMeta.containsKey('file_path'), isFalse);
      expect(decodedMeta['on_disk'], isTrue);
      expect(decodedMeta['size_bytes'], bytes.length);

      // Повторное чтение с диска валидирует sha256.
      final cached = await manager.cachedSet(
        'geo-ru',
        url: 'https://cdn.example/geo-ru.srs',
      );
      expect(cached, isNotNull);
      expect(cached!.bytes, bytes);
      expect(cached.filePath, file.path);
    });

    test('подмена .srs на диске обнаруживается по sha256 и отбрасывается',
        () async {
      final bytes = Uint8List.fromList([1, 2, 3]);
      final manager = RuleSetCacheManager(
        storage: storage,
        cacheDirProvider: () async => tempDir,
        fetcher: (_, __) async => RuleSetDownload(
          statusCode: 200,
          bytes: bytes,
          etag: 'e1',
        ),
      );

      final res = await manager.fetch(id: 'tamper', url: 'https://a/t.srs');
      await File(res.ruleSet!.filePath!).writeAsBytes([9, 9, 9]);

      expect(await manager.cachedSet('tamper', url: 'https://a/t.srs'), isNull);
    });

    test('кэш игнорирует путь из метаданных и не читает посторонний файл',
        () async {
      const url = 'https://cdn.example/r.srs';
      const id = 'local';
      final bytes = Uint8List.fromList([4, 5, 6]);
      final manager = RuleSetCacheManager(
        storage: storage,
        cacheDirProvider: () async => tempDir,
        fetcher: (_, __) async =>
            RuleSetDownload(statusCode: 200, bytes: bytes),
      );
      final result = await manager.fetch(id: id, url: url);
      final cacheKey =
          RuleSetCacheManager.storageKeyFor(result.ruleSet!.cacheKey);
      final expectedFile = File(result.ruleSet!.filePath!);
      final outside =
          await File('${tempDir.path}${Platform.pathSeparator}unrelated.bin')
              .writeAsBytes(bytes);
      final metadata = jsonDecode((await storage.read(key: cacheKey))!)
          as Map<String, dynamic>;
      metadata['file_path'] = outside.path;
      await storage.write(key: cacheKey, value: jsonEncode(metadata));
      expect(
        (await manager.cachedSet(id, url: url))?.filePath,
        expectedFile.path,
      );
      await expectedFile.delete();
      expect(await manager.cachedSet(id, url: url), isNull);
      await manager.invalidate(id, url: url);
      expect(await outside.exists(), isTrue);
    });

    test('старый кэш переносится только по хешу из подписки, без старого ETag',
        () async {
      const id = 'legacy';
      const url = 'https://cdn.example/legacy.srs';
      final bytes = Uint8List.fromList([4, 8, 12]);
      final hash = crypto.sha256.convert(bytes).toString();
      final path = '${tempDir.path}${Platform.pathSeparator}$id.srs';
      final file = await File(path).writeAsBytes(bytes);
      await storage.write(
        key: RuleSetCacheManager.storageKeyFor(id),
        value: jsonEncode({
          'file_path': '$path.untrusted',
          'etag': 'legacy-tag',
          'sha256': hash,
        }),
      );
      final manager = RuleSetCacheManager(
        storage: storage,
        cacheDirProvider: () async => tempDir,
        fetcher: (_, etag) async {
          expect(etag, isNull);
          return null;
        },
      );
      expect(
        (await manager.fetch(id: id, url: url)).status,
        RuleSetFetchStatus.failed,
      );
      final mismatch =
          await manager.fetch(id: id, url: url, expectedSha256: '0' * 64);
      expect(mismatch.status, RuleSetFetchStatus.failed);
      final migrated =
          await manager.fetch(id: id, url: url, expectedSha256: hash);
      expect(migrated.status, RuleSetFetchStatus.lkgFallback);
      expect(migrated.ruleSet!.bytes, bytes);
      expect(migrated.ruleSet!.filePath, isNot(file.path));
      expect(await file.exists(), isTrue);
    });

    test('перебирает backupUrls при отказе/блокировке основного зеркала',
        () async {
      final bytes = Uint8List.fromList([7, 8, 9, 10]);
      final triedUrls = <String>[];
      final manager = RuleSetCacheManager(
        storage: storage,
        cacheDirProvider: () async => tempDir,
        fetcher: (url, etag) async {
          triedUrls.add(url);
          if (url.contains('github.com')) return null; // заблокирован
          if (url.contains('bad-sha')) {
            return RuleSetDownload(
              statusCode: 200,
              bytes: Uint8List.fromList([0, 0]),
            );
          }
          return RuleSetDownload(statusCode: 200, bytes: bytes, etag: 'm3');
        },
      );

      final expectedSha = crypto.sha256.convert(bytes).toString();
      final result = await manager.fetch(
        id: 'unblock',
        url: 'https://github.com/blocked.srs',
        backupUrls: const [
          'https://bad-sha.example/unblock.srs',
          'https://cdn.mirror.example/unblock.srs',
        ],
        expectedSha256: expectedSha,
      );

      expect(result.status, RuleSetFetchStatus.updated);
      expect(result.usedMirrorIndex, 2);
      expect(triedUrls, hasLength(3));
      expect(result.ruleSet!.bytes, bytes);
    });

    test('уважает индивидуальный maxSizeKb и ограничивает его hard-лимитом',
        () async {
      final manager = RuleSetCacheManager(
        storage: storage,
        cacheDirProvider: () async => tempDir,
        fetcher: (_, __) async => RuleSetDownload(
          statusCode: 200,
          bytes: Uint8List(3 * 1024),
        ),
      );

      final rejected = await manager.fetch(
        id: 'small-cap',
        url: 'https://cdn/s.srs',
        maxSizeKb: 2,
      );
      expect(rejected.status, RuleSetFetchStatus.failed);
      expect(rejected.error, contains('лимит'));

      // Попытка провайдера указать 100 МБ всё равно режется srsHardMaxSizeKb.
      final hugeManager = RuleSetCacheManager(
        storage: storage,
        cacheDirProvider: () async => tempDir,
        fetcher: (_, __) async => RuleSetDownload(
          statusCode: 200,
          bytes: Uint8List(SubscriptionConstants.srsHardMaxSizeKb * 1024 + 1),
        ),
      );
      final clamped = await hugeManager.fetch(
        id: 'huge',
        url: 'https://cdn/h.srs',
        maxSizeKb: 999999,
      );
      expect(clamped.status, RuleSetFetchStatus.failed);
    });

    test('invalidate удаляет и метаданные, и файл .srs на диске', () async {
      final manager = RuleSetCacheManager(
        storage: storage,
        cacheDirProvider: () async => tempDir,
        fetcher: (_, __) async => RuleSetDownload(
          statusCode: 200,
          bytes: Uint8List.fromList([42]),
        ),
      );

      final res = await manager.fetch(id: 'drop', url: 'https://cdn/d.srs');
      final file = File(res.ruleSet!.filePath!);
      expect(file.existsSync(), isTrue);

      await manager.invalidate('drop', url: 'https://cdn/d.srs');
      expect(file.existsSync(), isFalse);
      expect(await manager.cachedSet('drop', url: 'https://cdn/d.srs'), isNull);
    });
  });
}
