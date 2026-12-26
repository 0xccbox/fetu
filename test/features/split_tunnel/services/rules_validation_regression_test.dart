/// Регрессии валидации, хранилища и правок правил маршрутизации.
library;

import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/models/split_tunnel_error.dart';
import 'package:fetu/features/split_tunnel/services/split_rule_edits.dart';
import 'package:fetu/features/split_tunnel/services/split_rule_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

SplitRule _rule(
  String id, {
  RuleType type = RuleType.domainSuffix,
  String pattern = 'example.com',
  RuleAction action = RuleAction.direct,
  bool enabled = true,
}) =>
    SplitRule(
      id: id,
      type: type,
      pattern: pattern,
      action: action,
      enabled: enabled,
    );

void main() {
  group('SplitRuleValidator', () {
    test('редактирование выключенного правила не упирается в лимит', () {
      final active = List.generate(
        SplitTunnelConstants.maxInlineRules,
        (i) => _rule('r$i', pattern: 'd$i.com'),
      );
      final rules = [
        ...active,
        _rule('off', pattern: 'old.com', enabled: false),
      ];
      expect(
        SplitRuleValidator.validate(
          type: RuleType.domainSuffix,
          pattern: 'new.com',
          existingRules: rules,
          ignoreRuleId: 'off',
          willBeEnabled: false,
        ),
        isNull,
      );
      expect(
        SplitRuleValidator.validate(
          type: RuleType.domainSuffix,
          pattern: 'new.com',
          existingRules: rules,
          ignoreRuleId: 'off',
        ),
        SplitTunnelError.limitReached,
      );
      final edit = SplitRuleEdits.update(
        rules,
        'off',
        type: RuleType.domainSuffix,
        pattern: 'new.com',
        action: RuleAction.direct,
      );
      expect(edit.error, isNull);
    });

    test('дубликаты процессов и IP не зависят от порядка и регистра', () {
      final rules = [
        _rule('p', type: RuleType.process, pattern: 'Steam.exe, helper.exe'),
        _rule('ip', type: RuleType.ipCidr, pattern: 'FE80::1, 10.0.0.0/8'),
      ];
      expect(
        SplitRuleValidator.validate(
          type: RuleType.process,
          pattern: 'HELPER.exe, steam.exe',
          existingRules: rules,
        ),
        SplitTunnelError.duplicate,
      );
      expect(
        SplitRuleValidator.validate(
          type: RuleType.ipCidr,
          pattern: '10.0.0.0/8 fe80::1',
          existingRules: rules,
        ),
        SplitTunnelError.duplicate,
      );
    });

    test('Go RE2: lookaround запрещён, (?i) и scoped flags проверяются', () {
      expect(
        SplitRuleValidator.validate(
          type: RuleType.domainRegex,
          pattern: r'^(?!ads\.).*',
          existingRules: const [],
        ),
        SplitTunnelError.invalidRegex,
      );
      expect(
        SplitRuleValidator.validate(
          type: RuleType.process,
          pattern: 'steam.exe',
          existingRules: const [],
          pathRegex: r'(?i)^C:\\Program Files\\Steam\\',
        ),
        isNull,
      );
      expect(SplitRuleValidator.isValidPathRegex(r'(?i:^C:\\Apps\\)'), isTrue);
      expect(
        SplitRuleValidator.isValidPathRegex(r'^C:\\Apps\\(?=bad)'),
        isFalse,
      );
      expect(
        SplitRuleValidator.isValidPathRegex(r'^C:\\Apps\\\(\?i\)'),
        isTrue,
      );
    });

    test('CIDR с плюсом отклоняется, IPv6 нормализуется', () {
      expect(
        SplitRuleValidator.validate(
          type: RuleType.ipCidr,
          pattern: '10.0.0.0/+24',
          existingRules: const [],
        ),
        SplitTunnelError.invalidCidr,
      );
      expect(
        SplitRuleValidator.normalizePattern(RuleType.ipCidr, 'FE80::1'),
        'fe80::1',
      );
    });
  });

  group('Хранилище и правки', () {
    test('битые типы полей правила не роняют загрузку остальных', () async {
      final storage = TestStorage();
      await storage.write(
        key: SplitTunnelConstants.storageKey,
        value: '[{"id":5,"type":1,"pattern":42},'
            '{"id":"ok","type":"domain_suffix","pattern":"vk.com"},'
            '{"id":"badregex","type":"domain_regex","pattern":"[x"},'
            '{"id":"badpath","type":"process","pattern":"steam.exe",'
            '"path_regex":"(?=x)"}]',
      );
      final controller = SplitTunnelController(storage: storage);
      await controller.initialize();
      addTearDown(controller.dispose);
      expect(controller.rules.map((r) => r.id), ['ok', 'badpath']);
      expect(controller.rules.last.pathRegex, isNull);
    });

    test('одно битое поле конфига не сбрасывает остальные настройки', () async {
      final storage = TestStorage();
      await storage.write(
        key: SplitTunnelConstants.configStorageKey,
        value: '{"mode":"selective","region":123,"bypass_local":false,'
            '"custom_rule_sets":[{"id":1},{"id":"c1","url":'
            '"https://example.com/a.srs","enabled":"yes"}]}',
      );
      final controller = SplitTunnelController(storage: storage);
      await controller.initialize();
      addTearDown(controller.dispose);
      expect(controller.mode, RoutingMode.selective);
      expect(controller.regionCode, 'GLOBAL');
      expect(controller.bypassLocalNetwork, isFalse);
      expect(controller.customRuleSets.single.id, 'c1');
      expect(controller.customRuleSets.single.enabled, isTrue);
    });

    test('небезопасные и дублирующиеся .srs-ссылки из хранилища отбрасываются',
        () async {
      final storage = TestStorage();
      await storage.write(
        key: SplitTunnelConstants.configStorageKey,
        value: '{"mode":"smart","custom_rule_sets":['
            '{"id":"ok","url":"https://cdn.example/a.srs","action":"proxy"},'
            '{"id":"http","url":"http://cdn.example/b.srs"},'
            '{"id":"creds","url":"https://user:pass@cdn.example/c.srs"},'
            '{"id":"space","url":"https://cdn.example/with space.srs"},'
            '{"id":"port","url":"https://cdn.example:bad/d.srs"},'
            '{"id":"dup","url":"https://cdn.example/a.srs#frag"},'
            '{"id":"ok2","url":"https://cdn.example/b.srs#frag","enabled":false}'
            ']}',
      );
      final controller = SplitTunnelController(storage: storage);
      await controller.initialize();
      addTearDown(controller.dispose);

      expect(controller.customRuleSets.map((c) => c.id), ['ok', 'ok2']);
      expect(
        controller.customRuleSets.last.url,
        'https://cdn.example/b.srs',
      );
      expect(controller.customRuleSets.last.enabled, isFalse);
    });

    test('no-op правки и лимит включения', () async {
      final controller = SplitTunnelController(storage: TestStorage());
      await controller.initialize();
      addTearDown(controller.dispose);
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'vk.com',
        action: RuleAction.direct,
      );
      final id = controller.rules.single.id;
      expect(
        SplitRuleEdits.remove(controller.rules, 'nope').isUnchanged,
        isTrue,
      );
      await controller.setRuleEnabled(id, true);
      await controller.removeRule('nope');
      expect(controller.rules, hasLength(1));

      final full = List.generate(
        SplitTunnelConstants.maxInlineRules,
        (i) => _rule('r$i', pattern: 'd$i.com'),
      );
      final off = _rule('off', enabled: false);
      final edit = SplitRuleEdits.setEnabled([...full, off], 'off', true);
      expect(edit.error, SplitTunnelError.limitReached);
    });

    test('смена типа убирает маску, чужие процессы не склеиваются', () {
      final created = SplitRuleEdits.setDesktopAppRule(
        const [],
        processNames: const ['steam.exe', 'steamwebhelper.exe'],
        action: RuleAction.direct,
        pathRegex: r'(?i)^C:\\Steam\\',
      );
      final converted = SplitRuleEdits.update(
        created.rules!,
        created.rules!.single.id,
        type: RuleType.domainSuffix,
        pattern: 'steam.example',
        action: RuleAction.direct,
      );
      expect(converted.rules!.single.pathRegex, isNull);

      final separate = SplitRuleEdits.setDesktopAppRule(
        created.rules!,
        processNames: const ['game.exe'],
        action: RuleAction.proxy,
        pathRegex: r'(?i)^C:\\Steam\\',
      );
      expect(separate.rules, hasLength(2));

      final longNames = [
        'steam.exe',
        ...List.generate(20, (i) => 'very-long-helper-${i * 123456789}.exe'),
      ];
      // В перечне цели оба процесса Steam: лимиты длины/числа имён не должны
      // вытеснить steamwebhelper.exe, а не перечисленные чужие не склеиваются.
      final merged = SplitRuleEdits.setDesktopAppRule(
        created.rules!,
        processNames: [
          'steam.exe',
          'steamwebhelper.exe',
          ...longNames.skip(1),
        ],
        action: RuleAction.direct,
      );
      expect(merged.rules!.single.pattern, startsWith('steam.exe'));
      expect(merged.rules!.single.pattern, contains('steamwebhelper.exe'));
    });
  });
}
