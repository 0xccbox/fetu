/// Закреплённый сервер для приложения/программы: модель, движок правил и
/// генератор конфига (outbound, DNS, порядок, отказ «недоступен → reject»).
library;

import 'dart:convert';

import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/models/pinned_exit.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/connection/services/singbox_routing_builder.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/services/rule_engine.dart';
import 'package:fetu/features/split_tunnel/services/split_tunnel_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

const _main = ServerNode(
  id: 'main-node',
  name: 'Main NL',
  countryCode: 'NL',
  address: '198.51.100.10',
  protocol: ProtocolType.shadowsocks,
  config: {
    'server_port': 8388,
    'method': '2022-blake3-aes-256-gcm',
    'password': 'pw',
  },
);

const _pinnedNode = ServerNode(
  id: 'pinned-node',
  name: 'Pinned US',
  countryCode: 'US',
  address: '203.0.113.20',
  protocol: ProtocolType.shadowsocks,
  config: {
    'server_port': 8388,
    'method': '2022-blake3-aes-256-gcm',
    'password': 'pw',
  },
);

const _pinned = PinnedExit(serverId: 'pinned-node', node: _pinnedNode);

Map<String, dynamic> _decode(String raw) =>
    jsonDecode(raw) as Map<String, dynamic>;

bool _hasPackage(Map<String, dynamic> rule, String name) {
  final raw = rule['package_name'];
  return raw is List && raw.contains(name);
}

List<Map<String, dynamic>> _routeRules(Map<String, dynamic> config) =>
    ((config['route'] as Map<String, dynamic>)['rules'] as List)
        .cast<Map<String, dynamic>>();

List<Map<String, dynamic>> _dnsRules(Map<String, dynamic> config) =>
    (((config['dns'] as Map<String, dynamic>)['rules']) as List? ?? const [])
        .cast<Map<String, dynamic>>();

List<Map<String, dynamic>> _outbounds(Map<String, dynamic> config) =>
    (config['outbounds'] as List).cast<Map<String, dynamic>>();

