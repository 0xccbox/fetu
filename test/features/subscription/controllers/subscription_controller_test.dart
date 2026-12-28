import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:dio/dio.dart';
import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/subscription_error.dart';
import 'package:fetu/features/subscription/services/ruleset_cache_manager.dart';
import 'package:fetu/features/subscription/services/subscription_fetcher.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';

class _ScriptedRuleSetManager extends RuleSetCacheManager {
  _ScriptedRuleSetManager(this._handler);

  final Future<RuleSetFetchResult> Function(int call) _handler;
  int calls = 0;

  @override
  Future<RuleSetFetchResult> fetch({
    required String id,
    required String url,
    List<String> backupUrls = const <String>[],
    String? expectedSha256,
    int? maxSizeKb,
  }) {
    return _handler(++calls);
  }
}

class _GatedReadStorage extends TestStorage {
  Completer<void>? gate;
  bool failRead = false;

  @override
  Future<String?> read({required String key}) async {
    final pending = gate;
    if (pending != null) await pending.future;
    if (failRead) throw StateError('storage unavailable');
    return super.read(key: key);
  }
}

class _DeleteFailingStorage extends TestStorage {
  bool failDelete = true;

  @override
  Future<void> delete({required String key}) async {
    if (failDelete) throw StateError('storage unavailable');
    await super.delete(key: key);
  }
}

RuleSetFetchResult _readyRuleSet(String id, Uint8List bytes, String sha) {
  final url = Uri.parse('https://cdn.example/$id.srs');
  return RuleSetFetchResult(
    status: RuleSetFetchStatus.updated,
    ruleSet: CachedRuleSet(
      bytes: bytes,
      etag: '"v1"',
      sha256: sha,
      cachedAt: DateTime(2026, 12, 24),
      cacheKey: RuleSetCacheManager.cacheKeyFor(id, url),
      sourceHash: 'source',
    ),
  );
}

