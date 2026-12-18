/// Регрессии движка правил, снимка маршрутизации, Слоя 2, провайдера и RouteChecker.
library;

import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/services/singbox_routing_builder.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/custom_rule_set.dart';
import 'package:fetu/features/split_tunnel/models/route_check_result.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/services/route_checker.dart';
import 'package:fetu/features/split_tunnel/services/routing_snapshot_builder.dart';
import 'package:fetu/features/split_tunnel/services/rule_engine.dart';
import 'package:fetu/features/split_tunnel/services/ruleset_catalog_helper.dart';
import 'package:fetu/features/subscription/models/subscription_split_tunnel.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  group('RuleEngine', () {
    test('пустые и невалидные значения не попадают в конфиг ядра', () {
      const rules = [
        SplitRule(
          id: 'empty-app',
          type: RuleType.app,
          pattern: ' , ',
          action: RuleAction.direct,
        ),
        SplitRule(
          id: 'cidr',
          type: RuleType.ipCidr,
          pattern: '10.0.0.0/8, bad, 192.168.0.0/16',
          action: RuleAction.direct,
        ),
        SplitRule(
          id: 'regex',
          type: RuleType.domainRegex,
          pattern: r'^(?!bad).*',
          action: RuleAction.block,
        ),
        SplitRule(
          id: 'proc',
          type: RuleType.process,
          pattern: 'steam.exe',
          action: RuleAction.direct,
          pathRegex: r'(?=bad)',
        ),
      ];
      final json = RuleEngine.buildRouteRules(rules);
      expect(json.any((r) => r.containsKey('package_name')), isFalse);
      expect(json.any((r) => r.containsKey('domain_regex')), isFalse);
      expect(json.any((r) => r.containsKey('process_path_regex')), isFalse);
      expect(
        json.firstWhere((r) => r.containsKey('ip_cidr'))['ip_cidr'],
        ['10.0.0.0/8', '192.168.0.0/16'],
      );

      final capped = RuleEngine.buildRouteRulesCapped([
        for (var i = 0; i < 300; i++)
          SplitRule(
            id: 'p$i',
            type: RuleType.process,
            pattern: 'app$i.exe',
            action: RuleAction.direct,
            pathRegex: r'^/opt/app/',
          ),
      ]);
      expect(
        capped.length,
        lessThanOrEqualTo(SplitTunnelConstants.maxInlineRules),
      );
    });
  });

  group('Слой 2 и bypass', () {
    test('block/proxy/direct сортируются вместе для inline и .srs', () {
      const snapshot = RoutingSnapshot(
        mode: RoutingMode.smart,
        packRules: [
          SplitRule(
            id: 'direct',
            type: RuleType.domainSuffix,
            pattern: 'direct.example',
            action: RuleAction.direct,
          ),
          SplitRule(
            id: 'proxy',
            type: RuleType.domainSuffix,
            pattern: 'proxy.example',
            action: RuleAction.proxy,
          ),
          SplitRule(
            id: 'block',
            type: RuleType.domainSuffix,
            pattern: 'block.example',
            action: RuleAction.block,
          ),
        ],
        ruleSets: [
          LocalRuleSetRef(
            tag: 'ref-direct',
            path: '/tmp/d.srs',
            action: RuleAction.direct,
          ),
          LocalRuleSetRef(
            tag: 'ref-proxy',
            path: '/tmp/p.srs',
            action: RuleAction.proxy,
          ),
          LocalRuleSetRef(
            tag: 'ref-block',
            path: '/tmp/b.srs',
            action: RuleAction.block,
          ),
        ],
      );
      final route = SingBoxRoutingBuilder.buildRouteConfig(routing: snapshot);
      final rules = (route['rules'] as List).cast<Map<String, dynamic>>();
      bool hasDomain(Map<String, dynamic> rule, String value) =>
          (rule['domain_suffix'] as List?)?.contains(value) == true;
      int rankOf(Map<String, dynamic> rule) {
        if (hasDomain(rule, 'block.example') ||
            rule['rule_set'] == 'ref-block') {
          return 0;
        }
        if (hasDomain(rule, 'proxy.example') ||
            rule['rule_set'] == 'ref-proxy') {
          return 1;
        }
        if (hasDomain(rule, 'direct.example') ||
            rule['rule_set'] == 'ref-direct') {
          return 2;
        }
        return -1;
      }

      final ranks = [
        for (final rule in rules)
          if (rankOf(rule) >= 0) rankOf(rule),
      ];
      expect(ranks, [0, 0, 1, 1, 2, 2]);
    });

    test('bypass идёт раньше user-правил, DNS fallback сравнивается целиком',
        () {
      const routing = RoutingSnapshot(
        mode: RoutingMode.smart,
        splitDnsEnabled: true,
        bypassDomains: ['update.provider.example'],
        userRules: [
          SplitRule(
            id: 'u',
            type: RuleType.domainSuffix,
            pattern: 'update.provider.example',
            action: RuleAction.block,
          ),
        ],
        primaryDns: DnsEndpoint(
          rawAddress: 'https://dns.example/dns-query',
          bootstrapIp: '1.1.1.1',
        ),
        fallbackDns: DnsEndpoint(
          rawAddress: 'https://dns.example/dns-query',
          bootstrapIp: '9.9.9.9',
        ),
      );
      final route = SingBoxRoutingBuilder.buildRouteConfig(routing: routing);
      final rules = (route['rules'] as List).cast<Map<String, dynamic>>();
      bool hasBypass(Map<String, dynamic> r) =>
          (r['domain_suffix'] as List?)?.contains('update.provider.example') ==
          true;
      final bypassIdx = rules.indexWhere(hasBypass);
      final userIdx = rules.indexWhere(
        (r) => hasBypass(r) && r['outbound'] != 'direct',
      );
      expect(bypassIdx, isNonNegative);
      expect(userIdx, greaterThan(bypassIdx));

      final dns = SingBoxRoutingBuilder.buildDnsConfig(routing: routing);
      final servers = (dns['servers'] as List).cast<Map<String, dynamic>>();
      expect(servers.any((s) => s['tag'] == 'remote-dns-fallback'), isTrue);
      final dnsRules = (dns['rules'] as List).cast<Map<String, dynamic>>();
      final dnsBypass = dnsRules.indexWhere(
        (r) =>
            (r['domain_suffix'] as List?)
                    ?.contains('update.provider.example') ==
                true &&
            r['server'] == 'bootstrap-dns',
      );
      final dnsUser = dnsRules.indexWhere((r) => r['rcode'] == 'NXDOMAIN');
      expect(dnsBypass, isNonNegative);
      expect(dnsUser, greaterThan(dnsBypass));
    });
  });

  group('Провайдер, снимок и RouteChecker', () {
    test('смешанный inline-пакет провайдера работает в global по block',
        () async {
      final controller = SplitTunnelController(storage: TestStorage());
      addTearDown(controller.dispose);
      controller.syncProviderState(
        providerPacks: const [
          RoutingPack(
            id: 'provider:mixed',
            action: RuleAction.proxy,
            category: RoutingPackCategory.unblockProxy,
            source: RoutingPackSource.provider,
            enabledByDefault: true,
            inlineRules: [
              SplitRule(
                id: 'p-block',
                type: RuleType.domainSuffix,
                pattern: 'ads.example',
                action: RuleAction.block,
              ),
              SplitRule(
                id: 'p-proxy',
                type: RuleType.domainSuffix,
                pattern: 'proxy.example',
                action: RuleAction.proxy,
              ),
            ],
          ),
        ],
        providerName: 'Test',
      );
      await controller.setRoutingMode(RoutingMode.global);
      expect(
        controller.buildRoutingSnapshot().packRules.map((r) => r.pattern),
        ['ads.example'],
      );
    });

    test('RouteChecker выбирает block раньше direct независимо от порядка', () {
      final result = RouteChecker.check(
        rawInput: 'ads.example',
        mode: RoutingMode.smart,
        userRules: const [],
        activePacks: const [
          RoutingPack(
            id: 'direct-pack',
            action: RuleAction.direct,
            category: RoutingPackCategory.regionalDirect,
            source: RoutingPackSource.catalog,
            enabledByDefault: true,
            inlineRules: [
              SplitRule(
                id: 'd',
                type: RuleType.domainSuffix,
                pattern: 'ads.example',
                action: RuleAction.direct,
              ),
            ],
          ),
          RoutingPack(
            id: 'block-pack',
            action: RuleAction.block,
            category: RoutingPackCategory.privacyBlock,
            source: RoutingPackSource.catalog,
            enabledByDefault: true,
            inlineRules: [
              SplitRule(
                id: 'b',
                type: RuleType.domainSuffix,
                pattern: 'ads.example',
                action: RuleAction.block,
              ),
            ],
          ),
        ],
      );
      expect(result!.action, RuleAction.block);
      expect(result.source, RouteMatchSource.packRule);
    });

    test('подписка: безопасный разбор, чистка, isIpOnly и свои .srs', () {
      final split = SubscriptionSplitTunnel.fromJson(const {
        'enabled': 'yes',
        'default_mode': 42,
        'rules': [
          {
            'type': 'domain_suffix',
            'patterns': ['*.Example.COM', '', '  '],
            'action': 'direct',
          },
          {
            'type': 'ip_cidr',
            'patterns': ['10.0.0.0/8', '', 5],
            'action': 'direct',
          },
        ],
        'rule_sets': [
          {
            'id': 'ips',
            'url': 'https://cdn.example/ips.srs',
            'is_ip_only': true,
            'action': 'proxy',
            'max_size_kb': 'big',
          },
        ],
      });
      final rules = split.toSplitRules();
      expect(rules.first.pattern, 'example.com');
      expect(rules.last.pattern, '10.0.0.0/8');
      final packs = split.toRoutingPacks();
      final ipPack = packs.firstWhere((p) => p.id == 'provider:ips');
      expect(ipPack.isIpOnly, isTrue);
      expect(ipPack.effectiveRuleSetSources.single.isIpOnly, isTrue);

      final sources = RuleSetCatalogHelper.collectCatalogAndCustomSources(
        regionCode: 'GLOBAL',
        mode: RoutingMode.smart,
        customRuleSets: const [
          CustomRuleSet(
            id: 'c1',
            name: 'on',
            url: 'https://cdn.example/on.srs',
            action: RuleAction.proxy,
          ),
          CustomRuleSet(
            id: 'c2',
            name: 'off',
            url: 'https://cdn.example/off.srs',
            action: RuleAction.proxy,
            enabled: false,
          ),
        ],
      );
      expect(sources.any((s) => s.id == 'c1'), isTrue);
      expect(sources.any((s) => s.id == 'c2'), isFalse);
    });

    test('RoutingSnapshotBuilder стабильно сортирует равные действия', () {
      final snapshot = RoutingSnapshotBuilder.build(
        mode: RoutingMode.smart,
        bypassLocalNetwork: false,
        splitDnsEnabled: false,
        rules: const [],
        activePacks: const [
          RoutingPack(
            id: 'a',
            action: RuleAction.direct,
            category: RoutingPackCategory.regionalDirect,
            source: RoutingPackSource.catalog,
            inlineRules: [
              SplitRule(
                id: 'a1',
                type: RuleType.domainSuffix,
                pattern: 'first.example',
                action: RuleAction.direct,
              ),
            ],
          ),
          RoutingPack(
            id: 'b',
            action: RuleAction.direct,
            category: RoutingPackCategory.regionalDirect,
            source: RoutingPackSource.catalog,
            inlineRules: [
              SplitRule(
                id: 'b1',
                type: RuleType.domainSuffix,
                pattern: 'second.example',
                action: RuleAction.direct,
              ),
            ],
          ),
        ],
        syncedRuleSets: const {},
        disabledPackIds: const {},
      );
      expect(
        snapshot.packRules.map((r) => r.pattern),
        ['first.example', 'second.example'],
      );
    });
  });
}
