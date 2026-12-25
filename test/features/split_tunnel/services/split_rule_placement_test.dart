import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/route_check_result.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/services/route_checker.dart';
import 'package:fetu/features/split_tunnel/services/split_rule_edits.dart';
import 'package:fetu/features/split_tunnel/services/split_rule_placement.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  group('SplitRulePlacement — специфичность без затенения', () {
    test(
        'дочерний суффикс обходит родительский независимо от порядка добавления',
        () async {
      final controller = SplitTunnelController(storage: TestStorage());
      addTearDown(controller.dispose);

      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'example.com',
        action: RuleAction.direct,
      );
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'music.example.com',
        action: RuleAction.proxy,
      );

      expect(
        controller.rules.map((r) => r.pattern).toList(),
        ['music.example.com', 'example.com'],
      );
      expect(
        controller.checkRoute('music.example.com')!.action,
        RuleAction.proxy,
      );
      expect(controller.checkRoute('example.com')!.action, RuleAction.direct);
    });

    test('точный домен встаёт раньше суффикса с тем же именем', () async {
      final controller = SplitTunnelController(storage: TestStorage());
      addTearDown(controller.dispose);

      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'example.com',
        action: RuleAction.direct,
      );
      await controller.addRule(
        type: RuleType.domain,
        pattern: 'example.com',
        action: RuleAction.block,
      );

      expect(controller.rules.first.type, RuleType.domain);
      expect(controller.checkRoute('example.com')!.action, RuleAction.block);
      expect(
        controller.checkRoute('m.example.com')!.action,
        RuleAction.direct,
      );
    });

    test('исключение обходит более широкое ключевое слово', () async {
      final controller = SplitTunnelController(storage: TestStorage());
      addTearDown(controller.dispose);

      await controller.addRule(
        type: RuleType.domainKeyword,
        pattern: 'yandex',
        action: RuleAction.block,
      );
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'music.yandex.ru',
        action: RuleAction.proxy,
      );

      expect(controller.rules.first.pattern, 'music.yandex.ru');
      expect(
        controller.checkRoute('music.yandex.ru')!.action,
        RuleAction.proxy,
      );
      expect(controller.checkRoute('yandex.ru')!.action, RuleAction.block);
    });

    test('обновление паттерна переставляет правило перед родителем', () async {
      final controller = SplitTunnelController(storage: TestStorage());
      addTearDown(controller.dispose);

      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'example.com',
        action: RuleAction.direct,
      );
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'other.org',
        action: RuleAction.proxy,
      );
      final unrelated =
          controller.rules.firstWhere((r) => r.pattern == 'other.org');

      await controller.updateRule(
        unrelated.id,
        type: RuleType.domainSuffix,
        pattern: 'api.example.com',
        action: RuleAction.proxy,
      );

      expect(controller.rules.first.pattern, 'api.example.com');
      expect(
        controller.checkRoute('api.example.com')!.action,
        RuleAction.proxy,
      );
      expect(controller.checkRoute('example.com')!.action, RuleAction.direct);
    });

    test('правила провайдера с родителем и дочерним не затирают друг друга',
        () async {
      final controller = SplitTunnelController(storage: TestStorage());
      addTearDown(controller.dispose);

      await controller.applyProviderRules(const [
        SplitRule(
          id: 'provider:parent',
          type: RuleType.domainSuffix,
          pattern: 'provider.example',
          action: RuleAction.direct,
        ),
        SplitRule(
          id: 'provider:child',
          type: RuleType.domainSuffix,
          pattern: 'api.provider.example',
          action: RuleAction.proxy,
        ),
      ]);

      expect(controller.rules.first.pattern, 'api.provider.example');
      expect(
        controller.checkRoute('api.provider.example')!.action,
        RuleAction.proxy,
      );
      expect(
        controller.checkRoute('cdn.provider.example')!.action,
        RuleAction.direct,
      );
    });

    test('CIDR-правила: более узкая подсеть встаёт перед широкой', () async {
      final controller = SplitTunnelController(storage: TestStorage());
      addTearDown(controller.dispose);

      await controller.addQuickSite('10.0.0.0/8', RuleAction.direct);
      await controller.addQuickSite('10.20.0.0/16', RuleAction.proxy);

      expect(controller.rules.first.pattern, '10.20.0.0/16');
      expect(
        controller.checkRoute('10.20.1.5')!.action,
        RuleAction.proxy,
      );
      expect(
        controller.checkRoute('10.30.1.5')!.action,
        RuleAction.direct,
      );
    });

    test('импорт правила с тем же CIDR не перекрывает личное правило',
        () async {
      final controller = SplitTunnelController(storage: TestStorage());
      addTearDown(controller.dispose);

      await controller.addQuickSite('8.8.8.8/32', RuleAction.proxy);
      await controller.applyProviderRules(const [
        SplitRule(
          id: 'provider:same-cidr',
          type: RuleType.ipCidr,
          pattern: '8.8.8.8/32',
          action: RuleAction.direct,
        ),
      ]);

      expect(controller.rules.first.id.startsWith('user:'), isTrue);
      expect(controller.checkRoute('8.8.8.8')!.action, RuleAction.proxy);
    });

    test('quick site выносит CIDR из многозначного правила в отдельное',
        () async {
      final controller = SplitTunnelController(storage: TestStorage());
      addTearDown(controller.dispose);

      await controller.addRule(
        type: RuleType.ipCidr,
        pattern: '10.0.0.0/8, 8.8.8.8/32',
        action: RuleAction.proxy,
      );
      await controller.addQuickSite('8.8.8.8/32', RuleAction.direct);

      expect(controller.checkRoute('8.8.8.8')!.action, RuleAction.direct);
      expect(controller.checkRoute('10.1.2.3')!.action, RuleAction.proxy);
      expect(
        controller.rules.any(
          (r) => r.pattern == '10.0.0.0/8' && r.action == RuleAction.proxy,
        ),
        isTrue,
      );
    });

    test(
        'замена правила более широким суффиксом не затеняет узкое правило ниже',
        () async {
      final controller = SplitTunnelController(storage: TestStorage());
      addTearDown(controller.dispose);

      await controller.addRule(
        type: RuleType.domain,
        pattern: 'old.example.com',
        action: RuleAction.direct,
      );
      await controller.addRule(
        type: RuleType.domain,
        pattern: 'app.example.com',
        action: RuleAction.block,
      );
      final oldId =
          controller.rules.firstWhere((r) => r.pattern == 'old.example.com').id;

      await controller.updateRule(
        oldId,
        type: RuleType.domainSuffix,
        pattern: 'example.com',
        action: RuleAction.proxy,
      );

      expect(
        controller.rules.map((r) => r.pattern).toList(),
        ['app.example.com', 'example.com'],
      );
      expect(
        controller.checkRoute('app.example.com')!.action,
        RuleAction.block,
      );
      expect(
        controller.checkRoute('other.example.com')!.action,
        RuleAction.proxy,
      );
    });

    test('обновление regex-правила сохраняет его приоритет в списке', () async {
      final controller = SplitTunnelController(storage: TestStorage());
      addTearDown(controller.dispose);

      await controller.addRule(
        type: RuleType.domainRegex,
        pattern: r'^ads\.',
        action: RuleAction.block,
      );
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'example.com',
        action: RuleAction.direct,
      );
      final regexId = controller.rules.first.id;

      await controller.updateRule(
        regexId,
        type: RuleType.domainRegex,
        pattern: r'^ads\d*\.',
        action: RuleAction.block,
      );

      expect(controller.rules.first.id, regexId);
      expect(
        controller.checkRoute('ads1.example.com')!.action,
        RuleAction.block,
      );
    });

    test('непересекающиеся правила сохраняют исходный порядок', () {
      const a = SplitRule(
        id: 'a',
        type: RuleType.domainSuffix,
        pattern: 'a.example',
        action: RuleAction.proxy,
      );
      const b = SplitRule(
        id: 'b',
        type: RuleType.domainSuffix,
        pattern: 'b.example',
        action: RuleAction.direct,
      );
      final result = SplitRulePlacement.insert([a], b);
      expect(result.map((r) => r.id), ['a', 'b']);
    });

    test('SplitRuleEdits.addQuickSite принимает IP и CIDR', () async {
      final controller = SplitTunnelController(storage: TestStorage());
      addTearDown(controller.dispose);

      final ipOk = await controller.addQuickSite(
        'http://192.168.10.5:8080/status',
        RuleAction.proxy,
      );
      final cidrOk = await controller.addQuickSite(
        '10.20.0.0/16',
        RuleAction.direct,
      );
      expect(ipOk, isTrue);
      expect(cidrOk, isTrue);
      expect(
        controller.rules.map((r) => '${r.type.name}:${r.pattern}'),
        containsAll(['ipCidr:192.168.10.5', 'ipCidr:10.20.0.0/16']),
      );

      final check = controller.checkRoute('192.168.10.5')!;
      expect(check.action, RuleAction.proxy);
      expect(check.source, RouteMatchSource.userRule);
      expect(
        controller.checkRoute('10.20.1.9')!.action,
        RuleAction.direct,
      );

      // Повторное назначение действия обновляет существующее правило.
      await controller.addQuickSite('192.168.10.5', RuleAction.block);
      expect(
        controller.rules.where((r) => r.pattern == '192.168.10.5'),
        hasLength(1),
      );
      expect(
        controller.checkRoute('192.168.10.5')!.action,
        RuleAction.block,
      );
      expect(
        SplitRuleEdits.addQuickSite(
          controller.rules,
          'not a domain or ip',
          RuleAction.proxy,
        ).error,
        isNotNull,
      );
    });

    test('RouteChecker учитывает bypass-домена подписки и локальную сеть',
        () async {
      final controller = SplitTunnelController(
        storage: TestStorage(),
        bypassDomainsProvider: () => const ['updates.provider.example'],
      );
      addTearDown(controller.dispose);

      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'updates.provider.example',
        action: RuleAction.block,
      );
      final bypass = controller.checkRoute(
        'https://updates.provider.example/fetu.json',
      )!;
      expect(bypass.action, RuleAction.direct);
      expect(bypass.source, RouteMatchSource.bypass);

      final lan = controller.checkRoute('192.168.1.10')!;
      expect(lan.action, RuleAction.direct);
      expect(lan.source, RouteMatchSource.bypass);

      await controller.setBypassLocalNetwork(false);
      final lanDefault = controller.checkRoute('192.168.1.10')!;
      expect(lanDefault.action, RuleAction.proxy);
      expect(lanDefault.source, RouteMatchSource.defaultMode);

      // Пользовательское IP-правило имеет приоритет над автообходом LAN.
      await controller.addQuickSite('192.168.1.10', RuleAction.proxy);
      await controller.setBypassLocalNetwork(true);
      final userIp = controller.checkRoute('192.168.1.10')!;
      expect(userIp.action, RuleAction.proxy);
      expect(userIp.source, RouteMatchSource.userRule);
    });

    test('RouteChecker отсекает пакетные правила при исчерпанном бюджете', () {
      final userRules = [
        for (var i = 0; i < 500; i++)
          SplitRule(
            id: 'u$i',
            type: RuleType.domainSuffix,
            pattern: 'domain$i.example',
            action: RuleAction.direct,
          ),
      ];
      const packs = [
        RoutingPack(
          id: 'block-pack',
          action: RuleAction.block,
          category: RoutingPackCategory.privacyBlock,
          source: RoutingPackSource.catalog,
          enabledByDefault: true,
          inlineRules: [
            SplitRule(
              id: 'ads',
              type: RuleType.domainSuffix,
              pattern: 'ads.example',
              action: RuleAction.block,
            ),
          ],
        ),
      ];

      final full = RouteChecker.check(
        rawInput: 'ads.example',
        mode: RoutingMode.smart,
        userRules: userRules,
        activePacks: packs,
      )!;
      expect(full.action, RuleAction.proxy);
      expect(full.source, RouteMatchSource.defaultMode);

      final partial = RouteChecker.check(
        rawInput: 'ads.example',
        mode: RoutingMode.smart,
        userRules: userRules.sublist(0, 499),
        activePacks: packs,
      )!;
      expect(partial.action, RuleAction.block);
      expect(partial.source, RouteMatchSource.packRule);
    });

    test('RouteChecker: IP-пакет block важнее direct, IPv6 и CIDR корректны',
        () {
      const packs = [
        RoutingPack(
          id: 'direct-pack',
          action: RuleAction.direct,
          category: RoutingPackCategory.regionalDirect,
          source: RoutingPackSource.catalog,
          enabledByDefault: true,
          inlineRules: [
            SplitRule(
              id: 'v6-direct',
              type: RuleType.ipCidr,
              pattern: '2001:db8::/32',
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
              id: 'v6-block',
              type: RuleType.ipCidr,
              pattern: '2001:db8:dead::/48',
              action: RuleAction.block,
            ),
          ],
        ),
      ];
      final result = RouteChecker.check(
        rawInput: 'https://[2001:db8:dead::1]:443/path',
        mode: RoutingMode.smart,
        userRules: const [],
        activePacks: packs,
      )!;
      expect(result.domain, '2001:db8:dead::1');
      expect(result.action, RuleAction.block);
      expect(result.source, RouteMatchSource.packRule);
      expect(
        RouteChecker.check(
          rawInput: '2001:db8:1::1',
          mode: RoutingMode.smart,
          userRules: const [],
          activePacks: packs,
        )!
            .action,
        RuleAction.direct,
      );
      expect(
        RouteChecker.check(
          rawInput: '10.0.0.0/8',
          mode: RoutingMode.smart,
          userRules: const [],
          activePacks: const [],
        ),
        isNull,
      );
      expect(
        RouteChecker.check(
          rawInput: '10.0.0.1',
          mode: RoutingMode.smart,
          userRules: const [],
          activePacks: const [],
        )!
            .action,
        RuleAction.proxy,
      );
    });

    test('RouteChecker отклоняет multicast раньше пользовательских правил', () {
      const userRules = [
        SplitRule(
          id: 'multicast-direct',
          type: RuleType.ipCidr,
          pattern: '224.0.0.0/4, ff00::/8',
          action: RuleAction.direct,
        ),
      ];
      final v4 = RouteChecker.check(
        rawInput: '224.0.0.251',
        mode: RoutingMode.smart,
        userRules: userRules,
        activePacks: const [],
      )!;
      expect(v4.action, RuleAction.block);
      expect(v4.source, RouteMatchSource.system);

      final v6 = RouteChecker.check(
        rawInput: 'ff02::1',
        mode: RoutingMode.smart,
        userRules: userRules,
        activePacks: const [],
      )!;
      expect(v6.action, RuleAction.block);
      expect(v6.source, RouteMatchSource.system);
    });
  });
}