void main() {
  setUp(() {
    SingBoxRoutingBuilder.isAndroidOverrideForTesting = true;
  });

  tearDown(() {
    SingBoxRoutingBuilder.isAndroidOverrideForTesting = null;
  });

  group('PinnedExit и модель правила', () {
    test('тег детерминирован и различает опасные id', () {
      final a = ExitOutboundTags.forServerId('node/1');
      final b = ExitOutboundTags.forServerId('node_1');
      expect(a, ExitOutboundTags.forServerId('node/1'));
      expect(a, isNot(b));
      expect(a, startsWith('srv_'));
      expect(ExitOutboundTags.dnsForServerId('x'), startsWith('dns_srv_'));
    });

    test('server без id читается как proxy, чужие действия теряют id', () {
      const serverRule = SplitRule(
        id: 'r1',
        type: RuleType.app,
        pattern: 'com.example.app',
        action: RuleAction.server,
        exitServerId: 'pinned-node',
      );
      final restored = SplitRule.fromJson(serverRule.toJson());
      expect(restored.action, RuleAction.server);
      expect(restored.exitServerId, 'pinned-node');
      expect(serverRule.toJson()['exit_server_id'], 'pinned-node');

      final broken = SplitRule.fromJson(const {
        'id': 'r2',
        'type': 'package_name',
        'pattern': 'com.example.app',
        'action': 'server',
      });
      expect(broken.action, RuleAction.proxy);
      expect(broken.exitServerId, isNull);

      final direct = SplitRule.fromJson(const {
        'id': 'r3',
        'type': 'package_name',
        'pattern': 'com.example.app',
        'action': 'direct',
        'exit_server_id': 'pinned-node',
      });
      expect(direct.action, RuleAction.direct);
      expect(direct.exitServerId, isNull);

      final cleared = serverRule.copyWith(clearExitServerId: true);
      expect(cleared.exitServerId, isNull);
    });

    test('карта тегов: основной id → proxy, закреплённый → srv_', () {
      final tags = PinnedExit.tags(
        mainNodeId: 'main-node',
        exits: [_pinned],
      );
      expect(tags['main-node'], 'proxy');
      expect(tags['pinned-node'], _pinned.tag);
      expect(RuleAction.fromName('server'), RuleAction.server);
    });
  });

  group('RuleEngine — outbound для server', () {
    Map<String, dynamic> only(
      RuleType type,
      String pattern,
      Map<String, String> tags, {
      String? exitId = 'pinned-node',
    }) {
      final json = RuleEngine.buildRouteRules(
        [
          SplitRule(
            id: 'r',
            type: type,
            pattern: pattern,
            action: RuleAction.server,
            exitServerId: exitId,
          ),
        ],
        exitTags: tags,
      );
      return json.single;
    }

    test('Android-пакет получает тег закреплённого выхода', () {
      final rule = only(
        RuleType.app,
        'com.example.bank',
        {'pinned-node': _pinned.tag},
      );
      expect(rule['package_name'], ['com.example.bank']);
      expect(rule['outbound'], _pinned.tag);
      expect(rule.containsKey('action'), isFalse);
    });

    test('процесс с папкой: обе записи идут в один закреплённый выход', () {
      final json = RuleEngine.buildRouteRules(
        const [
          SplitRule(
            id: 'p',
            type: RuleType.process,
            pattern: 'game.exe',
            action: RuleAction.server,
            pathRegex: r'^C:\\Games\\',
            exitServerId: 'pinned-node',
          ),
        ],
        exitTags: {'pinned-node': _pinned.tag},
      );
      expect(json, hasLength(2));
      for (final rule in json) {
        expect(rule['outbound'], _pinned.tag);
      }
      expect(json.first['process_name'], ['game.exe']);
      expect(json.last['process_path_regex'], [r'^C:\\Games\\']);
    });

    test('неизвестный/пустой сервер и сайт → reject, без подмены', () {
      final unknown = only(RuleType.app, 'com.example.app', {});
      expect(unknown['action'], 'reject');
      expect(unknown.containsKey('outbound'), isFalse);

      final noId = only(RuleType.app, 'com.example.app', {}, exitId: null);
      expect(noId['action'], 'reject');

      final site = only(
        RuleType.domainSuffix,
        'example.com',
        {'pinned-node': _pinned.tag},
      );
      expect(site['action'], 'reject');
      expect(site.containsKey('outbound'), isFalse);
    });

    test('основной сервер выбранного id идёт через proxy', () {
      final rule = only(
        RuleType.app,
        'com.example.app',
        {'main-node': 'proxy'},
        exitId: 'main-node',
      );
      expect(rule['outbound'], 'proxy');
    });
  });

  group('Генератор: выходы и правила', () {
    const appRule = SplitRule(
      id: 'app-rule',
      type: RuleType.app,
      pattern: 'com.example.bank',
      action: RuleAction.server,
      exitServerId: 'pinned-node',
    );

    test('конфиг содержит proxy, srv_-outbound и direct без дублей', () {
      final config = _decode(
        SingBoxConfigGenerator.generate(
          _main,
          splitRules: const [appRule],
          pinnedExits: const [_pinned, _pinned],
        ),
      );
      final tags = _outbounds(config).map((o) => o['tag']).toList();
      expect(tags.where((t) => t == 'proxy'), hasLength(1));
      expect(tags.where((t) => t == _pinned.tag), hasLength(1));
      expect(tags, contains('direct'));

      final rule = _routeRules(config)
          .firstWhere((r) => _hasPackage(r, 'com.example.bank'));
      expect(rule['outbound'], _pinned.tag);
    });

    test('правило на тот же сервер, что основной, даёт proxy', () {
      final config = _decode(
        SingBoxConfigGenerator.generate(
          _main,
          splitRules: const [
            SplitRule(
              id: 'same',
              type: RuleType.app,
              pattern: 'com.example.app',
              action: RuleAction.server,
              exitServerId: 'main-node',
            ),
          ],
          pinnedExits: const [
            PinnedExit(serverId: 'main-node', node: _main),
          ],
        ),
      );
      final tags = _outbounds(config).map((o) => o['tag']).toList();
      expect(tags.where((t) => t == 'proxy'), hasLength(1));
      expect(tags.any((t) => t == 'srv_main-node'), isFalse);
      final rule = _routeRules(config)
          .firstWhere((r) => _hasPackage(r, 'com.example.app'));
      expect(rule['outbound'], 'proxy');
    });

    test('неизвестный id в правиле → reject; остальные выходы не строятся', () {
      final config = _decode(
        SingBoxConfigGenerator.generate(
          _main,
          splitRules: const [
            SplitRule(
              id: 'missing',
              type: RuleType.app,
              pattern: 'com.example.app',
              action: RuleAction.server,
              exitServerId: 'gone-node',
            ),
          ],
          pinnedExits: const [_pinned],
        ),
      );
      final rule = _routeRules(config)
          .firstWhere((r) => _hasPackage(r, 'com.example.app'));
      expect(rule['action'], 'reject');
      expect(rule.containsKey('outbound'), isFalse);
    });

    test('DNS: у закреплённого выхода свой сервер с detour на srv_-outbound',
        () {
      final config = _decode(
        SingBoxConfigGenerator.generate(
          _main,
          routing: const RoutingSnapshot(
            splitDnsEnabled: true,
            userRules: [appRule],
            pinnedExits: [_pinned],
          ),
        ),
      );
      final dns = config['dns'] as Map<String, dynamic>;
      final servers = (dns['servers'] as List).cast<Map<String, dynamic>>();
      final pinnedDns = servers.singleWhere(
        (s) => s['tag'] == _pinned.dnsTag,
      );
      expect(pinnedDns['detour'], _pinned.tag);
      expect(pinnedDns['server'], isNot('remote-dns'));

      final dnsRules = _dnsRules(config);
      final forApp = dnsRules.firstWhere(
        (r) => _hasPackage(r, 'com.example.bank'),
      );
      expect(forApp['server'], _pinned.dnsTag);

      // Никакой DNS-сервер не идёт через direct.
      for (final server in servers) {
        expect(server['detour'], isNot('direct'));
      }
    });

    test('DNS при выключенном Split-DNS тоже уходит на закреплённый выход', () {
      final config = _decode(
        SingBoxConfigGenerator.generate(
          _main,
          routing: const RoutingSnapshot(
            splitDnsEnabled: false,
            userRules: [appRule],
            pinnedExits: [_pinned],
          ),
        ),
      );
      final dnsRules = _dnsRules(config);
      final forApp = dnsRules.firstWhere(
        (r) => _hasPackage(r, 'com.example.bank'),
      );
      expect(forApp['server'], _pinned.dnsTag);
      expect(
        _dnsRules(config).any(
          (r) =>
              r['server'] == 'remote-dns' && _hasPackage(r, 'com.example.bank'),
        ),
        isFalse,
      );
    });

    test('недоступный выход не даёт DNS через основной remote-dns', () {
      final config = _decode(
        SingBoxConfigGenerator.generate(
          _main,
          routing: const RoutingSnapshot(
            splitDnsEnabled: true,
            userRules: [appRule],
          ),
        ),
      );
      final dnsRules = _dnsRules(config);
      final forApp = dnsRules.firstWhere(
        (r) => _hasPackage(r, 'com.example.bank'),
      );
      expect(forApp['action'], 'predefined');
      expect(forApp['rcode'], 'NXDOMAIN');
      expect(forApp.containsKey('server'), isFalse);
    });

    test('доменный DoH без IP не строится для закреплённого выхода', () {
      final config = _decode(
        SingBoxConfigGenerator.generate(
          _main,
          routing: const RoutingSnapshot(
            splitDnsEnabled: true,
            userRules: [appRule],
            pinnedExits: [_pinned],
          ),
        ),
      );
      final dns = config['dns'] as Map<String, dynamic>;
      final servers = (dns['servers'] as List).cast<Map<String, dynamic>>();
      expect(servers.any((s) => s['tag'] == _pinned.dnsTag), isTrue);
      // Проверяем, что у DNS-серверов закреплённых выходов нет
      // domain_resolver, который ушёл бы на основной proxy.
      for (final server in servers.where(
        (s) => (s['tag'] as String?) == _pinned.dnsTag,
      )) {
        expect(
          server.containsKey('domain_resolver'),
          isFalse,
          reason: 'доменный DoH не должен разрешаться основным выходом',
        );
      }
    });

    test('строгая изоляция не строит закреплённые выходы и фильтрует правило',
        () {
      final config = _decode(
        SingBoxConfigGenerator.generate(
          _main,
          routing: const RoutingSnapshot(
            strictIsolation: true,
            userRules: [appRule],
            pinnedExits: [_pinned],
          ),
        ),
      );
      final tags = _outbounds(config).map((o) => o['tag']).toList();
      expect(tags, isNot(contains(_pinned.tag)));
      final hasApp =
          _routeRules(config).any((r) => _hasPackage(r, 'com.example.bank'));
      expect(hasApp, isFalse);
      final servers =
          ((config['dns'] as Map<String, dynamic>)['servers'] as List)
              .cast<Map<String, dynamic>>();
      expect(servers.any((s) => s['tag'] == _pinned.dnsTag), isFalse);
    });

    test('правило .srs с действием server не даёт невалидный outbound', () {
      const ref = LocalRuleSetRef(
        tag: 'srs-server',
        path: '/tmp/x.srs',
        action: RuleAction.server,
      );
      final route = SingBoxRoutingBuilder.buildRouteConfig(
        routing: const RoutingSnapshot(
          userRules: [appRule],
          pinnedExits: [_pinned],
        ),
        ruleSets: const [ref],
      );
      final rules = (route['rules'] as List).cast<Map<String, dynamic>>();
      expect(rules.any((r) => r['rule_set'] == 'srs-server'), isFalse);
    });
  });

  group('Контроллер: правило запоминает сервер', () {
    late SplitTunnelController split;
    late TestStorage storage;

    setUp(() async {
      storage = TestStorage();
      split = SplitTunnelController(storage: storage);
      await split.initialize();
      await split.setRoutingMode(RoutingMode.global);
    });

    tearDown(() => split.dispose());

    test('server сохраняется, смена действия очищает привязку', () async {
      await split.setAppRule(
        'com.example.bank',
        RuleAction.server,
        exitServerId: 'pinned-node',
      );
      final rule = split.independentAppRuleFor('com.example.bank');
      expect(rule?.action, RuleAction.server);
      expect(rule?.exitServerId, 'pinned-node');

      await split.setAppRule('com.example.bank', RuleAction.proxy);
      final cleared = split.independentAppRuleFor('com.example.bank');
      expect(cleared?.exitServerId, isNull);
      final raw = await storage.read(
        key: SplitTunnelConstants.storageKey,
      );
      expect(raw, isNotNull);
      expect(raw!.contains('exit_server_id'), isFalse);
    });

    test('правило программы сохраняет сервер и при дроблении общей строки',
        () async {
      await split.setDesktopAppRule(
        processNames: const ['game.exe', 'launcher.exe'],
        action: RuleAction.server,
        exitServerId: 'pinned-node',
      );
      await split.setDesktopAppRule(
        processNames: const ['launcher.exe'],
        action: RuleAction.direct,
      );
      final left = split.desktopAppRuleFor(const ['game.exe']);
      final right = split.desktopAppRuleFor(const ['launcher.exe']);
      expect(left?.action, RuleAction.server);
      expect(left?.exitServerId, 'pinned-node');
      expect(right?.action, RuleAction.direct);
      expect(right?.exitServerId, isNull);
    });

    test('неизвестное действие server без id при чтении → proxy', () async {
      await storage.write(
        key: SplitTunnelConstants.storageKey,
        value: jsonEncode([
          {
            'id': 'com.example.app',
            'type': 'package_name',
            'pattern': 'com.example.app',
            'action': 'server',
            'enabled': true,
            'builtin': false,
          },
        ]),
      );
      final restored = await SplitTunnelStorage(storage).loadRules();
      expect(restored!.first.action, RuleAction.proxy);
      expect(restored.first.exitServerId, isNull);
    });
  });
}
