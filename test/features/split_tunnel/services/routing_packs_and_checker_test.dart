import 'dart:async';

import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/services/tunnel_config_composer.dart';
import 'package:fetu/features/split_tunnel/controllers/app_picker_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/provider_routing_profile.dart';
import 'package:fetu/features/split_tunnel/models/route_check_result.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_set_source_spec.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/services/regional_pack_catalog.dart';
import 'package:fetu/features/split_tunnel/services/ruleset_catalog_helper.dart';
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

    test('каталог содержит 300+ уникальных легитимных сервисов', () {
      expect(SmartServiceCatalog.all.length, greaterThanOrEqualTo(300));
      final ids = SmartServiceCatalog.all.map((s) => s.id).toSet();
      expect(ids.length, SmartServiceCatalog.all.length);
    });

    test(
        'умный поиск понимает .туп, опечатки, раскладку c,th / zyltrc / нщгегиу',
        () {
      expect(
        SmartServiceCatalog.search('.туп').first.id,
        'youtube',
      );
      expect(
        SmartServiceCatalog.search('c,th').first.id,
        'sberbank',
      );
      expect(
        SmartServiceCatalog.search('zyltrc').first.id,
        'yandex',
      );
      expect(
        SmartServiceCatalog.search('нщгегиу').first.id,
        'youtube',
      );
      expect(
        SmartServiceCatalog.search('госуслги').first.id,
        'gosuslugi',
      );
      expect(
        SmartServiceCatalog.search('вб').first.id,
        'wildberries',
      );
    });

    test('AppPickerController ищет Android-программы по алиасам и опечаткам',
        () async {
      final picker = AppPickerController(
        loadApps: ({bool includeSystem = false}) async => const [
          InstalledAppInfo(
            packageName: 'com.google.android.youtube',
            label: 'YouTube',
            isSystem: false,
          ),
          InstalledAppInfo(
            packageName: 'ru.ozon.app.android',
            label: 'OZON',
            isSystem: false,
          ),
          InstalledAppInfo(
            packageName: 'ru.sberbankmobile',
            label: 'SberBank',
            isSystem: false,
          ),
        ],
      );
      addTearDown(picker.dispose);
      await picker.load();

      picker.setSearchQuery('.туп');
      expect(
        picker.filteredApps.map((a) => a.packageName),
        ['com.google.android.youtube'],
      );

      picker.setSearchQuery('озон');
      expect(
        picker.filteredApps.map((a) => a.packageName),
        ['ru.ozon.app.android'],
      );

      picker.setSearchQuery('c,th');
      expect(
        picker.filteredApps.map((a) => a.packageName),
        ['ru.sberbankmobile'],
      );
    });

    test(
        'setServiceGroupAction и setSiteAction переключают и сбрасывают правила',
        () async {
      final localCtrl = SplitTunnelController(storage: TestStorage());
      addTearDown(localCtrl.dispose);

      final yt = SmartServiceCatalog.byId('youtube')!;
      await localCtrl.setServiceGroupAction(yt, RuleAction.proxy);
      expect(localCtrl.siteRules, hasLength(yt.domains.length));

      await localCtrl.setServiceGroupAction(yt, RuleAction.block);
      expect(
        localCtrl.siteRules.every((r) => r.action == RuleAction.block),
        isTrue,
      );

      // Сброс в «По режиму» удаляет всю CDN-группу YouTube целиком.
      await localCtrl.setServiceGroupAction(yt, null);
      expect(localCtrl.siteRules, isEmpty);
    });
    test(
        'поиск не шумит на 2-3 символах, понимает многословные опечатки, поддомены и Punycode',
        () {
      // 2-буквенный запрос 'yt' не подбирает лишнее через подстроку переключённой раскладки.
      final ytIds =
          SmartServiceCatalog.search('yt', limit: 5).map((s) => s.id).toList();
      expect(ytIds.first, 'youtube');
      expect(ytIds, isNot(contains('netflix')));

      // 3-буквенный запрос 'api' не цепляет все .app-пакеты.
      final apiIds =
          SmartServiceCatalog.search('api', limit: 20).map((s) => s.id);
      expect(apiIds, isNot(contains('okko')));

      // Многословная опечатка.
      expect(
        SmartServiceCatalog.search('яндекс мзуыка').first.id,
        'yandex_music',
      );

      // URL поддомена находит сервис.
      expect(
        SmartServiceCatalog.search('https://m.youtube.com/watch?v=1').first.id,
        'youtube',
      );

      // Кириллические домены не проходят валидатор как «Новый сайт», а Punycode проходит.
      expect(SmartServiceCatalog.extractCleanDomain('почта.рф'), isNull);
      expect(
        SmartServiceCatalog.extractCleanDomain('example.xn--p1ai'),
        'example.xn--p1ai',
      );
      expect(
        SmartServiceCatalog.extractCleanDomain('https://example.com/a?e=a@b'),
        'example.com',
      );
    });

    test(
        'setServiceGroupAction поглощает одиночный домен, не затеняет поддомен и идемпотентен',
        () async {
      final localCtrl = SplitTunnelController(storage: TestStorage());
      addTearDown(localCtrl.dispose);

      // Сначала добавлен yandex_music (Через VPN), потом yandex (Напрямую).
      final yMusic = SmartServiceCatalog.byId('yandex_music')!;
      final yMain = SmartServiceCatalog.byId('yandex')!;
      await localCtrl.setServiceGroupAction(yMusic, RuleAction.proxy);
      await localCtrl.setServiceGroupAction(yMain, RuleAction.direct);

      // Дочерний music.yandex.ru должен оставаться выше родительского yandex.ru.
      expect(
        localCtrl.checkRoute('https://music.yandex.ru/home')!.action,
        RuleAction.proxy,
      );
      expect(
        localCtrl.checkRoute('https://yandex.ru/')!.action,
        RuleAction.direct,
      );

      // Повторное назначение того же действия — идемпотентно (изменение = unchanged).
      final yt = SmartServiceCatalog.byId('youtube')!;
      await localCtrl.addQuickSite('youtube.com', RuleAction.direct);
      await localCtrl.setServiceGroupAction(yt, RuleAction.proxy);
      expect(
        localCtrl.siteRules.where((r) => r.pattern == 'youtube.com'),
        hasLength(1),
      );
      await localCtrl.setServiceGroupAction(yt, null);
      expect(
        localCtrl.siteRules.any((r) => r.pattern == 'youtube.com'),
        isFalse,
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
            'name': 'Недоступные напрямую',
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

    test('RU каталог содержит RKN и региональные .srs с HTTPS-зеркалами', () {
      final ruPacks = RegionalPackCatalog.packsForRegion('RU');
      expect(
        ruPacks.any((p) => p.id == RegionalPackCatalog.rknUnblockId),
        isTrue,
      );
      for (final pack in ruPacks) {
        expect(pack.effectiveRuleSetSources, isNotEmpty);
        for (final src in pack.effectiveRuleSetSources) {
          expect(src.urls.length, greaterThanOrEqualTo(2));
          for (final url in src.urls) {
            expect(url, startsWith('https://'));
          }
        }
      }
    });

    test('Слой 2 сортирует block перед proxy и direct (adfox.ru блокируется)',
        () async {
      await controller.setPackEnabled(RegionalPackCatalog.adsBlockId, true);
      final snapshot = controller.buildRoutingSnapshot();
      final firstBlockIdx =
          snapshot.packRules.indexWhere((r) => r.action == RuleAction.block);
      final firstDirectIdx =
          snapshot.packRules.indexWhere((r) => r.action == RuleAction.direct);
      expect(firstBlockIdx, isNonNegative);
      expect(firstDirectIdx, isNonNegative);
      expect(firstBlockIdx, lessThan(firstDirectIdx));
    });

    test('пользовательские .srs: валидация, персистентность и удаление',
        () async {
      final httpErr = await controller.addCustomRuleSet(
        url: 'http://insecure.example/a.srs',
        action: RuleAction.proxy,
      );
      expect(httpErr, CustomRuleSetValidationError.invalidHttpsUrl);

      final customCtrl = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
        onSyncGeoRuleSets: (specs, {cacheOnly = false}) async =>
            RuleSetBatchSyncResult(
          ruleSetRefs: {
            for (final s in specs)
              s.id: LocalRuleSetRef(
                tag: s.id,
                path: '/tmp/${s.id}.srs',
                action: s.action,
              ),
          },
          statuses: {for (final s in specs) s.id: PackSyncStatus.ready},
          sizesKb: {for (final s in specs) s.id: 18},
        ),
      );
      addTearDown(customCtrl.dispose);

      final ok = await customCtrl.addCustomRuleSet(
        url: 'https://cdn.example/custom-list.srs',
        action: RuleAction.proxy,
      );
      expect(ok, isNull);
      expect(customCtrl.customRuleSets.single.name, 'custom-list');

      final dup = await customCtrl.addCustomRuleSet(
        url: 'https://cdn.example/custom-list.srs',
        action: RuleAction.direct,
      );
      expect(dup, CustomRuleSetValidationError.duplicateUrl);

      await customCtrl.setSelectedProviderId('extra_provider_1');
      final restored = SplitTunnelController(storage: storage);
      await restored.initialize();
      addTearDown(restored.dispose);
      expect(restored.selectedProviderId, 'extra_provider_1');
      expect(restored.customRuleSets, hasLength(1));

      await customCtrl.removeCustomRuleSet(customCtrl.customRuleSets.single.id);
      expect(customCtrl.customRuleSets, isEmpty);
    });

    test('setProviderProfileEnabled выключает все пакеты провайдера разом',
        () async {
      const p1 = RoutingPack(
        id: 'provider:p1',
        action: RuleAction.direct,
        category: RoutingPackCategory.regionalDirect,
        source: RoutingPackSource.provider,
        enabledByDefault: true,
      );
      const p2 = RoutingPack(
        id: 'provider:p2',
        action: RuleAction.proxy,
        category: RoutingPackCategory.unblockProxy,
        source: RoutingPackSource.provider,
        enabledByDefault: true,
      );
      const profile = ProviderRoutingProfile(
        id: 'primary',
        name: 'Test',
        packs: [p1, p2],
        isActiveForRouting: true,
      );
      expect(controller.isProviderProfileEnabled(profile), isTrue);
      await controller.setProviderProfileEnabled(profile, false);
      expect(controller.isProviderProfileEnabled(profile), isFalse);
      await controller.setProviderProfileEnabled(profile, true);
      expect(controller.isProviderProfileEnabled(profile), isTrue);
    });

    test('cacheOnly не затирает статус failed и hasPendingCatalogRetries',
        () async {
      var cacheOnlyMode = false;
      final ctrl = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
        onSyncGeoRuleSets: (specs, {cacheOnly = false}) async {
          cacheOnlyMode = cacheOnly;
          if (cacheOnly) {
            return RuleSetBatchSyncResult(
              statuses: {for (final s in specs) s.id: PackSyncStatus.pending},
            );
          }
          return RuleSetBatchSyncResult(
            ruleSetRefs: const {},
            statuses: {for (final s in specs) s.id: PackSyncStatus.failed},
          );
        },
      );
      addTearDown(ctrl.dispose);

      await ctrl.downloadGeoBases();
      expect(cacheOnlyMode, isFalse);
      expect(ctrl.hasPendingCatalogRetries, isTrue);
      expect(ctrl.geoBasesSummary.hasFailures, isTrue);

      await ctrl.hydrateCachedGeoRuleSets();
      expect(cacheOnlyMode, isTrue);
      expect(ctrl.hasPendingCatalogRetries, isTrue);
      expect(ctrl.geoBasesSummary.hasFailures, isTrue);
    });

    test('удаление своего .srs чистит кэш и отбрасывает запоздалый результат',
        () async {
      final invalidated = <(String, String)>[];
      final gate = Completer<RuleSetBatchSyncResult>();
      final ctrl = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
        onSyncGeoRuleSets: (specs, {cacheOnly = false}) => gate.future,
        onInvalidateGeoRuleSet: (id, url) async {
          invalidated.add((id, url));
        },
      );
      addTearDown(ctrl.dispose);

      final addFuture = ctrl.addCustomRuleSet(
        url: 'https://cdn.example/race.srs',
        action: RuleAction.proxy,
      );
      await Future<void>.delayed(Duration.zero);
      final custom = ctrl.customRuleSets.single;
      await ctrl.removeCustomRuleSet(custom.id);
      expect(invalidated, [(custom.sourceId, 'https://cdn.example/race.srs')]);

      gate.complete(
        RuleSetBatchSyncResult(
          ruleSetRefs: {
            custom.sourceId: LocalRuleSetRef(
              tag: custom.sourceId,
              path: '/tmp/race.srs',
              action: RuleAction.proxy,
            ),
          },
          statuses: {custom.sourceId: PackSyncStatus.ready},
        ),
      );
      await addFuture;

      expect(ctrl.customRuleSets, isEmpty);
      expect(ctrl.buildRoutingSnapshot().ruleSets, isEmpty);
    });

    test('строгая валидация HTTPS .srs-ссылки и явный флаг isIpOnly', () async {
      for (final bad in const [
        'https://user:pass@cdn.example/a.srs',
        'https://cdn.example/with space.srs',
        'https://cdn.example:bad/a.srs',
      ]) {
        expect(
          await controller.addCustomRuleSet(url: bad, action: RuleAction.proxy),
          CustomRuleSetValidationError.invalidHttpsUrl,
        );
      }

      final ctrl = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
        onSyncGeoRuleSets: (specs, {cacheOnly = false}) async =>
            RuleSetBatchSyncResult(
          ruleSetRefs: {
            for (final s in specs)
              s.id: LocalRuleSetRef(
                tag: s.id,
                path: '/tmp/${s.id}.srs',
                action: s.action,
                isIpOnly: s.isIpOnly,
              ),
          },
          statuses: {for (final s in specs) s.id: PackSyncStatus.ready},
        ),
      );
      addTearDown(ctrl.dispose);

      await ctrl.setRoutingMode(RoutingMode.selective);
      final err = await ctrl.addCustomRuleSet(
        url: 'https://cdn.example/neutral.srs',
        action: RuleAction.proxy,
        isIpOnly: true,
      );
      expect(err, isNull);
      final snap = ctrl.buildRoutingSnapshot();
      expect(snap.ruleSets.single.isIpOnly, isTrue);
    });

    test('TunnelConfigComposer не подмешивает устаревший ruleSets при routing',
        () {
      final composer = TunnelConfigComposer(
        ruleSetsProvider: () => const [
          LocalRuleSetRef(
            tag: 'stale-provider-pack',
            path: '/tmp/stale.srs',
            action: RuleAction.direct,
          ),
        ],
        routingSnapshotProvider: controller.buildRoutingSnapshot,
      );
      composer.sync();
      expect(composer.routing, isNotNull);
      expect(composer.ruleSets, isEmpty);
    });

    test('siteRules отделяет сайты от app-правил Android', () async {
      await controller.setAppRule(
        'com.google.android.calendar',
        RuleAction.direct,
      );
      await controller.addQuickSite('https://example.org', RuleAction.direct);

      expect(controller.appRules, hasLength(1));
      expect(controller.siteRules, hasLength(1));
      expect(controller.siteRules.single.pattern, 'example.org');
      expect(controller.userRules, hasLength(2));
    });

    test(
        'setAppRule и appRules корректно работают с мультипакетными и выключенными правилами',
        () async {
      await controller.addRule(
        type: RuleType.app,
        pattern: 'com.alpha.app, com.beta.app',
        action: RuleAction.direct,
      );
      expect(controller.actionForApp('com.alpha.app'), RuleAction.direct);
      expect(controller.actionForApp('com.beta.app'), RuleAction.direct);

      // Меняем действие одного из пакетов → выделяется отдельное правило, второй сохранён.
      await controller.setAppRule('com.alpha.app', RuleAction.proxy);
      expect(controller.actionForApp('com.alpha.app'), RuleAction.proxy);
      expect(controller.actionForApp('com.beta.app'), RuleAction.direct);

      // Сброс очищает только целевой пакет, не ломая оставшийся.
      await controller.setAppRule('com.beta.app', null);
      expect(controller.actionForApp('com.beta.app'), isNull);
      expect(controller.actionForApp('com.alpha.app'), RuleAction.proxy);
    });

    test(
        'detectRegionFromLocale выбирает RU для русской локали даже без страны',
        () {
      expect(
        RegionalPackCatalog.detectRegionFromLocale(
          countryCode: null,
          languageCode: 'ru',
        ),
        'RU',
      );
      expect(
        RegionalPackCatalog.detectRegionFromLocale(
          countryCode: 'US',
          languageCode: 'ru',
        ),
        'RU',
      );
      expect(
        RegionalPackCatalog.detectRegionFromLocale(
          countryCode: 'TR',
          languageCode: 'ru',
        ),
        'TR',
      );
    });

    test(
        'downloadGeoBasePack, removeGeoBasePack и removeProviderRuleSets работают точечно',
        () async {
      String? invalidatedId;
      String? removedProviderId;
      final localCtrl = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
        onSyncGeoRuleSets: (specs, {cacheOnly = false}) async =>
            RuleSetBatchSyncResult(
          ruleSetRefs: {
            for (final s in specs)
              s.id: LocalRuleSetRef(
                tag: s.id,
                path: '/tmp/${s.id}.srs',
                action: s.action,
                isIpOnly: s.isIpOnly,
              ),
          },
          statuses: {for (final s in specs) s.id: PackSyncStatus.ready},
          sizesKb: {for (final s in specs) s.id: 24},
        ),
        onInvalidateGeoRuleSet: (id, _) async {
          invalidatedId = id;
        },
        onRemoveProviderRuleSets: (id) async {
          removedProviderId = id;
        },
      );
      await localCtrl.initialize();
      addTearDown(localCtrl.dispose);

      await localCtrl.setRoutingMode(RoutingMode.selective);
      await localCtrl.downloadGeoBasePack(RegionalPackCatalog.rknUnblockId);

      final rknPack = RegionalPackCatalog.rknUnblockPack;
      expect(localCtrl.isGeoPackDownloaded(rknPack), isTrue);
      expect(localCtrl.geoBasePackSizeKb(rknPack), 48);
      expect(localCtrl.isPackEnabled(rknPack), isTrue);

      await localCtrl.removeGeoBasePack(RegionalPackCatalog.rknUnblockId);
      expect(invalidatedId, isNotNull);
      expect(localCtrl.isGeoPackDownloaded(rknPack), isFalse);
      expect(localCtrl.geoBasePackSizeKb(rknPack), isNull);

      localCtrl.syncProviderState(
        providerPacks: const [],
        providerProfiles: const [
          ProviderRoutingProfile(
            id: 'sub_1',
            name: 'P1',
            packs: [
              RoutingPack(
                id: 'provider:x',
                title: 'X',
                action: RuleAction.direct,
                category: RoutingPackCategory.regionalDirect,
                source: RoutingPackSource.provider,
                ruleSetUrls: ['https://example.org/x.srs'],
              ),
            ],
          ),
        ],
      );
      await localCtrl.removeProviderRuleSets('sub_1');
      expect(removedProviderId, 'sub_1');
      expect(localCtrl.shouldSyncProviderRuleSets('sub_1'), isFalse);

      // Повторное включение удалённого списка ставит его в очередь на докачку.
      await localCtrl.setProviderProfileEnabled(
        localCtrl.providerProfiles.single,
        true,
      );
      expect(localCtrl.shouldSyncProviderRuleSets('sub_1'), isTrue);
    });

    test(
        'downloadGeoBasePack не включает пакет при неудавшемся скачивании и не гоняется с удалением',
        () async {
      final syncGate = Completer<RuleSetBatchSyncResult>();
      var invalidated = false;
      final ctrl = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
        onSyncGeoRuleSets: (specs, {cacheOnly = false}) => cacheOnly
            ? Future.value(RuleSetBatchSyncResult.empty)
            : syncGate.future,
        onInvalidateGeoRuleSet: (_, __) async {
          invalidated = true;
        },
      );
      await ctrl.initialize();
      addTearDown(ctrl.dispose);

      await ctrl.setRoutingMode(RoutingMode.selective);
      final rkn = RegionalPackCatalog.rknUnblockPack;
      expect(ctrl.isPackEnabled(rkn), isFalse);

      // Запрос ушёл в сеть, пользователь успел нажать «Удалить» до ответа.
      final pendingDownload = ctrl.downloadGeoBasePack(rkn.id);
      await ctrl.removeGeoBasePack(rkn.id);
      expect(invalidated, isTrue);

      syncGate.complete(
        RuleSetBatchSyncResult(
          ruleSetRefs: {
            for (final s in rkn.effectiveRuleSetSources)
              s.id: LocalRuleSetRef(
                tag: s.id,
                path: '/tmp/${s.id}.srs',
                action: s.action,
              ),
          },
          statuses: {
            for (final s in rkn.effectiveRuleSetSources)
              s.id: PackSyncStatus.ready,
          },
        ),
      );
      await pendingDownload;
      expect(ctrl.isGeoPackDownloaded(rkn), isFalse);
      expect(ctrl.isPackEnabled(rkn), isFalse);

      // Офлайн-ошибка загрузки также не оставляет пакет скрыто включённым.
      final offlineCtrl = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
        onSyncGeoRuleSets: (specs, {cacheOnly = false}) async =>
            RuleSetBatchSyncResult(
          ruleSetRefs: const {},
          statuses: {
            for (final s in specs) s.id: PackSyncStatus.failed,
          },
        ),
      );
      await offlineCtrl.initialize();
      addTearDown(offlineCtrl.dispose);
      await offlineCtrl.downloadGeoBasePack(rkn.id);
      expect(offlineCtrl.isGeoPackDownloaded(rkn), isFalse);
      expect(offlineCtrl.isPackEnabled(rkn), isFalse);
    });
  });
}
