/// Разрешение закреплённых выходов по реальным подпискам (DI-слой, без UI).
library;

import 'package:fetu/core/di/pinned_exit_resolver.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/subscription_fixtures.dart';
import '../../helpers/test_storage.dart';

const _olcrtcKey =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

Map<String, dynamic> _moduleOnlyNode(String id) => {
      'id': id,
      'name': 'Module $id',
      'country': 'DE',
      'protocols': [
        {
          'type': 'olcrtc',
          'port': 0,
          'priority': 1,
          'provider': 'jitsi',
          'room_id': 'room',
          'key': _olcrtcKey,
        },
      ],
    };

void main() {
  late TestStorage storage;
  var tick = 0;

  SubscriptionController make([String? key]) => SubscriptionController(
        storage: storage,
        fetcher: (url) async => asJson(
          url.contains('b.example')
              ? minimalSubscription(nodes: [validNode(id: 'b-1')])
              : minimalSubscription(nodes: [validNode(id: 'a-1')]),
        ),
        storageKey: key ?? 'subscription.active.v1',
      );

  Future<ProvidersController> twoProviders({
    List<Map<String, dynamic>>? extraNodes,
  }) async {
    final providers = ProvidersController(
      primary: make(),
      storage: storage,
      createExtra: (key) => SubscriptionController(
        storage: storage,
        fetcher: (url) async => asJson(
          minimalSubscription(nodes: extraNodes ?? [validNode(id: 'b-1')]),
        ),
        storageKey: key,
      ),
      clock: () => DateTime.fromMicrosecondsSinceEpoch(++tick),
    );
    await providers.addFromUrl('https://a.example/sub');
    await providers.addFromUrl('https://b.example/sub');
    return providers;
  }

  setUp(() {
    storage = TestStorage();
    tick = 0;
  });

  test('находит узлы из всех подписок и строит поддерживаемые выходы',
      () async {
    final providers = await twoProviders();
    addTearDown(providers.dispose);
    final resolver = PinnedExitResolver(providers: () => providers.all);

    final exits = resolver.resolveExits(['a-1', 'b-1']);
    expect(exits.map((e) => e.serverId), containsAll(['a-1', 'b-1']));
    expect(exits.every((e) => !e.node.isModuleTransport), isTrue);

    final options = resolver.optionsForUi();
    expect(options.map((o) => o.id), containsAll(['a-1', 'b-1']));
    final optionA = options.firstWhere((o) => o.id == 'a-1');
    expect(optionA.selectable, isTrue);
    expect(optionA.name, contains('Netherlands'));
  });

  test('исчезнувший id не становится выходом', () async {
    final providers = await twoProviders();
    addTearDown(providers.dispose);
    final resolver = PinnedExitResolver(providers: () => providers.all);
    expect(resolver.resolveExits(['gone-node']), isEmpty);
    expect(resolver.availableIds(_rules('gone-node')), isEmpty);
  });

  test('модульный узел недоступен для закрепления', () async {
    final providers = await twoProviders(
      extraNodes: [_moduleOnlyNode('module-only')],
    );
    addTearDown(providers.dispose);
    final resolver = PinnedExitResolver(providers: () => providers.all);
    expect(resolver.resolveExits(['module-only']), isEmpty);
    final option =
        resolver.optionsForUi().firstWhere((o) => o.id == 'module-only');
    expect(option.selectable, isFalse);
    expect(option.unavailableReason, isNotNull);
  });

  test('смешанный узел (модуль + обычный протокол) даёт обычный выход',
      () async {
    final providers = await twoProviders(
      extraNodes: [
        {
          ..._moduleOnlyNode('mixed-node'),
          'domains': [
            {'address': 'mixed.example.com', 'priority': 1},
          ],
          'protocols': [
            ...(_moduleOnlyNode('mixed-node')['protocols'] as List),
            {
              'type': 'anytls',
              'port': 443,
              'priority': 2,
              'password': 'pw',
            },
          ],
        },
      ],
    );
    addTearDown(providers.dispose);
    final resolver = PinnedExitResolver(providers: () => providers.all);
    final exits = resolver.resolveExits(['mixed-node']);
    expect(exits, hasLength(1));
    expect(exits.single.node.isModuleTransport, isFalse);
    final option =
        resolver.optionsForUi().firstWhere((o) => o.id == 'mixed-node');
    expect(option.selectable, isTrue);
  });

  test('только включённые правила server задают требуемые выходы', () {
    final ids = PinnedExitResolver.pinnedIdsFromRules([
      const SplitRule(
        id: 'a',
        type: RuleType.app,
        pattern: 'com.a',
        action: RuleAction.server,
        exitServerId: 'node-a',
      ),
      const SplitRule(
        id: 'b',
        type: RuleType.app,
        pattern: 'com.b',
        action: RuleAction.server,
        enabled: false,
        exitServerId: 'node-b',
      ),
      const SplitRule(
        id: 'c',
        type: RuleType.domain,
        pattern: 'example.com',
        action: RuleAction.server,
        exitServerId: 'node-c',
      ),
      const SplitRule(
        id: 'd',
        type: RuleType.process,
        pattern: 'game.exe',
        action: RuleAction.server,
        exitServerId: 'node-d',
      ),
    ]).toList();
    expect(ids, ['node-a', 'node-d']);
  });
}

List<SplitRule> _rules(String id) => [
      SplitRule(
        id: 'r',
        type: RuleType.app,
        pattern: 'com.example.app',
        action: RuleAction.server,
        exitServerId: id,
      ),
    ];
