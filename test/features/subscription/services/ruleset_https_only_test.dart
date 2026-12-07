import 'dart:typed_data';

import 'package:fetu/features/subscription/services/ruleset_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('набор правил по http:// отклоняется без обращения в сеть', () async {
    var calls = 0;
    final manager = RuleSetCacheManager(
      fetcher: (url, etag) async {
        calls++;
        return RuleSetDownload(
          statusCode: 200,
          bytes: Uint8List.fromList([1, 2, 3]),
        );
      },
    );

    final result = await manager.fetch(
      id: 'plain',
      url: 'http://cdn.example/r.srs',
    );

    expect(calls, 0);
    expect(result.status, RuleSetFetchStatus.failed);
  });

  test('http-зеркало пропускается, https-зеркало принимается', () async {
    final fetched = <String>[];
    final manager = RuleSetCacheManager(
      fetcher: (url, etag) async {
        fetched.add(url);
        return RuleSetDownload(
          statusCode: 200,
          bytes: Uint8List.fromList([1, 2, 3]),
        );
      },
    );

    final result = await manager.fetch(
      id: 'mixed',
      url: 'http://cdn.example/r.srs',
      backupUrls: const ['https://mirror.example/r.srs'],
    );

    expect(fetched, ['https://mirror.example/r.srs']);
    expect(result.status, RuleSetFetchStatus.updated);
  });
}
