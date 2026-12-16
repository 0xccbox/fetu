import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_set_source_spec.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/services/regional_pack_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  group('Маршрутизация по умолчанию (Россия)', () {
    test('мини-ядро RU без широких зон .ru/.su и в пределах лимита', () {
      final pack = RegionalPackCatalog.regionalPackFor('RU');
      expect(pack, isNotNull);
      expect(pack!.enabledByDefault, isTrue);
      final patterns =
          pack.inlineRules.map((r) => r.pattern.toLowerCase()).toSet();
      expect(patterns, isNot(contains('ru')));
      expect(patterns, isNot(contains('su')));
      expect(patterns, isNot(contains('xn--p1ai')));
      expect(patterns, containsAll(['sberbank.ru', 'gosuslugi.ru', 'ozon.ru']));
      expect(
        pack.inlineRules.length,
        lessThanOrEqualTo(SplitTunnelConstants.maxInlineRules),
      );
    });

    test('у каждого .srs-источника RU несколько зеркал и raw GitHub', () {
      final pack = RegionalPackCatalog.regionalPackFor('RU')!;
      expect(pack.effectiveRuleSetSources, isNotEmpty);
      for (final source in pack.effectiveRuleSetSources) {
        expect(source.backupUrls.length, greaterThanOrEqualTo(3));
        expect(source.urls.first, contains('jsdelivr.net'));
        expect(
          source.urls.any((u) => u.contains('raw.githubusercontent.com')),
          isTrue,
        );
      }
    });

    test('свежая установка: RU, умный режим, российский набор включён',
        () async {
      final controller = SplitTunnelController(
        storage: TestStorage(),
        initialRegionCode: 'RU',
      );
      addTearDown(controller.dispose);

      expect(controller.mode, RoutingMode.smart);
      final pack = RegionalPackCatalog.regionalPackFor('RU')!;
      expect(controller.isPackEnabled(pack), isTrue);
      final snapshot = controller.buildRoutingSnapshot();
      expect(snapshot.mode, RoutingMode.smart);
      expect(
        snapshot.effectiveInlineRules.any(
          (r) =>
              r.type == RuleType.domainSuffix &&
              r.pattern == 'sberbank.ru' &&
              r.action == RuleAction.direct,
        ),
        isTrue,
      );
    });

    test('pending-списки докачиваются сами после подключения VPN', () async {
      final calls = <({bool cacheOnly, List<String> ids})>[];
      final controller = SplitTunnelController(
        storage: TestStorage(),
        initialRegionCode: 'RU',
        onSyncGeoRuleSets: (specs, {cacheOnly = false}) async {
          calls.add(
            (
              cacheOnly: cacheOnly,
              ids: [for (final s in specs) s.id],
            ),
          );
          return RuleSetBatchSyncResult(
            ruleSetRefs: {
              for (final s in specs)
                s.id: LocalRuleSetRef(
                  tag: s.id,
                  path: '/tmp/${s.id}.srs',
                  action: s.action,
                ),
            },
            statuses: {for (final s in specs) s.id: PackSyncStatus.ready},
            sizesKb: {for (final s in specs) s.id: 32},
          );
        },
      );
      addTearDown(controller.dispose);

      expect(controller.hasPendingCatalogRetries, isTrue);
      await controller.retryPendingGeoRuleSets();
      expect(calls, hasLength(1));
      expect(calls.single.cacheOnly, isFalse);
      expect(calls.single.ids, contains('cat_ru_sites'));
      expect(calls.single.ids, contains('cat_ru_ips'));
      expect(controller.hasPendingCatalogRetries, isFalse);

      final snapshot = controller.buildRoutingSnapshot();
      expect(snapshot.ruleSets, isNotEmpty);

      await controller.retryPendingGeoRuleSets();
      expect(calls, hasLength(1), reason: 'повторно скачивать нечего');
    });

    test('правила провайдера остаются главными над набором России', () async {
      final controller = SplitTunnelController(
        storage: TestStorage(),
        initialRegionCode: 'RU',
      );
      addTearDown(controller.dispose);

      const providerPack = RoutingPack(
        id: 'provider:proxy_unblock',
        action: RuleAction.proxy,
        category: RoutingPackCategory.unblockProxy,
        source: RoutingPackSource.provider,
        enabledByDefault: true,
        inlineRules: [
          SplitRule(
            id: 'provider:youtube',
            type: RuleType.domainSuffix,
            pattern: 'youtube.com',
            action: RuleAction.proxy,
            builtin: true,
          ),
        ],
      );
      controller.syncProviderState(
        providerPacks: const [providerPack],
        providerName: 'TestProvider',
      );

      final snapshot = controller.buildRoutingSnapshot();
      final providerIdx = snapshot.effectiveInlineRules.indexWhere(
        (r) => r.pattern == 'youtube.com',
      );
      final regionalIdx = snapshot.effectiveInlineRules.indexWhere(
        (r) => r.pattern == 'sberbank.ru',
      );
      expect(providerIdx, isNonNegative);
      expect(regionalIdx, isNonNegative);
      expect(providerIdx, lessThan(regionalIdx));
    });
  });
}
