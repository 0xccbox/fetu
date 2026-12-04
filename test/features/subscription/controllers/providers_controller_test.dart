import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/subscription_error.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';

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
}
