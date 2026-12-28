import 'dart:async';

import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/features/settings/models/subscription_auto_update_interval.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/provider_refresh_summary.dart';
import 'package:fetu/features/subscription/models/subscription_error.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';

class _DelayedReadStorage extends TestStorage {
  Completer<void>? gate;

  @override
  Future<String?> read({required String key}) async {
    final pending = gate;
    if (pending != null) await pending.future;
    return super.read(key: key);
  }
}

class _ExplodingRefreshController extends SubscriptionController {
  _ExplodingRefreshController({
    super.storage,
    super.fetcher,
    super.storageKey,
  });

  bool explode = false;

  @override
  Future<void> refresh() {
    if (explode) return Future<void>.error(StateError('boom'));
    return super.refresh();
  }
}

class _FailWritesStorage extends TestStorage {
  _FailWritesStorage(this.failPart);

  final String failPart;

  /// Можно включить сбой уже после успешного добавления провайдеров.
  bool failing = true;

  @override
  Future<void> write({required String key, required String value}) async {
    if (failing && key.contains(failPart)) throw StateError('storage full');
    return super.write(key: key, value: value);
  }
}

const _urlA = 'https://a.example/sub';
const _urlB = 'https://b.example/sub';

Map<String, dynamic> _providerFixture(String name, String nodeId) => {
      ...minimalSubscription(nodes: [validNode(id: nodeId)]),
      'name': name,
    };

