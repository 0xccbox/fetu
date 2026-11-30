import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/route_check_result.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/services/regional_pack_catalog.dart';
import 'package:fetu/features/split_tunnel/services/smart_service_catalog.dart';
import 'package:fetu/features/subscription/models/subscription_split_tunnel.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  group('SmartServiceCatalog', () {
    test('extractCleanDomain очищает полные URL, www, порты и wildcard', () {
      expect(
        SmartServiceCatalog.extractCleanDomain(
          'https://www.YouTube.com:443/watch?v=dQw4w9WgXcQ#t=10',
        ),
        'youtube.com',
      );
      expect(
        SmartServiceCatalog.extractCleanDomain('  *.Sberbank.ru/app '),
        'sberbank.ru',
      );
      expect(
        SmartServiceCatalog.extractCleanDomain('not a domain'),
        isNull,
      );
    });

    test('findByDomain распознаёт сервис по основному и CDN-домену', () {
      expect(
        SmartServiceCatalog.findByDomain('https://m.youtube.com/shorts')?.id,
        'youtube',
      );
      expect(
        SmartServiceCatalog.findByDomain('rr1.googlevideo.com')?.id,
        'youtube',
      );
      expect(
        SmartServiceCatalog.findByDomain('scontent.cdninstagram.com')?.id,
        'instagram',
      );
      expect(SmartServiceCatalog.findByDomain('unknown-site.org'), isNull);
    });

    test('search ищет по русским и английским алиасам', () {
      expect(
        SmartServiceCatalog.search('ютуб').map((s) => s.id),
        contains('youtube'),
      );
      expect(
        SmartServiceCatalog.search('чатгпт').map((s) => s.id),
        contains('chatgpt'),
      );
    });
  });

  group('RegionalPackCatalog и мульти-региональность', () {
    test('поддерживает разные регионы мира и GLOBAL без привязки к РФ', () {
      expect(RegionalPackCatalog.detectRegion('tr'), 'TR');
      expect(RegionalPackCatalog.detectRegion('ir'), 'IR');
      expect(RegionalPackCatalog.detectRegion('us'), 'GLOBAL');

      final trPack = RegionalPackCatalog.regionalPackFor('TR');
      expect(trPack, isNotNull);
      expect(trPack!.action, RuleAction.direct);
      expect(
        trPack.inlineRules.any((r) => r.pattern == 'turkiye.gov.tr'),
        isTrue,
      );

      expect(RegionalPackCatalog.regionalPackFor('GLOBAL'), isNull);
      expect(
        RegionalPackCatalog.packsForRegion('GLOBAL'),
        hasLength(RegionalPackCatalog.globalPacks.length),
      );
    });
  });

  group('SplitTunnelController — режимы, пакеты, 1-тап проверка и провайдер',
      () {
    late TestStorage storage;
    late SplitTunnelController controller;

    setUp(() {
      storage = TestStorage();
      controller = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
      );
    });

    tearDown(() => controller.dispose());

    test('smart режим с регионом RU: sberbank.ru → direct, example.com → proxy',
        () {
      final bank = controller.checkRoute('https://online.sberbank.ru/login');
      expect(bank, isNotNull);
      expect(bank!.action, RuleAction.direct);
      expect(bank.source, RouteMatchSource.packRule);

      final foreign = controller.checkRoute('https://example.com/page');
      expect(foreign, isNotNull);
      expect(foreign!.action, RuleAction.proxy);
      expect(foreign.source, RouteMatchSource.defaultMode);
    });

    test(
        'личный приоритет: пользовательское правило побеждает региональный пакет',
        () async {
      await controller.addQuickSite(
        'https://sberbank.ru/test',
        RuleAction.proxy,
      );
      final res = controller.checkRoute('sberbank.ru');
      expect(res!.action, RuleAction.proxy);
      expect(res.source, RouteMatchSource.userRule);
    });

    test('addQuickSite для YouTube добавляет всю группу CDN-доменов', () async {
      final ok = await controller.addQuickSite(
        'https://m.youtube.com/watch?v=123',
        RuleAction.proxy,
      );
      expect(ok, isTrue);
      expect(
        controller.userRules.map((r) => r.pattern),
        containsAll(['youtube.com', 'googlevideo.com', 'ytimg.com']),
      );
    });

    test('global режим: direct-пакеты не обходят VPN, но block-пакеты работают',
        () async {
      await controller.setPackEnabled(RegionalPackCatalog.adsBlockId, true);
      await controller.setRoutingMode(RoutingMode.global);

      final snapshot = controller.buildRoutingSnapshot();
      expect(snapshot.mode, RoutingMode.global);
      expect(
        snapshot.packRules.any((r) => r.action == RuleAction.direct),
        isFalse,
      );
      expect(
        snapshot.packRules.any((r) => r.action == RuleAction.block),
        isTrue,
      );
    });

    test('selective режим: всё напрямую, кроме включённых proxy-пакетов',
        () async {
      await controller.setRoutingMode(RoutingMode.selective);
      await controller.setPackEnabled(RegionalPackCatalog.aiServicesId, true);

      final ai = controller.checkRoute('https://chatgpt.com/c/1');
      expect(ai!.action, RuleAction.proxy);
      expect(ai.source, RouteMatchSource.packRule);

      final other = controller.checkRoute('example.org');
      expect(other!.action, RuleAction.direct);
      expect(other.source, RouteMatchSource.defaultMode);
    });

    test(
        'настройки режима, региона и тумблеров пакетов персистятся в хранилище',
        () async {
      await controller.setRoutingMode(RoutingMode.selective);
      await controller.setRegionCode('TR');
      await controller.setBypassLocalNetwork(false);
      await controller.setSplitDnsEnabled(false);
      await controller.setPackEnabled(RegionalPackCatalog.aiServicesId, true);

      final restored = SplitTunnelController(storage: storage);
      await restored.initialize();

      expect(restored.mode, RoutingMode.selective);
      expect(restored.regionCode, 'TR');
      expect(restored.bypassLocalNetwork, isFalse);
      expect(restored.splitDnsEnabled, isFalse);
      expect(
        restored.isPackEnabled(RegionalPackCatalog.aiServicesPack),
        isTrue,
      );
      restored.dispose();
    });

    test(
        'подписка провайдера передаёт .srs-пакеты с зеркалами и уважает выбор пользователя',
        () async {
      final subSplit = SubscriptionSplitTunnel.fromJson(const {
        'enabled': true,
        'default_mode': 'smart',
        'region': 'TR',
        'rule_sets': [
          {
            'id': 'antizapret',
            'name': 'Обход блокировок',
            'url': 'https://cdn.provider.example/az.srs',
            'backup_urls': ['https://mirror.provider.example/az.srs'],
            'action': 'proxy',
            'max_size_kb': 2048,
          },
        ],
        'rules': <dynamic>[],
      });

      final packs = subSplit.toRoutingPacks();
      expect(packs, hasLength(1));
      expect(packs.first.ruleSetUrls, hasLength(2));

      const ref = LocalRuleSetRef(
        tag: 'antizapret',
        path: '/tmp/antizapret.srs',
        action: RuleAction.proxy,
      );
      controller.syncProviderState(
        providerPacks: packs,
        ruleSetRefs: {'provider:antizapret': ref},
        statuses: {'provider:antizapret': PackSyncStatus.ready},
        suggestedMode: subSplit.defaultMode,
        suggestedRegion: subSplit.regionCode,
      );

      expect(controller.regionCode, 'TR');
      expect(controller.syncStatusFor(packs.first), PackSyncStatus.ready);
      expect(controller.buildRoutingSnapshot().ruleSets, contains(ref));

      // Пользователь отключает пакет провайдера — он исчезает из снимка.
      await controller.setPackEnabled('provider:antizapret', false);
      expect(controller.buildRoutingSnapshot().ruleSets, isEmpty);
    });
  });
}
