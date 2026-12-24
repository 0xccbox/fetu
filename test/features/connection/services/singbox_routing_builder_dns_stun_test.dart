import 'dart:convert';

import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const node = ServerNode(
    id: 'n-1',
    name: 'FI-1',
    countryCode: 'FI',
    address: '198.51.100.10',
    protocol: ProtocolType.shadowsocks,
    config: {
      'server_port': 8388,
      'method': '2022-blake3-aes-256-gcm',
      'password': 'secret',
    },
  );

  Map<String, dynamic> decodeWith(RoutingSnapshot routing) =>
      jsonDecode(SingBoxConfigGenerator.generate(node, routing: routing))
          as Map<String, dynamic>;

  group('SingBoxRoutingBuilder — STUN block, Fallback DNS & Captive bypass',
      () {
    bool hasStunReject(Map<String, dynamic> config) =>
        ((config['route'] as Map<String, dynamic>)['rules'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .any((r) => r['protocol'] == 'stun' && r['action'] == 'reject');

    test('в global и smart STUN идёт через туннель — звонки Telegram работают',
        () {
      for (final mode in [RoutingMode.global, RoutingMode.smart]) {
        final config = decodeWith(
          RoutingSnapshot(
            mode: mode,
            bypassLocalNetwork: true,
            splitDnsEnabled: true,
          ),
        );
        expect(
          (config['route'] as Map<String, dynamic>)['final'],
          'proxy',
          reason: 'весь неопознанный трафик идёт через VPN в режиме $mode',
        );
        expect(
          hasStunReject(config),
          isFalse,
          reason: 'STUN — часть голосовых и видеозвонков Telegram, его нельзя '
              'отсекать, когда он и так идёт через туннель ($mode)',
        );
      }
    });

    test('в selective и строгой изоляции STUN по-прежнему отклоняется', () {
      final selective = decodeWith(
        const RoutingSnapshot(
          mode: RoutingMode.selective,
          bypassLocalNetwork: true,
          splitDnsEnabled: true,
        ),
      );
      expect(
        hasStunReject(selective),
        isTrue,
        reason: 'в selective маршрут по умолчанию direct — STUN дал бы утечку',
      );

      final strict = decodeWith(
        const RoutingSnapshot(
          mode: RoutingMode.global,
          splitDnsEnabled: false,
          strictIsolation: true,
        ),
      );
      expect(
        hasStunReject(strict),
        isTrue,
        reason: 'строгая изоляция отсекает STUN независимо от режима',
      );
    });

    test('использует primary + fallback + tunnel-resolver без detour: direct',
        () {
      final config = decodeWith(
        const RoutingSnapshot(
          mode: RoutingMode.global,
          bypassLocalNetwork: true,
          splitDnsEnabled: false,
          primaryDns: DnsEndpoint(
            rawAddress: 'https://dns.adguard-dns.com/dns-query',
            bootstrapIp: '94.140.14.14',
          ),
          fallbackDns: DnsEndpoint(
            rawAddress: 'https://doh.dns.sb/dns-query',
          ),
        ),
      );
      final dns = config['dns'] as Map<String, dynamic>;
      final servers =
          (dns['servers'] as List<dynamic>).cast<Map<String, dynamic>>();
      final rules =
          (dns['rules'] as List<dynamic>).cast<Map<String, dynamic>>();

      expect(
        servers.any(
          (s) => s['detour'] == 'direct' && s['tag'] != 'bootstrap-doh',
        ),
        isFalse,
      );
      expect(dns.containsKey('independent_cache'), isFalse);

      final primary = servers.firstWhere((s) => s['tag'] == 'remote-dns');
      expect(primary['type'], 'https');
      expect(primary['server'], '94.140.14.14');
      expect(primary['detour'], 'proxy');
      expect(primary['tls'], {
        'enabled': true,
        'server_name': 'dns.adguard-dns.com',
      });
      expect(primary.containsKey('domain_resolver'), isFalse);

      final fallback =
          servers.firstWhere((s) => s['tag'] == 'remote-dns-fallback');
      expect(fallback['type'], 'https');
      expect(fallback['server'], 'doh.dns.sb');
      expect(fallback['domain_resolver'], 'tunnel-resolver');
      expect(fallback['detour'], 'proxy');

      final resolver = servers.firstWhere((s) => s['tag'] == 'tunnel-resolver');
      expect(resolver['type'], 'https');
      expect(resolver['server'], '1.1.1.1');
      expect(resolver['detour'], 'proxy');

      expect(dns['final'], 'remote-dns-fallback');
      expect(rules, [
        {
          'action': 'evaluate',
          'server': 'remote-dns',
          'tag': 'eval_default',
          'timeout': '3s',
        },
        {
          'match_response': 'eval_default',
          'response_rcode': 'NOERROR',
          'action': 'respond',
        },
        {
          'match_response': 'eval_default',
          'response_rcode': 'NXDOMAIN',
          'action': 'respond',
        },
      ]);
    });

    test(
        'исключает IP-only .srs из dns.rules и чинит скобки IPv6 + block в selective',
        () {
      expect(
        DnsEndpoint.tryParse('[::1]:5353')?.bootstrapIp,
        '::1',
      );
      final v6Doh = DnsEndpoint.tryParse(
        'https://[2606:4700:4700::1111]/dns-query',
      )!;
      expect(v6Doh.displayHost, '2606:4700:4700::1111');
      final v6Server = v6Doh.toSingBoxServer(tag: 'remote-dns');
      expect(v6Server['server'], '2606:4700:4700::1111');
      expect(v6Server.containsKey('domain_resolver'), isFalse);

      final config = decodeWith(
        const RoutingSnapshot(
          mode: RoutingMode.selective,
          bypassLocalNetwork: true,
          splitDnsEnabled: true,
          userRules: [
            SplitRule(
              id: 'blk',
              type: RuleType.domainSuffix,
              pattern: 'tracker.example',
              action: RuleAction.block,
            ),
          ],
          ruleSets: [
            LocalRuleSetRef(
              tag: 'geoip-ru',
              path: '/tmp/geoip-ru.srs',
              action: RuleAction.proxy,
              isIpOnly: true,
            ),
            LocalRuleSetRef(
              tag: 'unblock',
              path: '/tmp/unblock.srs',
              action: RuleAction.proxy,
            ),
          ],
        ),
      );
      final dnsRules =
          ((config['dns'] as Map<String, dynamic>)['rules'] as List<dynamic>)
              .cast<Map<String, dynamic>>();
      final routeRules =
          ((config['route'] as Map<String, dynamic>)['rules'] as List<dynamic>)
              .cast<Map<String, dynamic>>();

      // В route попадают оба rule_set, а в dns.rules — только доменный.
      expect(
        routeRules.any((r) => r['rule_set'] == 'geoip-ru'),
        isTrue,
      );
      expect(
        dnsRules.any((r) => r['rule_set'] == 'geoip-ru'),
        isFalse,
      );
      expect(
        dnsRules.any((r) => r['rule_set'] == 'unblock'),
        isTrue,
      );
      // В selective-режиме block-домены гасятся NXDOMAIN до обращения к bootstrap-dns.
      expect(
        dnsRules.first,
        {
          'domain_suffix': ['tracker.example'],
          'action': 'predefined',
          'rcode': 'NXDOMAIN',
        },
      );
    });

    test('captiveBypassDomains обходят proxy и идут в bootstrap-dns', () {
      final config = decodeWith(
        const RoutingSnapshot(
          mode: RoutingMode.global,
          bypassLocalNetwork: true,
          splitDnsEnabled: false,
          bypassDomains: ['provider.example'],
          captiveBypassDomains: [
            'connectivitycheck.gstatic.com',
            'captive.apple.com',
          ],
        ),
      );
      final routeRules =
          ((config['route'] as Map<String, dynamic>)['rules'] as List<dynamic>)
              .cast<Map<String, dynamic>>();
      final dnsRules =
          ((config['dns'] as Map<String, dynamic>)['rules'] as List<dynamic>)
              .cast<Map<String, dynamic>>();

      expect(
        routeRules.any(
          (r) =>
              r['outbound'] == 'direct' &&
              (r['domain_suffix'] as List<dynamic>?)
                      ?.contains('captive.apple.com') ==
                  true &&
              (r['domain_suffix'] as List<dynamic>?)
                      ?.contains('provider.example') ==
                  true,
        ),
        isTrue,
      );
      final bootstrapRule =
          dnsRules.firstWhere((r) => r['server'] == 'bootstrap-dns');
      expect(
        bootstrapRule['domain_suffix'] as List<dynamic>,
        unorderedEquals([
          'captive.apple.com',
          'connectivitycheck.gstatic.com',
          'provider.example',
        ]),
      );
    });

    test('smart DNS: Слой 1 и block NXDOMAIN опережают direct-базы', () {
      final config = decodeWith(
        const RoutingSnapshot(
          mode: RoutingMode.smart,
          splitDnsEnabled: true,
          userRules: [
            SplitRule(
              id: 'u-allow',
              type: RuleType.domainSuffix,
              pattern: 'allow.tracker',
              action: RuleAction.proxy,
            ),
          ],
          packRules: [
            SplitRule(
              id: 'p-tracker',
              type: RuleType.domainSuffix,
              pattern: 'allow.tracker',
              action: RuleAction.block,
            ),
            SplitRule(
              id: 'p-ad',
              type: RuleType.domainSuffix,
              pattern: 'ad.ru',
              action: RuleAction.block,
            ),
            SplitRule(
              id: 'p-ru',
              type: RuleType.domainSuffix,
              pattern: 'ru',
              action: RuleAction.direct,
            ),
          ],
          ruleSets: [
            LocalRuleSetRef(
              tag: 'ads-block',
              path: '/tmp/ads.srs',
              action: RuleAction.block,
            ),
            LocalRuleSetRef(
              tag: 'geo-ru',
              path: '/tmp/ru.srs',
              action: RuleAction.direct,
            ),
          ],
        ),
      );
      final dnsRules =
          ((config['dns'] as Map<String, dynamic>)['rules'] as List<dynamic>)
              .cast<Map<String, dynamic>>();

      // Слой 1 (allow.tracker → evaluate/remote-dns) стоит раньше Layer 2 block.
      final userEvalIdx = dnsRules.indexWhere(
        (r) =>
            (r['domain_suffix'] as List?)?.contains('allow.tracker') == true &&
            r['action'] == 'evaluate',
      );
      final packBlockIdx = dnsRules.indexWhere(
        (r) =>
            (r['domain_suffix'] as List?)?.contains('ad.ru') == true &&
            r['action'] == 'predefined',
      );
      final srsBlockIdx = dnsRules.indexWhere(
        (r) => r['rule_set'] == 'ads-block' && r['action'] == 'predefined',
      );
      final ruDirectIdx = dnsRules.indexWhere(
        (r) => r['rule_set'] == 'geo-ru' && r['server'] == 'bootstrap-dns',
      );
      expect(userEvalIdx, greaterThanOrEqualTo(0));
      expect(packBlockIdx, greaterThan(userEvalIdx));
      expect(srsBlockIdx, greaterThan(userEvalIdx));
      expect(ruDirectIdx, greaterThan(packBlockIdx));
      expect(ruDirectIdx, greaterThan(srsBlockIdx));
    });
  });
}
