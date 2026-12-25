import 'dart:convert';

import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/services/ruleset_catalog_helper.dart';
import 'package:fetu/features/split_tunnel/services/split_rule_edits.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  group('Уникальность ID пользовательских правил и списков', () {
    test(
        'два add в одну микросекунду получают разные ID, удаление снимает одно',
        () {
      final first = SplitRuleEdits.add(
        const <SplitRule>[],
        type: RuleType.domainSuffix,
        pattern: 'example.com',
        action: RuleAction.direct,
        nowMicros: 777,
      ).rules!;
      final second = SplitRuleEdits.add(
        first,
        type: RuleType.domainSuffix,
        pattern: 'other.org',
        action: RuleAction.proxy,
        nowMicros: 777,
      ).rules!;

      expect(second.map((r) => r.id).toSet(), hasLength(2));

      final target = second.firstWhere((r) => r.pattern == 'other.org');
      final afterRemove = SplitRuleEdits.remove(second, target.id).rules!;
      expect(afterRemove, hasLength(1));
      expect(afterRemove.single.pattern, 'example.com');
    });

    test('одинаковый timestampMicros для двух .srs списков не даёт дубль ID',
        () {
      final first = RuleSetCatalogHelper.createCustomDraft(
        rawUrl: 'https://rules.example.com/one.srs',
        action: RuleAction.direct,
        existing: const [],
        maxCount: 10,
        timestampMicros: 4242,
      ).entry!;
      final second = RuleSetCatalogHelper.createCustomDraft(
        rawUrl: 'https://rules.example.com/two.srs',
        action: RuleAction.proxy,
        existing: [first],
        maxCount: 10,
        timestampMicros: 4242,
      ).entry!;

      expect(second.id, isNot(first.id));
    });

    test(
        'initialize разводит старые дубли ID в сохранённых правилах, '
        'updateRule меняет только выбранное правило', () async {
      final storage = TestStorage();
      await storage.write(
        key: SplitTunnelConstants.storageKey,
        value: jsonEncode([
          const SplitRule(
            id: 'user:777',
            type: RuleType.domainSuffix,
            pattern: 'example.com',
            action: RuleAction.direct,
          ).toJson(),
          const SplitRule(
            id: 'user:777',
            type: RuleType.domainSuffix,
            pattern: 'other.org',
            action: RuleAction.proxy,
          ).toJson(),
        ]),
      );

      final controller = SplitTunnelController(storage: storage);
      addTearDown(controller.dispose);
      await controller.initialize();

      expect(controller.rules, hasLength(2));
      expect(controller.rules.map((r) => r.id).toSet(), hasLength(2));

      final other = controller.rules.firstWhere(
        (r) => r.pattern == 'other.org',
      );
      await controller.updateRule(
        other.id,
        type: RuleType.domainSuffix,
        pattern: 'api.example.com',
        action: RuleAction.proxy,
      );

      expect(controller.rules, hasLength(2));
      expect(
        controller.rules.map((r) => r.pattern).toSet(),
        {'example.com', 'api.example.com'},
      );
      expect(controller.checkRoute('example.com')!.action, RuleAction.direct);
      expect(
        controller.checkRoute('api.example.com')!.action,
        RuleAction.proxy,
      );
    });
  });
}
