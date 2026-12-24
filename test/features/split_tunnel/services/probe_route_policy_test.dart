import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_set_source_spec.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/services/probe_route_policy.dart';
import 'package:flutter_test/flutter_test.dart';

SplitRule _rule(
  RuleType type,
  String pattern, {
  RuleAction action = RuleAction.direct,
  bool enabled = true,
}) =>
    SplitRule(
      id: 'test:${type.name}:$pattern',
      type: type,
      pattern: pattern,
      action: action,
      enabled: enabled,
    );

RoutingPack _pack({
  List<SplitRule> inlineRules = const <SplitRule>[],
  List<RuleSetSourceSpec> sources = const <RuleSetSourceSpec>[],
  RuleAction action = RuleAction.direct,
}) =>
    RoutingPack(
      id: 'pack:test',
      action: action,
      category: RoutingPackCategory.regionalDirect,
      source: RoutingPackSource.catalog,
      inlineRules: inlineRules,
      ruleSetSources: sources,
    );

void main() {
  group('ProbeRoutePolicy', () {
    test('глобальный режим без исключений разрешает зонд', () {
      final decision = ProbeRoutePolicy.evaluate(
        effectiveMode: RoutingMode.global,
        strictIsolation: false,
        userRules: const <SplitRule>[],
      );
      expect(decision.canProbe, isTrue);
      expect(decision.hasDirectTraffic, isFalse);
    });

    test('раздельные режимы запрещают зонд и помечают прямой трафик', () {
      for (final mode in [RoutingMode.smart, RoutingMode.selective]) {
        final decision = ProbeRoutePolicy.evaluate(
          effectiveMode: mode,
          strictIsolation: false,
          userRules: const <SplitRule>[],
        );
        expect(decision.canProbe, isFalse, reason: mode.name);
        expect(decision.hasDirectTraffic, isTrue, reason: mode.name);
      }
    });

    test(
        'глобальный режим с прямым правилом для сайта: зонд разрешён, '
        'но тексты должны учитывать исключение', () {
      final decision = ProbeRoutePolicy.evaluate(
        effectiveMode: RoutingMode.global,
        strictIsolation: false,
        userRules: [_rule(RuleType.domainSuffix, 'vk.com')],
      );
      expect(decision.canProbe, isTrue);
      expect(decision.hasDirectTraffic, isTrue);
    });

    test('прямое доменное правило, совпадающее с зондом, запрещает зонд', () {
      final rules = [
        _rule(RuleType.domain, 'cloudflare-dns.com'),
        _rule(RuleType.domainSuffix, 'cloudflare-dns.com'),
        _rule(RuleType.domainKeyword, 'cloudflare'),
        _rule(RuleType.domainRegex, r'^cloudflare-dns\.com$'),
      ];
      for (final rule in rules) {
        final decision = ProbeRoutePolicy.evaluate(
          effectiveMode: RoutingMode.global,
          strictIsolation: false,
          userRules: [rule],
        );
        expect(decision.canProbe, isFalse, reason: rule.toString());
        expect(decision.hasDirectTraffic, isTrue, reason: rule.toString());
      }
    });

    test('прямой CIDR, покрывающий IPv4/IPv6 зонда, запрещает зонд', () {
      for (final cidr in [
        '1.1.1.0/24',
        '1.0.0.0/8',
        '0.0.0.0/0',
        '2606:4700:4700::/48',
      ]) {
        final decision = ProbeRoutePolicy.evaluate(
          effectiveMode: RoutingMode.global,
          strictIsolation: false,
          userRules: [_rule(RuleType.ipCidr, cidr)],
        );
        expect(decision.canProbe, isFalse, reason: cidr);
      }
      final unrelated = ProbeRoutePolicy.evaluate(
        effectiveMode: RoutingMode.global,
        strictIsolation: false,
        userRules: [_rule(RuleType.ipCidr, '203.0.113.0/24')],
      );
      expect(unrelated.canProbe, isTrue);
      expect(unrelated.hasDirectTraffic, isTrue);
    });

    test('правила приложений и процессов считаются риском для зонда', () {
      for (final rule in [
        _rule(RuleType.app, 'com.fetu.app'),
        _rule(RuleType.process, 'Fetu.exe'),
      ]) {
        final decision = ProbeRoutePolicy.evaluate(
          effectiveMode: RoutingMode.global,
          strictIsolation: false,
          userRules: [rule],
        );
        expect(decision.canProbe, isFalse, reason: rule.toString());
        expect(decision.hasDirectTraffic, isTrue, reason: rule.toString());
      }
    });

    test('выключенные и proxy-правила не блокируют зонд', () {
      final decision = ProbeRoutePolicy.evaluate(
        effectiveMode: RoutingMode.global,
        strictIsolation: false,
        userRules: [
          _rule(RuleType.domainSuffix, 'cloudflare-dns.com', enabled: false),
          _rule(
            RuleType.domainSuffix,
            'cloudflare-dns.com',
            action: RuleAction.proxy,
          ),
        ],
      );
      expect(decision.canProbe, isTrue);
      expect(decision.hasDirectTraffic, isFalse);
    });

    test('прямой инлайн-пакет или direct .srs запрещает зонд', () {
      final withInline = ProbeRoutePolicy.evaluate(
        effectiveMode: RoutingMode.global,
        strictIsolation: false,
        userRules: const <SplitRule>[],
        activePacks: [
          _pack(inlineRules: [_rule(RuleType.ipCidr, '1.1.1.0/24')]),
        ],
      );
      expect(withInline.canProbe, isFalse);
      expect(withInline.hasDirectTraffic, isTrue);

      final withRuleSet = ProbeRoutePolicy.evaluate(
        effectiveMode: RoutingMode.global,
        strictIsolation: false,
        userRules: const <SplitRule>[],
        activePacks: [
          _pack(
            sources: const [
              RuleSetSourceSpec(
                id: 'geoip-direct',
                packId: 'pack:test',
                urls: ['https://rules.example/direct.srs'],
                action: RuleAction.direct,
              ),
            ],
          ),
        ],
      );
      expect(withRuleSet.canProbe, isFalse);
      expect(withRuleSet.hasDirectTraffic, isTrue);
    });

    test('строгая изоляция снимает прямые исключения и разрешает зонд', () {
      final decision = ProbeRoutePolicy.evaluate(
        effectiveMode: RoutingMode.global,
        strictIsolation: true,
        userRules: [
          _rule(RuleType.domainSuffix, 'cloudflare-dns.com'),
          _rule(RuleType.app, 'com.fetu.app'),
        ],
        activePacks: [
          _pack(inlineRules: [_rule(RuleType.ipCidr, '1.1.1.0/24')]),
        ],
      );
      expect(decision.canProbe, isTrue);
      expect(decision.hasDirectTraffic, isFalse);
    });
  });
}
