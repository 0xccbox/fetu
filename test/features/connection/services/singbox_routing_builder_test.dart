import 'dart:convert';

import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/connection/services/singbox_routing_builder.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const node = ServerNode(
    id: 'node-1',
    name: 'DE-1',
    countryCode: 'DE',
    address: '1.2.3.4',
    protocol: ProtocolType.shadowsocks,
    config: {
      'server_port': 8388,
      'method': '2022-blake3-aes-256-gcm',
      'password': 'pw',
    },
  );

  Map<String, dynamic> decode(String config) =>
      jsonDecode(config) as Map<String, dynamic>;

  group('SingBoxRoutingBuilder — режимы, Split-DNS и 3-слойный приоритет', () {
    test(
        'smart режим: пользователь → LAN → пакеты → .srs → final: proxy + Split-DNS',
        () {
      const routing = RoutingSnapshot(
        mode: RoutingMode.smart,
        bypassLocalNetwork: true,
        splitDnsEnabled: true,
        userRules: [
          SplitRule(
            id: 'u1',
            type: RuleType.domainSuffix,
            pattern: 'mybank.ru',
            action: RuleAction.proxy,
          ),
        ],
        packRules: [
          SplitRule(
            id: 'p1',
            type: RuleType.domainSuffix,
            pattern: 'ru',
            action: RuleAction.direct,
          ),
        ],
        ruleSets: [
          LocalRuleSetRef(
            tag: 'geo-ru',
            path: '/tmp/geo-ru.srs',
            action: RuleAction.direct,
          ),
        ],
      );

      final config = decode(
        SingBoxConfigGenerator.generate(node, routing: routing),
      );
      final route = config['route'] as Map<String, dynamic>;
      final rules =
          (route['rules'] as List<dynamic>).cast<Map<String, dynamic>>();
      final dns = config['dns'] as Map<String, dynamic>;
      final dnsRules =
          (dns['rules'] as List<dynamic>).cast<Map<String, dynamic>>();

      expect(route['final'], 'proxy');
      // 0..2: базовые (sniff, hijack-dns, reject multicast). STUN в smart
      // не отклоняется: он идёт через туннель и нужен звонкам Telegram.
      // 3: Слой 1 (userRule: mybank.ru -> proxy)
      expect(rules[3], {
        'domain_suffix': ['mybank.ru'],
        'outbound': 'proxy',
      });
      // 4: LAN bypass
      expect(rules[4], {'ip_is_private': true, 'outbound': 'direct'});
      // 5: Слой 2 (packRule: ru -> direct)
      expect(rules[5], {
        'domain_suffix': ['ru'],
        'outbound': 'direct',
      });
      // 6: Слой 2 (.srs rule_set)
      expect(rules[6], {'rule_set': 'geo-ru', 'outbound': 'direct'});

      // Split-DNS: final = remote-dns-fallback, пользовательский proxy пробует remote-dns
      // с отказом на fallback ПЕРЕД direct-пакетом!
      expect(dns['final'], 'remote-dns-fallback');
      expect(dnsRules.take(6).toList(), [
        {
          'domain_suffix': ['mybank.ru'],
          'action': 'evaluate',
          'server': 'remote-dns',
          'tag': 'eval_0',
          'timeout': '3s',
        },
        {
          'match_response': 'eval_0',
          'response_rcode': 'NOERROR',
          'action': 'respond',
        },
        {
          'match_response': 'eval_0',
          'response_rcode': 'NXDOMAIN',
          'action': 'respond',
        },
        {
          'domain_suffix': ['mybank.ru'],
          'action': 'route',
          'server': 'remote-dns-fallback',
        },
        {
          'domain_suffix': ['ru'],
          'server': 'bootstrap-dns',
        },
        {
          'rule_set': 'geo-ru',
          'server': 'bootstrap-dns',
        },
      ]);
      // Инвариант #8: напрямую идёт только шифрованный bootstrap-DNS.
      final servers =
          (dns['servers'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(
        servers.any(
          (s) => s['detour'] == 'direct' && s['tag'] != 'bootstrap-doh',
        ),
        isFalse,
      );
    });

    test('selective режим: final = direct, proxy-правила идут через remote-dns',
        () {
      const routing = RoutingSnapshot(
        mode: RoutingMode.selective,
        bypassLocalNetwork: true,
        splitDnsEnabled: true,
        packRules: [
          SplitRule(
            id: 'ai',
            type: RuleType.domainSuffix,
            pattern: 'openai.com',
            action: RuleAction.proxy,
          ),
        ],
        ruleSets: [
          LocalRuleSetRef(
            tag: 'unblock',
            path: '/tmp/unblock.srs',
            action: RuleAction.proxy,
          ),
        ],
      );

      final config = decode(
        SingBoxConfigGenerator.generate(node, routing: routing),
      );
      final route = config['route'] as Map<String, dynamic>;
      final dns = config['dns'] as Map<String, dynamic>;
      final dnsRules =
          (dns['rules'] as List<dynamic>).cast<Map<String, dynamic>>();

      expect(route['final'], 'direct');
      expect(dns['final'], 'bootstrap-dns');
      expect(dnsRules, [
        {
          'domain_suffix': ['openai.com'],
          'action': 'evaluate',
          'server': 'remote-dns',
          'tag': 'eval_0',
          'timeout': '3s',
        },
        {
          'match_response': 'eval_0',
          'response_rcode': 'NOERROR',
          'action': 'respond',
        },
        {
          'match_response': 'eval_0',
          'response_rcode': 'NXDOMAIN',
          'action': 'respond',
        },
        {
          'domain_suffix': ['openai.com'],
          'action': 'route',
          'server': 'remote-dns-fallback',
        },
        {
          'rule_set': 'unblock',
          'action': 'evaluate',
          'server': 'remote-dns',
          'tag': 'eval_1',
          'timeout': '3s',
        },
        {
          'match_response': 'eval_1',
          'response_rcode': 'NOERROR',
          'action': 'respond',
        },
        {
          'match_response': 'eval_1',
          'response_rcode': 'NXDOMAIN',
          'action': 'respond',
        },
        {
          'rule_set': 'unblock',
          'action': 'route',
          'server': 'remote-dns-fallback',
        },
      ]);
    });

    test('omits removed inline GeoIP rules from every config source', () {
      const userGeo = SplitRule(
        id: 'user-geo',
        type: RuleType.geoip,
        pattern: 'ru',
        action: RuleAction.direct,
      );
      const packGeo = SplitRule(
        id: 'pack-geo',
        type: RuleType.geoip,
        pattern: 'de',
        action: RuleAction.direct,
      );
      const extraGeo = SplitRule(
        id: 'extra-geo',
        type: RuleType.geoip,
        pattern: 'us',
        action: RuleAction.direct,
      );
      const privateGeo = SplitRule(
        id: 'private-geo',
        type: RuleType.geoip,
        pattern: 'PRIVATE, ru',
        action: RuleAction.block,
      );
      const cidr = SplitRule(
        id: 'cidr',
        type: RuleType.ipCidr,
        pattern: '192.0.2.0/24',
        action: RuleAction.block,
      );
      const geoSet = LocalRuleSetRef(
        tag: 'geo-ru',
        path: '/tmp/geo-ru.srs',
        action: RuleAction.direct,
      );
      const snapshot = RoutingSnapshot(
        mode: RoutingMode.smart,
        bypassLocalNetwork: false,
        splitDnsEnabled: true,
        userRules: [userGeo, privateGeo, cidr],
        packRules: [packGeo],
        ruleSets: [geoSet],
      );

      for (final config in [
        decode(
          SingBoxConfigGenerator.generate(
            node,
            routing: snapshot,
            splitRules: [extraGeo],
          ),
        ),
        decode(
          SingBoxConfigGenerator.generate(
            node,
            splitRules: [extraGeo, privateGeo, cidr],
            ruleSets: [geoSet],
          ),
        ),
      ]) {
        final route = config['route'] as Map<String, dynamic>;
        final rules =
            (route['rules'] as List<dynamic>).cast<Map<String, dynamic>>();
        expect(rules.any((rule) => rule.containsKey('geoip')), isFalse);
        expect(rules.skip(3), [
          {'ip_is_private': true, 'action': 'reject'},
          {
            'ip_cidr': ['192.0.2.0/24'],
            'action': 'reject',
          },
          {'rule_set': 'geo-ru', 'outbound': 'direct'},
        ]);
        expect(route['final'], 'proxy');
        expect(route['rule_set'], [
          {
            'type': 'local',
            'tag': 'geo-ru',
            'format': 'binary',
            'path': '/tmp/geo-ru.srs',
          },
        ]);
      }
    });

    test('отключение Split-DNS и LAN bypass возвращает чистый remote-dns', () {
      const routing = RoutingSnapshot(
        mode: RoutingMode.global,
        bypassLocalNetwork: false,
        splitDnsEnabled: false,
      );

      final config = decode(
        SingBoxConfigGenerator.generate(node, routing: routing),
      );
      final route = config['route'] as Map<String, dynamic>;
      final rules =
          (route['rules'] as List<dynamic>).cast<Map<String, dynamic>>();
      final dns = config['dns'] as Map<String, dynamic>;

      final dnsRules =
          (dns['rules'] as List<dynamic>).cast<Map<String, dynamic>>();

      expect(rules.any((r) => r['ip_is_private'] == true), isFalse);
      expect(dnsRules.any((r) => r['server'] == 'bootstrap-dns'), isFalse);
      expect(dnsRules.first['action'], 'evaluate');
      expect(dnsRules.first['server'], 'remote-dns');
      expect(dns['final'], 'remote-dns-fallback');
    });

    test('bypassDomains пускает домены подписки напрямую даже в global-режиме',
        () {
      const routing = RoutingSnapshot(
        mode: RoutingMode.global,
        bypassLocalNetwork: false,
        splitDnsEnabled: false,
        bypassDomains: ['subscriptions.example', 'backup.example'],
      );

      final config = decode(
        SingBoxConfigGenerator.generate(node, routing: routing),
      );
      final routeRules =
          ((config['route'] as Map<String, dynamic>)['rules'] as List<dynamic>)
              .cast<Map<String, dynamic>>();
      final dnsRules =
          ((config['dns'] as Map<String, dynamic>)['rules'] as List<dynamic>)
              .cast<Map<String, dynamic>>();

      expect(routeRules[3], {
        'domain_suffix': ['subscriptions.example', 'backup.example'],
        'outbound': 'direct',
      });
      expect(dnsRules.first, {
        'domain_suffix': ['subscriptions.example', 'backup.example'],
        'server': 'bootstrap-dns',
      });
    });
  });

  test('слой 1 и слой 2 делят один бюджет inline-записей (A15)', () {
    SplitRule rule(String id, RuleAction action) => SplitRule(
          id: id,
          type: RuleType.domainSuffix,
          pattern: '$id.example',
          action: action,
        );
    final snapshot = RoutingSnapshot(
      mode: RoutingMode.smart,
      bypassLocalNetwork: false,
      splitDnsEnabled: false,
      userRules: [for (var i = 0; i < 300; i++) rule('u$i', RuleAction.direct)],
      packRules: [for (var i = 0; i < 300; i++) rule('p$i', RuleAction.proxy)],
    );

    final route = SingBoxRoutingBuilder.buildRouteConfig(routing: snapshot);
    final rules =
        (route['rules'] as List<dynamic>).cast<Map<String, dynamic>>();
    final inline = rules.where(
      (r) =>
          r.containsKey('domain_suffix') &&
          (r['outbound'] == 'direct' || r['outbound'] == 'proxy'),
    );
    expect(
      inline.length,
      lessThanOrEqualTo(SplitTunnelConstants.maxInlineRules),
    );
    // Пользовательские direct-правила сохраняют приоритет над пакетными.
    final firstProxy = rules.indexWhere(
      (r) => r['outbound'] == 'proxy' && r.containsKey('domain_suffix'),
    );
    final lastUser = rules.lastIndexWhere(
      (r) =>
          r['outbound'] == 'direct' &&
          r['domain_suffix'] is List &&
          (r['domain_suffix'] as List).any((d) => '$d'.startsWith('u')),
    );
    expect(firstProxy, greaterThan(lastUser));
  });
}