void main() {
  late TestStorage storage;
  late Map<String, String> responses;
  var tick = 0;

  setUp(() {
    storage = TestStorage();
    tick = 0;
    responses = {
      _urlA: asJson(_providerFixture('Provider A', 'a-1')),
      _urlB: asJson(_providerFixture('Provider B', 'b-1')),
    };
  });

  SubscriptionController build([String? key]) => SubscriptionController(
        storage: storage,
        fetcher: (url) async => responses[url] ?? 'broken',
        enableAutoUpdate: true,
        storageKey: key ?? 'subscription.active.v1',
      );

  ProvidersController providers() => ProvidersController(
        primary: build(),
        storage: storage,
        createExtra: build,
        clock: () => DateTime.fromMicrosecondsSinceEpoch(++tick),
      );

  test('первая подписка занимает основной слот', () async {
    final controller = providers();
    addTearDown(controller.dispose);

    expect(await controller.addFromUrl(_urlA), isNull);

    expect(controller.primary.subscription?.name, 'Provider A');
    expect(controller.extras, isEmpty);
  });

  test('вторая подписка становится отдельным провайдером', () async {
    final controller = providers();
    addTearDown(controller.dispose);
    await controller.addFromUrl(_urlA);

    expect(await controller.addFromUrl(_urlB), isNull);

    expect(controller.all, hasLength(2));
    expect(controller.primary.subscription?.name, 'Provider A');
    expect(controller.extras.single.subscription?.name, 'Provider B');
    expect(
      controller.ownerOf(controller.extras.single.subscription),
      same(controller.extras.single),
    );
  });

  test('дополнительные провайдеры восстанавливаются после перезапуска',
      () async {
    final first = providers();
    await first.addFromUrl(_urlA);
    await first.addFromUrl(_urlB);
    first.dispose();

    final restored = providers();
    addTearDown(restored.dispose);
    await restored.primary.initialize();
    await restored.initialize();

    expect(restored.primary.subscription?.name, 'Provider A');
    expect(restored.extras.single.subscription?.name, 'Provider B');
  });

  test('ready ждёт фоновую загрузку основного и дополнительных', () async {
    final delayed = _DelayedReadStorage();
    SubscriptionController buildDelayed([String? key]) =>
        SubscriptionController(
          storage: delayed,
          fetcher: (url) async => responses[url] ?? 'broken',
          enableAutoUpdate: true,
          storageKey: key ?? 'subscription.active.v1',
        );
    final first = ProvidersController(
      primary: buildDelayed(),
      storage: delayed,
      createExtra: buildDelayed,
      clock: () => DateTime.fromMicrosecondsSinceEpoch(++tick),
    );
    await first.addFromUrl(_urlA);
    await first.addFromUrl(_urlB);
    first.dispose();

    final restored = ProvidersController(
      primary: buildDelayed(),
      storage: delayed,
      createExtra: buildDelayed,
    );
    addTearDown(restored.dispose);
    delayed.gate = Completer<void>();
    final loading = Future.wait<void>([
      restored.primary.initialize(),
      restored.initialize(),
    ]);
    var readyCompleted = false;
    unawaited(restored.ready.then((_) => readyCompleted = true));
    await Future<void>.delayed(Duration.zero);
    expect(readyCompleted, isFalse);
    expect(restored.primary.isLoading, isTrue);

    delayed.gate!.complete();
    await loading;
    await restored.ready;
    expect(readyCompleted, isTrue);
    expect(restored.primary.isInitialized, isTrue);
    expect(restored.primary.subscription?.name, 'Provider A');
    expect(restored.extras.single.subscription?.name, 'Provider B');
  });

  test('all кэшируется до изменения состава провайдеров', () async {
    final controller = providers();
    addTearDown(controller.dispose);
    await controller.addFromUrl(_urlA);
    await controller.addFromUrl(_urlB);

    final first = controller.all;
    expect(identical(first, controller.all), isTrue);
    expect(first, hasLength(2));

    await controller.remove(controller.extras.single);
    expect(identical(first, controller.all), isFalse);
    expect(controller.all, hasLength(1));
  });

  test('повторный адрес обновляет провайдера, а не дублирует его', () async {
    final controller = providers();
    addTearDown(controller.dispose);
    await controller.addFromUrl(_urlA);
    await controller.addFromUrl(_urlB);

    responses[_urlB] = asJson(_providerFixture('Provider B v2', 'b-1'));
    expect(await controller.addFromUrl(_urlB), isNull);

    expect(controller.extras, hasLength(1));
    expect(controller.extras.single.subscription?.name, 'Provider B v2');
  });

  test('ошибка загрузки не оставляет пустого провайдера', () async {
    final controller = providers();
    addTearDown(controller.dispose);
    await controller.addFromUrl(_urlA);

    final error = await controller.addFromUrl('https://broken.example/sub');

    expect(error, isA<SubscriptionError>());
    expect(controller.extras, isEmpty);
  });

  test('сбой записи дополнительного провайдера или индекса возвращает ошибку',
      () async {
    final extraStorage = _FailWritesStorage('subscription.extra.v1.');
    final extraFail = ProvidersController(
      primary: build(),
      storage: extraStorage,
      createExtra: (key) => SubscriptionController(
        storage: extraStorage,
        fetcher: (url) async => responses[url] ?? 'broken',
        storageKey: key,
      ),
      clock: () => DateTime.fromMicrosecondsSinceEpoch(++tick),
    );
    addTearDown(extraFail.dispose);
    await extraFail.addFromUrl(_urlA);
    expect(await extraFail.addFromUrl(_urlB), SubscriptionError.saveFailed);

    tick = 0;
    final indexStorage = _FailWritesStorage('subscription.extra.index.v1');
    final indexFail = ProvidersController(
      primary: build(),
      storage: indexStorage,
      createExtra: (key) => SubscriptionController(
        storage: indexStorage,
        fetcher: (url) async => responses[url] ?? 'broken',
        storageKey: key,
      ),
      clock: () => DateTime.fromMicrosecondsSinceEpoch(++tick),
    );
    addTearDown(indexFail.dispose);
    await indexFail.addFromUrl(_urlA);
    expect(await indexFail.addFromUrl(_urlB), SubscriptionError.saveFailed);
  });

  test('сбой записи индекса при удалении оставляет провайдера (B40)', () async {
    final indexStorage = _FailWritesStorage('subscription.extra.index.v1');
    final controller = ProvidersController(
      primary: build(),
      storage: indexStorage,
      createExtra: (key) => SubscriptionController(
        storage: indexStorage,
        fetcher: (url) async => responses[url] ?? 'broken',
        storageKey: key,
      ),
      clock: () => DateTime.fromMicrosecondsSinceEpoch(++tick),
    );
    addTearDown(controller.dispose);
    indexStorage.failing = false;
    await controller.addFromUrl(_urlA);
    await controller.addFromUrl(_urlB);
    indexStorage.failing = true;
    final extra = controller.extras.single;
    final before = await indexStorage.read(
      key: SubscriptionConstants.extraIndexKey,
    );

    final removed = await controller.remove(extra);

    expect(removed, isFalse);
    expect(controller.extras, contains(same(extra)));
    expect(controller.all, hasLength(2));
    expect(
      await indexStorage.read(key: SubscriptionConstants.extraIndexKey),
      before,
    );
  });

  test('удаление дополнительного провайдера чистит хранилище', () async {
    final controller = providers();
    addTearDown(controller.dispose);
    await controller.addFromUrl(_urlA);
    await controller.addFromUrl(_urlB);
    final extra = controller.extras.single;
    final key = extra.storageKey;
    expect(await storage.read(key: key), isNotNull);

    await controller.remove(extra);

    expect(controller.extras, isEmpty);
    expect(await storage.read(key: key), isNull);
    expect(controller.primary.subscription?.name, 'Provider A');
  });

  test('удаление основного освобождает слот для следующей подписки', () async {
    final controller = providers();
    addTearDown(controller.dispose);
    await controller.addFromUrl(_urlA);

    await controller.remove(controller.primary);
    expect(controller.primaryOccupied, isFalse);

    await controller.addFromUrl(_urlB);
    expect(controller.primary.subscription?.name, 'Provider B');
    expect(controller.extras, isEmpty);
  });

  test('общая настройка автообновления применяется ко всем провайдерам сразу',
      () async {
    responses[_urlA] = asJson({
      ..._providerFixture('Provider A', 'a-1'),
      'update': {'url': _urlA, 'interval': 10800},
    });
    responses[_urlB] = asJson({
      ..._providerFixture('Provider B', 'b-1'),
      'update': {'url': _urlB, 'interval': 21600},
    });

    final controller = providers();
    addTearDown(controller.dispose);
    await controller.addFromUrl(_urlA);
    await controller.addFromUrl(_urlB);

    expect(
      controller.primary.updater?.activeInterval,
      const Duration(hours: 3),
    );
    expect(
      controller.extras.single.updater?.activeInterval,
      const Duration(hours: 6),
    );

    controller.applyAutoUpdatePreference(SubscriptionAutoUpdateInterval.hours1);
    expect(
      controller.primary.updater?.activeInterval,
      const Duration(hours: 1),
    );
    expect(
      controller.extras.single.updater?.activeInterval,
      const Duration(hours: 1),
    );

    controller.applyAutoUpdatePreference(SubscriptionAutoUpdateInterval.off);
    expect(controller.primary.updater?.activeInterval, isNull);
    expect(controller.extras.single.updater?.activeInterval, isNull);
  });

  test('удаление провайдера сообщает id его узлов и оставшихся', () async {
    final calls = <({Set<String> removed, Set<String> remaining})>[];
    final controller = ProvidersController(
      primary: build(),
      storage: storage,
      createExtra: build,
      clock: () => DateTime.fromMicrosecondsSinceEpoch(++tick),
      onProviderRemoved: ({
        required removedNodeIds,
        required remainingNodeIds,
      }) async {
        calls.add((removed: removedNodeIds, remaining: remainingNodeIds));
      },
    );
    addTearDown(controller.dispose);
    await controller.addFromUrl(_urlA);
    await controller.addFromUrl(_urlB);

    await controller.remove(controller.extras.single);
    expect(calls.last.removed, {'b-1'});
    expect(calls.last.remaining, {'a-1'});

    await controller.remove(controller.primary);
    expect(calls.last.removed, {'a-1'});
    expect(calls.last.remaining, isEmpty);
  });

  test('resetProtectedStorage делегирует колбэку и не роняет ошибки', () async {
    var calls = 0;
    final ok = ProvidersController(
      primary: build(),
      storage: storage,
      createExtra: build,
      onResetProtectedStorage: () async {
        calls++;
        return true;
      },
    );
    addTearDown(ok.dispose);
    expect(await ok.resetProtectedStorage(), isTrue);
    expect(calls, 1);

    final failing = ProvidersController(
      primary: build(),
      storage: storage,
      createExtra: build,
      onResetProtectedStorage: () async => throw StateError('secure reset'),
    );
    addTearDown(failing.dispose);
    expect(await failing.resetProtectedStorage(), isFalse);
  });

  test('refreshAll обновляет все подписки и ждёт уже идущее обновление',
      () async {
    var gate = Completer<void>();
    final requests = <String>[];
    SubscriptionController buildTracked([String? key]) =>
        SubscriptionController(
          storage: storage,
          fetcher: (url) async {
            requests.add(url);
            await gate.future;
            return responses[url] ?? 'broken';
          },
          storageKey: key ?? 'subscription.active.v1',
        );
    final controller = ProvidersController(
      primary: buildTracked(),
      storage: storage,
      createExtra: buildTracked,
      clock: () => DateTime.fromMicrosecondsSinceEpoch(++tick),
    );
    addTearDown(controller.dispose);

    gate.complete();
    await controller.addFromUrl(_urlA);
    await controller.addFromUrl(_urlB);
    gate = Completer<void>();
    requests.clear();
    responses[_urlA] = asJson(_providerFixture('Provider A v2', 'a-1'));
    responses[_urlB] = asJson(_providerFixture('Provider B v2', 'b-1'));

    final running = controller.primary.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(controller.primary.isLoading, isTrue);

    var allDone = false;
    ProviderRefreshSummary? summary;
    final all = controller.refreshAll().then((value) {
      summary = value;
      allDone = true;
    });
    await Future<void>.delayed(Duration.zero);
    expect(allDone, isFalse);

    gate.complete();
    await Future.wait<void>([running, all]);
    expect(allDone, isTrue);
    expect(requests.toSet(), {_urlA, _urlB});
    expect(controller.primary.subscription?.name, 'Provider A v2');
    expect(controller.extras.single.subscription?.name, 'Provider B v2');
    expect(summary?.total, 2);
    expect(summary?.updated, 2);
    expect(summary?.failed, 0);
  });

  test('refreshAll считает частичный сбой и обновляет остальных', () async {
    final controller = providers();
    addTearDown(controller.dispose);
    await controller.addFromUrl(_urlA);
    await controller.addFromUrl(_urlB);
    responses[_urlA] = asJson(_providerFixture('Provider A v2', 'a-1'));
    responses[_urlB] = 'broken';

    final summary = await controller.refreshAll();

    expect(summary.total, 2);
    expect(summary.updated, 1);
    expect(summary.failed, 1);
    expect(summary.isEmpty, isFalse);
    expect(controller.primary.errorCode, isNull);
    expect(controller.primary.subscription?.name, 'Provider A v2');
    expect(controller.extras.single.errorCode, isNotNull);
  });

  test('refreshAll переживает неожиданное исключение одного провайдера',
      () async {
    final built = <_ExplodingRefreshController>[];
    _ExplodingRefreshController buildExploding([String? key]) {
      final controller = _ExplodingRefreshController(
        storage: storage,
        fetcher: (url) async => responses[url] ?? 'broken',
        storageKey: key ?? 'subscription.active.v1',
      );
      built.add(controller);
      return controller;
    }

    final controller = ProvidersController(
      primary: buildExploding(),
      storage: storage,
      createExtra: buildExploding,
      clock: () => DateTime.fromMicrosecondsSinceEpoch(++tick),
    );
    addTearDown(controller.dispose);
    await controller.addFromUrl(_urlA);
    await controller.addFromUrl(_urlB);
    responses[_urlA] = asJson(_providerFixture('Provider A v2', 'a-1'));
    built.last.explode = true;

    final summary = await controller.refreshAll();

    expect(summary.total, 2);
    expect(summary.updated, 1);
    expect(summary.failed, 1);
    expect(controller.primary.subscription?.name, 'Provider A v2');
  });

  test('checkAutoUpdatesIfDue обновляет просроченных провайдеров', () async {
    var now = DateTime(2026, 12, 6, 10, 0);
    var hitsA = 0;
    var hitsB = 0;

    SubscriptionController buildTimed([String? key]) => SubscriptionController(
          storage: storage,
          enableAutoUpdate: true,
          clock: () => now,
          storageKey: key ?? 'subscription.active.v1',
          fetcher: (url) async {
            if (url == _urlA) hitsA++;
            if (url == _urlB) hitsB++;
            return responses[url] ?? 'broken';
          },
        );

    final controller = ProvidersController(
      primary: buildTimed(),
      storage: storage,
      createExtra: buildTimed,
      clock: () => DateTime.fromMicrosecondsSinceEpoch(++tick),
    );
    addTearDown(controller.dispose);

    await controller.addFromUrl(_urlA);
    await controller.addFromUrl(_urlB);
    controller.applyAutoUpdatePreference(SubscriptionAutoUpdateInterval.hours1);
    expect(hitsA, 1);
    expect(hitsB, 1);

    now = now.add(const Duration(hours: 1, minutes: 5));
    await controller.checkAutoUpdatesIfDue();
    expect(hitsA, 2);
    expect(hitsB, 2);
  });
}
