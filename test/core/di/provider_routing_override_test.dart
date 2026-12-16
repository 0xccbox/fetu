// Тесты ручного закрепления провайдера и автопереключения в ProviderRouting.

import 'package:fetu/core/di/provider_routing.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/provider_routing_profile.dart';
import 'package:fetu/features/split_tunnel/services/regional_pack_catalog.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/subscription_fixtures.dart';
import '../../helpers/test_storage.dart';

const _urlA = 'https://a.example/sub';
const _urlB = 'https://b.example/sub';

Map<String, dynamic> _provider(String name, String nodeId) => {
      ...minimalSubscription(nodes: [validNode(id: nodeId)]),
      'name': name,
      'features': {
        'split_tunnel': {
          'enabled': true,
          'rule_sets': [
            {
              'id': 'pack-$nodeId',
              'url': 'https://lists.example/$nodeId.srs',
              'action': 'direct',
              'name': 'Список $name',
            },
          ],
        },
      },
    };

void main() {
  tearDown(() async {
    await sl.reset();
    ProviderRouting.lastNode = null;
  });

  test('ProviderRouting уважает ручной выбор провайдера и возвращается в Авто',
      () async {
    final storage = TestStorage();
    var tick = 0;
    SubscriptionController make([String? key]) => SubscriptionController(
          storage: storage,
          fetcher: (url) async => asJson(
            url == _urlA ? _provider('Alpha', 'a1') : _provider('Beta', 'b1'),
          ),
          storageKey: key ?? 'subscription.active.v1',
        );

    final providers = ProvidersController(
      primary: make(),
      storage: storage,
      createExtra: make,
      clock: () => DateTime.fromMicrosecondsSinceEpoch(++tick),
    );
    await providers.addFromUrl(_urlA);
    await providers.addFromUrl(_urlB);

    final split = SplitTunnelController(storage: storage);
    sl.registerSingleton<ProvidersController>(providers);
    sl.registerSingleton<SplitTunnelController>(split);
    addTearDown(() {
      providers.dispose();
      split.dispose();
    });

    final nodeA = providers.primary.subscription!.nodes.single.toServerNode();
    final nodeB =
        providers.extras.single.subscription!.nodes.single.toServerNode();

    // Авто-режим: при подключении к B активен Beta и его списки.
    expect(ProviderRouting.resolve(nodeB), same(providers.extras.single));
    ProviderRouting.syncPacks(ProviderRouting.resolve(nodeB), split);
    expect(split.providerPacks.single.title, 'Список Beta');

    // Вручную закрепляем Alpha: даже при узле B возвращается Alpha.
    await split.setSelectedProviderId(providers.primary.storageKey);
    expect(ProviderRouting.resolve(nodeB), same(providers.primary));

    // Синхронизация передаёт оба профиля и отмечает активного/подключённого.
    ProviderRouting.lastNode = nodeB;
    ProviderRouting.syncPacks(ProviderRouting.resolve(nodeB), split);
    expect(split.providerProfiles, hasLength(2));
    expect(split.providerProfiles[0].name, 'Alpha');
    expect(split.providerProfiles[0].isActiveForRouting, isTrue);
    expect(split.providerProfiles[1].name, 'Beta');
    expect(split.providerProfiles[1].isConnectedOwner, isTrue);
    expect(split.providerPacks.single.title, 'Список Alpha');

    // Даже при закреплённом Alpha владелец узла B по-прежнему Beta.
    expect(ProviderRouting.ownerOf(nodeB), same(providers.extras.single));
    expect(ProviderRouting.ownerOf(nodeA), same(providers.primary));

    // Сброс обратно в Авто (null) возвращает Beta для nodeB и Alpha для nodeA.
    await split.setSelectedProviderId(null);
    expect(ProviderRouting.resolve(nodeB), same(providers.extras.single));
    expect(ProviderRouting.resolve(nodeA), same(providers.primary));
    ProviderRouting.syncPacks(ProviderRouting.resolve(nodeB), split);
    expect(split.providerPacks.single.title, 'Список Beta');

    // Удаление/сброс осиротевшего selectedProviderId возвращает Авто.
    await split.setSelectedProviderId('deleted_provider_key');
    await split.clearMissingSelectedProvider();
    expect(split.selectedProviderId, isNull);
  });

  test('провайдер без своих списков оставляет готовые списки Fetu', () {
    final split = SplitTunnelController(
      storage: TestStorage(),
      initialRegionCode: 'RU',
    );
    addTearDown(split.dispose);

    split.syncProviderState(
      providerPacks: const [],
      providerName: 'Пустой',
      providerProfiles: const [
        ProviderRoutingProfile(
          id: 'empty',
          name: 'Пустой',
          isPrimary: true,
          isActiveForRouting: true,
        ),
      ],
    );

    final ruPack = RegionalPackCatalog.regionalPackFor('RU')!;
    expect(
      split.activePacks.any((pack) => pack.id == ruPack.id),
      isTrue,
      reason: 'если у провайдера нет правил, работают списки Fetu',
    );
  });
}
