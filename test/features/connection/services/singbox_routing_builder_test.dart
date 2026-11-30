import 'dart:convert';

import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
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
      // 0..2: базовые (sniff, hijack-dns, reject multicast)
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

      // Split-DNS: final = remote-dns, пользовательский proxy стоит ПЕРЕД direct-пакетом!
      expect(dns['final'], 'remote-dns');
      expect(dnsRules[0], {
        'domain_suffix': ['mybank.ru'],
        'server': 'remote-dns',
      });
      expect(dnsRules[1], {
        'domain_suffix': ['ru'],
        'server': 'bootstrap-dns',
      });
      expect(dnsRules[2], {
        'rule_set': 'geo-ru',
        'server': 'bootstrap-dns',
      });
      // Инвариант #8: нет detour: direct.
      final servers =
          (dns['servers'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(servers.any((s) => s['detour'] == 'direct'), isFalse);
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
          'server': 'remote-dns',
        },
        {
          'rule_set': 'unblock',
          'server': 'remote-dns',
        },
      ]);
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

      expect(rules.any((r) => r['ip_is_private'] == true), isFalse);
      expect(dns.containsKey('rules'), isFalse);
      expect(dns['final'], 'remote-dns');
    });
  });
}