void main() {
  late TestStorage storage;
  late String fetchedResponse;

  SubscriptionController controller() => SubscriptionController(
        storage: storage,
        fetcher: (_) async => fetchedResponse,
      );

  setUp(() {
    storage = TestStorage();
    fetchedResponse = '';
  });

  group('SubscriptionController', () {
    test('initialize запускает загрузку сразу, ready ждёт завершения',
        () async {
      fetchedResponse = asJson(minimalSubscription());
      final first = controller();
      await first.addFromUrl('https://provider/sub');
      first.dispose();

      final second = controller();
      addTearDown(second.dispose);
      final loading = second.initialize();
      expect(second.isLoading, isTrue);
      expect(second.isInitialized, isFalse);

      await second.ready;
      await loading;
      expect(second.isInitialized, isTrue);
      expect(second.isLoading, isFalse);
      expect(second.subscription?.name, 'Test VPN');

      // Повторный вызов — реальная попытка перечитать запись (например, retry).
      fetchedResponse = asJson({
        ...minimalSubscription(),
        'name': 'Reloaded VPN',
      });
      final other = controller();
      await other.addFromRaw(fetchedResponse);
      other.dispose();
      await second.initialize();
      expect(second.subscription?.name, 'Reloaded VPN');
    });

    test(
        'повторный initialize во время загрузки возвращает тот же Future '
        '(B76)', () async {
      fetchedResponse = asJson(minimalSubscription());
      final source = controller();
      await source.addFromUrl('https://provider/sub');
      source.dispose();

      final gated = _GatedReadStorage();
      await gated.write(
        key: SubscriptionConstants.storageKey,
        value: await storage.read(key: SubscriptionConstants.storageKey) ?? '',
      );
      gated.gate = Completer<void>();
      final c =
          SubscriptionController(storage: gated, fetcher: (_) async => '');
      addTearDown(c.dispose);

      final first = c.initialize();
      final second = c.initialize();
      expect(identical(first, second), isTrue);
      gated.gate!.complete();
      await Future.wait([first, second]);
      expect(c.isInitialized, isTrue);
    });

    test('после сбоя чтения initialize пробует снова и обновляет ready (B76)',
        () async {
      fetchedResponse = asJson(minimalSubscription());
      final source = controller();
      await source.addFromUrl('https://provider/sub');
      source.dispose();

      final gated = _GatedReadStorage();
      await gated.write(
        key: SubscriptionConstants.storageKey,
        value: await storage.read(key: SubscriptionConstants.storageKey) ?? '',
      );
      gated.failRead = true;
      final c =
          SubscriptionController(storage: gated, fetcher: (_) async => '');
      addTearDown(c.dispose);

      await c.initialize();
      expect(c.restoreFailed, isTrue);
      expect(c.subscription, isNull);

      gated.failRead = false;
      await c.initialize();
      await c.ready;
      expect(c.restoreFailed, isFalse);
      expect(c.subscription, isNotNull);
    });

    test('initialize без записи — пустое состояние', () async {
      final controller_ = controller();
      await controller_.initialize();

      expect(controller_.subscription, isNull);
      expect(controller_.errorMessage, isNull);
      controller_.dispose();
    });

    test('addFromRaw парсит и сохраняет подписку', () async {
      final controller_ = controller();
      await controller_.addFromRaw(asJson(minimalSubscription()));

      expect(controller_.subscription, isNotNull);
      expect(controller_.subscription!.name, 'Test VPN');
      expect(controller_.nodes, hasLength(1));
      expect(controller_.errorMessage, isNull);
      controller_.dispose();
    });

    test('addFromUrl скачивает по URL и запоминает URL', () async {
      fetchedResponse = asJson(minimalSubscription());
      final controller_ = controller();

      await controller_.addFromUrl('https://provider/sub');

      expect(controller_.subscription, isNotNull);
      expect(controller_.subscriptionUrl, 'https://provider/sub');
      controller_.dispose();
    });

    test('addFromUrl удаляет NUL-байты и сохраняет URI-подписку при рестарте',
        () async {
      String? requestedUrl;
      final hy2Links = base64Encode(
        utf8.encode(
          'hysteria2://pw@vpn.example.com:8443?sni=edge.example.com#%F0%9F%87%A9%F0%9F%87%AA%20DE',
        ),
      );
      final controller1 = SubscriptionController(
        storage: storage,
        fetcher: (url) async {
          requestedUrl = url;
          return hy2Links;
        },
      );

      await controller1.addFromUrl(
        'https://sub.example.com/token\u0000\u0000\n',
      );
      expect(requestedUrl, 'https://sub.example.com/token');
      expect(controller1.nodes, hasLength(1));
      controller1.dispose();

      final controller2 = controller();
      await controller2.initialize();
      expect(controller2.errorCode, isNull);
      expect(controller2.nodes, hasLength(1));
      expect(controller2.nodes.single.primaryAddress, 'vpn.example.com');
      controller2.dispose();
    });

    test('невалидная подписка → ошибка, старая не теряется', () async {
      fetchedResponse = asJson(minimalSubscription());
      final controller_ = controller();
      await controller_.addFromUrl('https://provider/sub');
      final before = controller_.subscription;

      fetchedResponse = 'garbage {{{';
      await controller_.refresh();

      expect(
        controller_.subscription,
        same(before),
        reason: 'при сбое обновления остаётся прежняя подписка',
      );
      expect(controller_.errorMessage, isNotNull);
      controller_.dispose();
    });

    test('неудачное обновление не подменяет URL (C3)', () async {
      // Подписка без URL в теле: адрес берём только из сохранённой ссылки.
      final body = minimalSubscription();
      body.remove('update');
      fetchedResponse = asJson(body);
      final controller_ = controller();
      await controller_.addFromUrl('https://provider/sub');
      expect(controller_.subscriptionUrl, 'https://provider/sub');

      // Обновление по тому же адресу падает — URL остаётся прежним.
      fetchedResponse = '';
      await controller_.refresh();
      expect(controller_.errorCode, isNotNull);
      expect(controller_.subscriptionUrl, 'https://provider/sub');
      controller_.dispose();
    });

    test('refresh обновляет данные по сохранённому URL', () async {
      fetchedResponse = asJson(minimalSubscription());
      final controller_ = controller();
      await controller_.addFromUrl('https://provider/sub');

      final updated = {
        ...minimalSubscription(),
        'name': 'Test VPN v2',
      };
      fetchedResponse = asJson(updated);
      await controller_.refresh();

      expect(controller_.subscription!.name, 'Test VPN v2');
      controller_.dispose();
    });

    test('refresh без URL → понятная ошибка', () async {
      final controller_ = controller();
      await controller_.addFromRaw(asJson(minimalSubscription()));

      await controller_.refresh();

      expect(controller_.errorMessage, contains('URL'));
      controller_.dispose();
    });

    test('addFromUrl разрешает новый путь на том же источнике', () async {
      fetchedResponse = asJson({
        ...minimalSubscription(),
        'update': {'url': 'https://api.provider/v2/sub'},
      });
      final controller_ = controller();

      await controller_.addFromUrl('https://api.provider/sub');

      expect(controller_.subscriptionUrl, 'https://api.provider/v2/sub');
      controller_.dispose();
    });

    test('update.url не меняет источник подписки', () async {
      fetchedResponse = asJson({
        ...minimalSubscription(),
        'update': {'url': 'https://mirror.example/sub'},
      });
      final controller_ = controller();
      addTearDown(controller_.dispose);
      await controller_.addFromUrl('https://primary.example/sub');
      expect(controller_.subscriptionUrl, 'https://primary.example/sub');
    });

    test('подписка восстанавливается из хранилища после рестарта', () async {
      fetchedResponse = asJson(minimalSubscription());
      final first = controller();
      await first.addFromUrl('https://provider/sub');
      first.dispose();

      fetchedResponse = '';
      final second = controller();
      await second.initialize();

      expect(second.subscription, isNotNull);
      expect(second.subscription!.name, 'Test VPN');
      expect(second.subscriptionUrl, 'https://provider/sub');
      second.dispose();
    });

    test(
        'base64-JSON с неподтверждённым ключом не закрепляет ключ после рестарта',
        () async {
      final rawJson = asJson({
        ...minimalSubscription(),
        'update': {
          'url': 'https://provider/sub',
          'signature_public_key': base64Encode(List<int>.filled(32, 1)),
        },
      });
      fetchedResponse = base64Encode(utf8.encode(rawJson));
      final first = controller();
      await first.addFromUrl('https://provider/sub');
      expect(first.subscription?.update?.signaturePublicKey, isNull);
      first.dispose();

      fetchedResponse = base64Encode(utf8.encode(rawJson));
      final second = controller();
      addTearDown(second.dispose);
      await second.initialize();
      expect(second.subscription?.update?.signaturePublicKey, isNull);

      await second.refresh();
      expect(second.errorCode, isNull);
      expect(second.subscription?.name, 'Test VPN');
      expect(second.subscription?.update?.signaturePublicKey, isNull);
    });

    test('битая запись хранилища очищается без падения', () async {
      await storage.write(
        key: SubscriptionConstants.storageKey,
        value: '{{{broken',
      );
      final controller_ = controller();

      await controller_.initialize();

      expect(controller_.subscription, isNull);
      expect(controller_.errorMessage, isNotNull);
      expect(
        await storage.read(key: SubscriptionConstants.storageKey),
        isNull,
        reason: 'битая запись удалена',
      );
      controller_.dispose();
    });

    test('ошибка разбора тела подписки не удаляет сохранённую запись',
        () async {
      await storage.write(
        key: SubscriptionConstants.storageKey,
        value: jsonEncode({
          'url': 'https://provider/sub',
          'raw': asJson({'version': 2, 'name': 'Broken', 'nodes': []}),
        }),
      );
      final controller_ = controller();
      addTearDown(controller_.dispose);

      await controller_.initialize();

      expect(controller_.subscription, isNull);
      expect(controller_.errorCode, SubscriptionError.noNodes);
      expect(
        await storage.read(key: SubscriptionConstants.storageKey),
        isNotNull,
        reason: 'ошибка разбора содержимого не является поводом удалять запись',
      );
    });

    test('неудачное удаление оставляет подписку на месте', () async {
      final failingStorage = _DeleteFailingStorage();
      fetchedResponse = asJson(minimalSubscription());
      final controller_ = SubscriptionController(
        storage: failingStorage,
        fetcher: (_) async => fetchedResponse,
      );
      addTearDown(controller_.dispose);
      await controller_.addFromUrl('https://provider/sub');

      await controller_.remove();

      expect(controller_.subscription, isNotNull);
      expect(controller_.errorCode, SubscriptionError.saveFailed);
      expect(
        await failingStorage.read(key: SubscriptionConstants.storageKey),
        isNotNull,
      );
      failingStorage.failDelete = false;
      await controller_.remove();
      expect(controller_.subscription, isNull);
      expect(
        await failingStorage.read(key: SubscriptionConstants.storageKey),
        isNull,
      );
    });

    test('истёкшая подписка сохраняется для refresh после продления', () async {
      // Подписка была валидна при добавлении, истекла между запусками.
      await storage.write(
        key: SubscriptionConstants.storageKey,
        value: jsonEncode({
          'url': 'https://provider/sub',
          'raw': asJson(
            minimalSubscription(expireAt: '2020-01-01T00:00:00Z'),
          ),
        }),
      );

      final controller_ = controller();
      await controller_.initialize();

      // Запись НЕ удалена: URL пригодится после продления тарифа.
      expect(
        await storage.read(key: SubscriptionConstants.storageKey),
        isNotNull,
      );
      expect(controller_.subscription, isNull);
      expect(controller_.errorMessage, contains('истекла'));
      controller_.dispose();
    });

    test('remove очищает подписку и хранилище', () async {
      fetchedResponse = asJson(minimalSubscription());
      final controller_ = controller();
      await controller_.addFromUrl('https://provider/sub');

      await controller_.remove();

      expect(controller_.subscription, isNull);
      expect(controller_.subscriptionUrl, isNull);
      expect(
        await storage.read(key: SubscriptionConstants.storageKey),
        isNull,
      );
      controller_.dispose();
    });

    test('пустой URL отклоняется с ошибкой', () async {
      final controller_ = controller();

      await controller_.addFromUrl('   ');

      expect(controller_.subscription, isNull);
      expect(controller_.errorMessage, contains('URL'));
      controller_.dispose();
    });

    test('isLoading сбрасывается после ошибки', () async {
      fetchedResponse = 'garbage';
      final controller_ = controller();

      await controller_.addFromUrl('https://provider/sub');

      expect(controller_.isLoading, isFalse);
      expect(controller_.errorMessage, isNotNull);
      controller_.dispose();
    });

    test('syncRuleSets кэширует .srs и заполняет activeRuleSets', () async {
      final srsBytes = Uint8List.fromList([1, 2, 3, 4]);
      final expectedSha = crypto.sha256.convert(srsBytes).toString();
      final subJson = {
        ...minimalSubscription(),
        'features': {
          'split_tunnel': {
            'enabled': true,
            'rules': const [],
            'rule_sets': [
              {
                'id': 'geoip-ru',
                'url': 'https://cdn.example/geoip-ru.srs',
                'action': 'direct',
                'sha256': expectedSha,
              },
            ],
          },
        },
      };
      final manager = RuleSetCacheManager(
        storage: storage,
        fetcher: (_, __) async => RuleSetDownload(
          statusCode: 200,
          bytes: srsBytes,
          etag: '"v1"',
        ),
      );
      final controller_ = SubscriptionController(
        storage: storage,
        fetcher: (_) async => asJson(subJson),
        ruleSetCacheManager: manager,
        ruleSetFileWriter: (id, _) async => '/tmp/$id.srs',
      );

      await controller_.addFromUrl('https://provider/sub');
      await controller_.syncRuleSets();

      expect(controller_.activeRuleSets, hasLength(1));
      expect(controller_.activeRuleSets.single.tag, 'geoip-ru');
      final cacheKey = RuleSetCacheManager.cacheKeyFor(
        'geoip-ru',
        Uri.parse('https://cdn.example/geoip-ru.srs'),
      );
      expect(controller_.activeRuleSets.single.path, '/tmp/$cacheKey.srs');
      expect(controller_.activeRuleSets.single.action, RuleAction.direct);
      controller_.dispose();
    });

    test('смена URL набора в подписке убирает старый кэш (B31)', () async {
      final bytes = Uint8List.fromList([1, 2, 3, 4]);
      String ruleUrl = 'https://cdn.example/old.srs';
      var fetches = 0;
      Map<String, dynamic> subJson() => {
            ...minimalSubscription(),
            'features': {
              'split_tunnel': {
                'enabled': true,
                'rules': const [],
                'rule_sets': [
                  {
                    'id': 'geoip-ru',
                    'url': ruleUrl,
                    'action': 'direct',
                  },
                ],
              },
            },
          };
      final manager = RuleSetCacheManager(
        storage: storage,
        fetcher: (url, etag) async {
          fetches++;
          return RuleSetDownload(
            statusCode: 200,
            bytes: bytes,
            etag: 'v$fetches',
          );
        },
      );
      final c = SubscriptionController(
        storage: storage,
        fetcher: (_) async => asJson(subJson()),
        ruleSetCacheManager: manager,
        ruleSetFileWriter: (id, _) async => '/tmp/$id.srs',
      );
      addTearDown(c.dispose);
      await c.addFromUrl('https://provider/sub');
      await c.syncRuleSets();
      expect(
        await manager.cachedSet(
          'geoip-ru',
          url: 'https://cdn.example/old.srs',
        ),
        isNotNull,
      );

      ruleUrl = 'https://cdn.example/new.srs';
      await c.refresh();
      await c.syncRuleSets();

      expect(
        await manager.cachedSet(
          'geoip-ru',
          url: 'https://cdn.example/old.srs',
        ),
        isNull,
      );
      expect(
        await manager.cachedSet(
          'geoip-ru',
          url: 'https://cdn.example/new.srs',
        ),
        isNotNull,
      );
      expect(fetches, greaterThan(0));
    });

    test('remove() удаляет закэшированные .srs подписки', () async {
      final srsBytes = Uint8List.fromList([5, 6, 7, 8]);
      final expectedSha = crypto.sha256.convert(srsBytes).toString();
      final subJson = {
        ...minimalSubscription(),
        'features': {
          'split_tunnel': {
            'enabled': true,
            'rules': const [],
            'rule_sets': [
              {
                'id': 'geoip-ru',
                'url': 'https://cdn.example/geoip-ru.srs',
                'action': 'direct',
                'sha256': expectedSha,
              },
            ],
          },
        },
      };
      final manager = RuleSetCacheManager(
        storage: storage,
        fetcher: (_, __) async => RuleSetDownload(
          statusCode: 200,
          bytes: srsBytes,
          etag: '"v1"',
        ),
      );
      final controller_ = SubscriptionController(
        storage: storage,
        fetcher: (_) async => asJson(subJson),
        ruleSetCacheManager: manager,
        ruleSetFileWriter: (id, _) async => '/tmp/$id.srs',
      );

      await controller_.addFromUrl('https://provider/sub');
      await controller_.syncRuleSets();
      expect(
        await manager.cachedSet(
          'geoip-ru',
          url: 'https://cdn.example/geoip-ru.srs',
        ),
        isNotNull,
      );

      await controller_.remove();

      expect(
        await manager.cachedSet(
          'geoip-ru',
          url: 'https://cdn.example/geoip-ru.srs',
        ),
        isNull,
      );
      controller_.dispose();
    });

    test('использует fallback_urls из подписки и заголовков, сохраняет их',
        () async {
      final requested = <String>[];
      var failPrimary = false;
      final httpFetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        maxAttemptsPerUrl: 1,
        httpGet: (url, _) async {
          requested.add(url);
          if (failPrimary && url == 'https://primary.example/sub/tok') {
            throw DioException(
              requestOptions: RequestOptions(path: url),
              type: DioExceptionType.connectionError,
            );
          }
          return Response<String>(
            requestOptions: RequestOptions(path: url),
            statusCode: 200,
            data: asJson({
              ...minimalSubscription(),
              'name': failPrimary ? 'From Fallback' : 'From Primary',
              'update': {
                'url': 'https://primary.example/sub/tok',
                'fallback_urls': [
                  'https://primary.example/backup/tok',
                  'https://unapproved.example/sub/tok',
                ],
                'interval': 3600,
              },
            }),
            headers: Headers.fromMap({
              'fallback-url': ['https://primary.example/header-backup/tok'],
            }),
          );
        },
      );

      final c1 = SubscriptionController(
        storage: storage,
        httpFetcher: httpFetcher,
      );
      await c1.addFromUrl('https://primary.example/sub/tok');
      expect(c1.subscription?.name, 'From Primary');
      expect(c1.subscriptionHosts, ['primary.example']);
      expect(c1.fallbackUrls, [
        'https://primary.example/header-backup/tok',
        'https://primary.example/backup/tok',
      ]);
      c1.dispose();

      failPrimary = true;
      final c2 = SubscriptionController(
        storage: storage,
        httpFetcher: httpFetcher,
      );
      await c2.initialize();
      await c2.refresh();

      expect(c2.errorCode, isNull);
      expect(c2.subscription?.name, 'From Fallback');
      expect(requested.last, 'https://primary.example/header-backup/tok');
      c2.dispose();
    });

    test(
        'мапит HTTP-ошибки SubscriptionFetchException в коды SubscriptionError',
        () async {
      for (final (status, expected) in const [
        (403, SubscriptionError.accessDenied),
        (404, SubscriptionError.notFound),
        (502, SubscriptionError.serverError),
      ]) {
        final c = SubscriptionController(
          storage: storage,
          httpFetcher: SubscriptionHttpFetcher(
            sleep: (_) async {},
            maxAttemptsPerUrl: 1,
            httpGet: (url, _) async => Response<String>(
              requestOptions: RequestOptions(path: url),
              statusCode: status,
            ),
          ),
        );
        await c.addFromUrl('https://provider.example/sub');
        expect(c.errorCode, expected);
        c.dispose();
      }
    });

    test('ручное обновление во время фонового показывает готовый итог (B39)',
        () async {
      final gate = Completer<String>();
      var calls = 0;
      final c = SubscriptionController(
        storage: storage,
        enableAutoUpdate: true,
        fetcher: (_) {
          calls++;
          if (calls == 1) {
            return Future<String>.value(asJson(minimalSubscription()));
          }
          return gate.future;
        },
      );
      addTearDown(c.dispose);
      await c.addFromUrl('https://provider/sub');

      // Фоновое обновление (без статуса для UI).
      final background = c.updater?.triggerNow();
      for (var i = 0; i < 100 && calls < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(c.isLoading, isTrue);

      // Пользователь нажал «Обновить»: нового запроса нет, но итог придёт.
      final manual = c.refresh();
      expect(c.refreshStatus?.inProgress, isTrue);
      expect(calls, 2);
      gate.complete(asJson({...minimalSubscription(), 'name': 'Later VPN'}));
      await manual;
      await background;

      expect(calls, 2);
      expect(c.refreshStatus?.inProgress, isFalse);
      expect(c.refreshStatus?.error, isNull);
      expect(c.subscription?.name, 'Later VPN');
    });

    test('удаление и dispose во время обновления не роняют контроллер',
        () async {
      final gate = Completer<String>();
      var calls = 0;
      final c = SubscriptionController(
        storage: storage,
        fetcher: (_) {
          calls++;
          if (calls == 1) {
            return Future<String>.value(asJson(minimalSubscription()));
          }
          return gate.future;
        },
      );
      await c.addFromUrl('https://provider/sub');

      final refreshing = c.refresh();
      for (var i = 0; i < 100 && calls < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(calls, 2);
      await c.remove();
      c.dispose();
      gate.complete(asJson({...minimalSubscription(), 'name': 'Late VPN'}));

      await expectLater(refreshing, completes);
    });

    test('устаревшая синхронизация .srs не перетирает свежий результат',
        () async {
      final bytes = Uint8List.fromList([1, 2, 3, 4]);
      final sha = crypto.sha256.convert(bytes).toString();
      final subJson = {
        ...minimalSubscription(),
        'features': {
          'split_tunnel': {
            'enabled': true,
            'rules': const [],
            'rule_sets': [
              {
                'id': 'geoip-ru',
                'url': 'https://cdn.example/geoip-ru.srs',
                'action': 'direct',
                'sha256': sha,
              },
            ],
          },
        },
      };
      final gate = Completer<RuleSetFetchResult>();
      final manager = _ScriptedRuleSetManager((call) {
        if (call == 2) return gate.future;
        return Future<RuleSetFetchResult>.value(
          _readyRuleSet('geoip-ru', bytes, sha),
        );
      });
      final c = SubscriptionController(
        storage: storage,
        fetcher: (_) async => asJson(subJson),
        ruleSetCacheManager: manager,
        ruleSetFileWriter: (id, _) async => '/tmp/$id.srs',
      );
      addTearDown(c.dispose);
      await c.addFromUrl('https://provider/sub');
      for (var i = 0; i < 100 && c.ruleSetStatuses.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(c.activeRuleSets, hasLength(1));
      expect(manager.calls, 1);

      final stale = c.syncRuleSets();
      for (var i = 0; i < 100 && manager.calls < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(manager.calls, 2);
      await c.syncRuleSets();
      expect(c.activeRuleSets, hasLength(1));

      gate.complete(
        const RuleSetFetchResult(status: RuleSetFetchStatus.failed),
      );
      await stale;
      expect(c.activeRuleSets, hasLength(1));
      expect(c.hasPendingRuleSetRetries, isFalse);
    });
  });
}
