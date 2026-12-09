import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/services/shoes/shoes_routing_builder.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:flutter_test/flutter_test.dart';

List<Map<String, dynamic>> _rules(RoutingSnapshot routing) =>
    ShoesRoutingBuilder.buildTun(
      dns: const {'servers': <Map<String, dynamic>>[]},
      routing: routing,
    )['rules'] as List<Map<String, dynamic>>;

Iterable<Map<String, dynamic>> _rulesWithKey(
  List<Map<String, dynamic>> rules,
  String key,
) =>
    rules.where(
      (rule) => (rule['conditions'] as Map<String, dynamic>).containsKey(key),
    );

SplitRule _domainRule(String id, String pattern) => SplitRule(
      id: id,
      type: RuleType.domainSuffix,
      pattern: pattern,
      action: RuleAction.direct,
    );

void main() {
  group('ShoesRoutingBuilder', () {
    test('инлайн-правила пакета обрезаются по лимиту, как у sing-box', () {
      final packRules = [
        for (var i = 0; i < SplitTunnelConstants.maxInlineRules + 100; i++)
          _domainRule('pack:$i', 'pack$i.example'),
      ];

      final rules = _rules(RoutingSnapshot(packRules: packRules));
      final inline = _rulesWithKey(rules, 'domain_suffix').toList();

      expect(inline.length, SplitTunnelConstants.maxInlineRules);
      expect(
        inline.first['conditions'],
        containsPair('domain_suffix', ['pack0.example']),
      );
      const lastIndex = SplitTunnelConstants.maxInlineRules - 1;
      expect(
        inline.last['conditions'],
        containsPair('domain_suffix', ['pack$lastIndex.example']),
      );
    });

    test('выключенные правила и правила приложений в лимит не попадают', () {
      final packRules = [
        for (var i = 0; i < SplitTunnelConstants.maxInlineRules; i++)
          _domainRule('pack:$i', 'pack$i.example'),
        _domainRule('pack:off', 'off.example').copyWith(enabled: false),
        const SplitRule(
          id: 'app:1',
          type: RuleType.app,
          pattern: 'com.example.app',
          action: RuleAction.direct,
        ),
      ];

      final inline = _rulesWithKey(
        _rules(RoutingSnapshot(packRules: packRules)),
        'domain_suffix',
      );

      expect(inline.length, SplitTunnelConstants.maxInlineRules);
      expect(
        inline.every(
          (rule) => !((rule['conditions']
                  as Map<String, dynamic>)['domain_suffix'] as List)
              .contains('off.example'),
        ),
        isTrue,
      );
    });

    test('набор .srs подключается файловым источником с абсолютным путём', () {
      final rules = _rules(
        const RoutingSnapshot(
          ruleSets: [
            LocalRuleSetRef(
              tag: 'ads',
              path: '/data/user/0/com.fetu.app/files/rules/ads.srs',
              action: RuleAction.block,
            ),
            LocalRuleSetRef(
              tag: 'ru',
              path: '/data/user/0/com.fetu.app/files/rules/ru.srs',
              action: RuleAction.direct,
            ),
          ],
        ),
      );

      expect(
        rules,
        containsAll(<Map<String, dynamic>>[
          {
            'conditions': {
              'path': '/data/user/0/com.fetu.app/files/rules/ads.srs',
            },
            'action': 'block',
          },
          {
            'conditions': {
              'path': '/data/user/0/com.fetu.app/files/rules/ru.srs',
            },
            'action': 'allow',
            'client_chain': ['direct'],
          },
        ]),
      );
    });

    test('строгая изоляция отбрасывает наборы без блокировки, как sing-box',
        () {
      final rules = _rules(
        const RoutingSnapshot(
          strictIsolation: true,
          ruleSets: [
            LocalRuleSetRef(
              tag: 'ru',
              path: '/rules/ru.srs',
              action: RuleAction.direct,
            ),
            LocalRuleSetRef(
              tag: 'ads',
              path: '/rules/ads.srs',
              action: RuleAction.block,
            ),
          ],
        ),
      );

      final paths = _rulesWithKey(rules, 'path')
          .map((rule) => (rule['conditions'] as Map<String, dynamic>)['path'])
          .toList();
      expect(paths, ['/rules/ads.srs']);
    });

    test('коды стран geoip не попадают в конфиг, private — попадает', () {
      final rules = _rules(
        const RoutingSnapshot(
          bypassLocalNetwork: false,
          blockStun: false,
          ipv6Enabled: true,
          packRules: [
            SplitRule(
              id: 'geo:ru',
              type: RuleType.geoip,
              pattern: 'ru',
              action: RuleAction.direct,
            ),
            SplitRule(
              id: 'geo:private',
              type: RuleType.geoip,
              pattern: 'private',
              action: RuleAction.block,
            ),
          ],
        ),
      );

      // multicast-блокировка, правило private и действие по умолчанию:
      // правило со страной не добавило ничего.
      expect(rules.length, 3);
      final privateRules = _rulesWithKey(rules, 'ip_cidr')
          .where(
            (rule) => ((rule['conditions'] as Map<String, dynamic>)['ip_cidr']
                    as List)
                .contains('10.0.0.0/8'),
          )
          .toList();
      expect(privateRules.length, 1);
      expect(privateRules.single['action'], 'block');
    });
  });
}
