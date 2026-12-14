import 'dart:typed_data';

import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_set_source_spec.dart';
import 'package:fetu/features/subscription/models/subscription_split_tunnel.dart';
import 'package:fetu/features/subscription/services/ruleset_cache_manager.dart';
import 'package:fetu/features/subscription/services/ruleset_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  test('одинаковые теги разных HTTPS-источников не делят кэш и файл', () async {
    const first = SubscriptionRuleSet(
      id: 'shared-tag',
      url: 'https://cdn.example/first.srs',
      action: RuleAction.direct,
    );
    const second = SubscriptionRuleSet(
      id: 'shared-tag',
      url: 'https://cdn.example/second.srs',
      action: RuleAction.direct,
    );
    var offline = false;
    final manager = RuleSetCacheManager(
      storage: TestStorage(),
      fetcher: (url, etag) async {
        if (!offline) expect(etag, isNull);
        if (offline) return null;
        return RuleSetDownload(
          statusCode: 200,
          bytes: Uint8List.fromList([url == first.url ? 1 : 2]),
          etag: 'fixture',
        );
      },
    );
    final files = <String, Uint8List>{};
    final service = RuleSetSyncService(
      manager: manager,
      fileWriter: (key, bytes) async {
        final path = '/private/$key.srs';
        files[path] = bytes;
        return path;
      },
    );
    final initial = (await service.syncAll([first])).ruleSets.single;
    final next = (await service.syncAll([second])).ruleSets.single;
    expect(initial.tag, first.id);
    expect(next.tag, second.id);
    expect(initial.path, isNot(next.path));
    expect(files[initial.path], [1]);
    expect(files[next.path], [2]);

    offline = true;
    expect((await service.syncAll([first])).ruleSets.single.path, initial.path);
    await manager.invalidate(first.id, url: first.url);
    expect((await service.syncAll([first])).ruleSets, isEmpty);
    expect((await service.syncAll([second])).ruleSets.single.path, next.path);
  });

  test('syncSpecs восстанавливает кэш cacheOnly, даже если сработало зеркало',
      () async {
    const spec = RuleSetSourceSpec(
      id: 'cat_ru',
      packId: 'pack:region:RU',
      urls: [
        'https://primary.example/ru.srs',
        'https://mirror.example/ru.srs',
      ],
      action: RuleAction.direct,
    );
    final manager = RuleSetCacheManager(
      storage: TestStorage(),
      fetcher: (url, etag) async {
        if (url.contains('primary.example')) return null;
        return RuleSetDownload(
          statusCode: 200,
          bytes: Uint8List.fromList(List.filled(2048, 7)),
          etag: 'm2',
        );
      },
    );
    final service = RuleSetSyncService(
      manager: manager,
      fileWriter: (key, _) async => '/cache/$key.srs',
    );

    final downloaded = await service.syncSpecs([spec]);
    expect(downloaded.statuses['cat_ru'], PackSyncStatus.ready);
    expect(downloaded.sizesKb['cat_ru'], 2);

    final hydrated = await service.syncSpecs([spec], cacheOnly: true);
    expect(hydrated.statuses['cat_ru'], PackSyncStatus.ready);
    expect(hydrated.ruleSetRefs['cat_ru']?.path, isNotEmpty);
  });
}
