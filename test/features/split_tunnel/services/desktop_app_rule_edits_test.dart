/// Правки правил программ компьютера: создание, обновление маски папки,
/// объединение связанных процессов, удаление и валидация.
library;

import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/models/split_tunnel_error.dart';
import 'package:fetu/features/split_tunnel/services/split_rule_edits.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  const steamPath = r'(?i)^C:\\Program Files (x86)\\Steam\\';

  group('SplitRuleEdits.setDesktopAppRule', () {
    test('создаёт правило процесса с маской папки', () {
      final edit = SplitRuleEdits.setDesktopAppRule(
        const <SplitRule>[],
        processNames: const ['steam.exe', 'steamwebhelper.exe'],
        action: RuleAction.direct,
        pathRegex: steamPath,
      );

      final rule = edit.rules!.single;
      expect(rule.type, RuleType.process);
      expect(rule.pattern, 'steam.exe, steamwebhelper.exe');
      expect(rule.pathRegex, steamPath);
      expect(rule.action, RuleAction.direct);
      expect(rule.id, 'user:process:steam.exe');
    });

    test('смена действия сохраняет маску, если pathRegex не передан', () {
      final created = SplitRuleEdits.setDesktopAppRule(
        const <SplitRule>[],
        processNames: const ['steam.exe'],
        action: RuleAction.direct,
        pathRegex: steamPath,
      );
      final updated = SplitRuleEdits.setDesktopAppRule(
        created.rules!,
        processNames: const ['steam.exe'],
        action: RuleAction.block,
      );

      final rule = updated.rules!.single;
      expect(rule.action, RuleAction.block);
      expect(rule.pathRegex, steamPath);
    });

    test('пустая строка в pathRegex убирает маску папки', () {
      final created = SplitRuleEdits.setDesktopAppRule(
        const <SplitRule>[],
        processNames: const ['steam.exe'],
        action: RuleAction.direct,
        pathRegex: steamPath,
      );
      final updated = SplitRuleEdits.setDesktopAppRule(
        created.rules!,
        processNames: const ['steam.exe'],
        action: RuleAction.direct,
        pathRegex: '',
      );

      expect(updated.rules!.single.pathRegex, isNull);
    });

    test(
        'пересечение процессов обновляет существующее правило и дополняет имена',
        () {
      final created = SplitRuleEdits.setDesktopAppRule(
        const <SplitRule>[],
        processNames: const ['steam.exe'],
        action: RuleAction.direct,
      );
      final updated = SplitRuleEdits.setDesktopAppRule(
        created.rules!,
        processNames: const ['steam.exe', 'gameoverlayui.exe'],
        action: RuleAction.direct,
      );

      expect(updated.rules, hasLength(1));
      expect(
        updated.rules!.single.pattern,
        'steam.exe, gameoverlayui.exe',
      );
    });

    test('повтор с теми же данными ничего не меняет', () {
      final created = SplitRuleEdits.setDesktopAppRule(
        const <SplitRule>[],
        processNames: const ['steam.exe'],
        action: RuleAction.direct,
        pathRegex: steamPath,
      );
      final again = SplitRuleEdits.setDesktopAppRule(
        created.rules!,
        processNames: const ['steam.exe'],
        action: RuleAction.direct,
        pathRegex: steamPath,
      );

      expect(again.isUnchanged, isTrue);
    });

    test('action == null удаляет правило', () {
      final created = SplitRuleEdits.setDesktopAppRule(
        const <SplitRule>[],
        processNames: const ['steam.exe'],
        action: RuleAction.direct,
        pathRegex: steamPath,
      );
      final removed = SplitRuleEdits.setDesktopAppRule(
        created.rules!,
        processNames: const ['steam.exe'],
        action: null,
      );

      expect(removed.rules, isEmpty);
    });

    test('отклоняет некорректное имя процесса и маску папки', () {
      final badName = SplitRuleEdits.setDesktopAppRule(
        const <SplitRule>[],
        processNames: const ['bad/name.exe'],
        action: RuleAction.direct,
      );
      expect(badName.error, SplitTunnelError.invalidProcess);

      final badPath = SplitRuleEdits.setDesktopAppRule(
        const <SplitRule>[],
        processNames: const ['steam.exe'],
        action: RuleAction.direct,
        pathRegex: r'(?=lookahead)',
      );
      expect(badPath.error, SplitTunnelError.invalidPathPattern);

      final badBackref = SplitRuleEdits.setDesktopAppRule(
        const <SplitRule>[],
        processNames: const ['steam.exe'],
        action: RuleAction.direct,
        pathRegex: r'^(C:\\Steam)\1$',
      );
      expect(badBackref.error, SplitTunnelError.invalidPathPattern);
    });
  });

  group('SplitTunnelController desktop app rules', () {
    test('правило программы не попадает в сайты и переживает перезагрузку',
        () async {
      final storage = TestStorage();
      final split = SplitTunnelController(storage: storage);
      await split.initialize();
      addTearDown(split.dispose);

      final ok = await split.setDesktopAppRule(
        processNames: const ['steam.exe', 'steamwebhelper.exe'],
        action: RuleAction.direct,
        pathRegex: steamPath,
      );
      expect(ok, isTrue);
      expect(split.appRules, hasLength(1));
      expect(split.siteRules, isEmpty);
      expect(
        split.actionForDesktopApp(const ['steamwebhelper.exe']),
        RuleAction.direct,
      );
      expect(
        split.desktopAppRuleFor(const ['steam.exe'])?.pathRegex,
        steamPath,
      );

      final restored = SplitTunnelController(storage: storage);
      await restored.initialize();
      addTearDown(restored.dispose);
      expect(restored.appRules, hasLength(1));
      expect(
        restored.desktopAppRuleFor(const ['steam.exe'])?.pathRegex,
        steamPath,
      );

      expect(
        await restored.setDesktopAppRule(
          processNames: const ['steam.exe'],
          action: null,
        ),
        isTrue,
      );
      expect(restored.appRules, isEmpty);
    });

    test('количество имён процессов ограничено константой', () {
      final names = List.generate(
        SplitTunnelConstants.maxProcessNamesPerApp + 5,
        (i) => 'proc$i.exe',
      );
      final edit = SplitRuleEdits.setDesktopAppRule(
        const <SplitRule>[],
        processNames: names,
        action: RuleAction.direct,
      );
      expect(
        SplitRule.splitProcessNames(edit.rules!.single.pattern),
        hasLength(SplitTunnelConstants.maxProcessNamesPerApp),
      );
    });
  });
}
