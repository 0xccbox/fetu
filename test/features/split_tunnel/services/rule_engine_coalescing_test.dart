import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/services/rule_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RuleEngine.buildRouteRulesCapped — склейка соседних правил', () {
    test('склеивает только соседние правила одного типа и действия', () {
      const rules = [
        SplitRule(
          id: '1',
          type: RuleType.domainSuffix,
          pattern: 'a.example',
          action: RuleAction.block,
        ),
        SplitRule(
          id: '2',
          type: RuleType.domainSuffix,
          pattern: 'b.example',
          action: RuleAction.block,
        ),
        SplitRule(
          id: '3',
          type: RuleType.domainSuffix,
          pattern: 'c.example',
          action: RuleAction.proxy,
        ),
        SplitRule(
          id: '4',
          type: RuleType.domainKeyword,
          pattern: 'track',
          action: RuleAction.proxy,
        ),
        SplitRule(
          id: '5',
          type: RuleType.domainSuffix,
          pattern: 'd.example',
          action: RuleAction.block,
        ),
        SplitRule(
          id: '6',
          type: RuleType.domainSuffix,
          pattern: 'e.example',
          action: RuleAction.proxy,
        ),
        SplitRule(
          id: '7',
          type: RuleType.domainSuffix,
          pattern: 'f.example',
          action: RuleAction.proxy,
        ),
      ];

      final json = RuleEngine.buildRouteRulesCapped(rules);
      expect(json, [
        {
          'domain_suffix': ['a.example', 'b.example'],
          'action': 'reject',
        },
        {
          'domain_suffix': ['c.example'],
          'outbound': 'proxy',
        },
        {
          'domain_keyword': ['track'],
          'outbound': 'proxy',
        },
        {
          'domain_suffix': ['d.example'],
          'action': 'reject',
        },
        {
          'domain_suffix': ['e.example', 'f.example'],
          'outbound': 'proxy',
        },
      ]);
    });

    test('дедуплицирует значения при склейке многозначных правил', () {
      const rules = [
        SplitRule(
          id: '1',
          type: RuleType.app,
          pattern: 'com.a, com.b',
          action: RuleAction.direct,
        ),
        SplitRule(
          id: '2',
          type: RuleType.app,
          pattern: 'com.c, com.b',
          action: RuleAction.direct,
        ),
      ];
      final json = RuleEngine.buildRouteRulesCapped(rules);
      expect(json, [
        {
          'package_name': ['com.a', 'com.b', 'com.c'],
          'outbound': 'direct',
        },
      ]);
    });

    test('не склеивает правила процессов с маской папки и не ломает лимит', () {
      final rules = [
        for (var i = 0; i < 300; i++)
          SplitRule(
            id: 'p$i',
            type: RuleType.process,
            pattern: 'app$i.exe',
            action: RuleAction.proxy,
            pathRegex: r'^/opt/app/',
          ),
      ];
      final json = RuleEngine.buildRouteRulesCapped(rules);
      expect(
        json.length,
        lessThanOrEqualTo(SplitTunnelConstants.maxInlineRules),
      );
      // Первая пара process_name + process_path_regex не склеена в один объект.
      expect(json.first.containsKey('process_name'), isTrue);
      expect(json[1].containsKey('process_path_regex'), isTrue);
    });
  });
}
