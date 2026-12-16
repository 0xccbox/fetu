import 'dart:convert';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/settings/models/strict_isolation_settings.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/services/isolation_policy_resolver.dart';
import 'package:fetu/features/split_tunnel/services/regional_pack_catalog.dart';
import 'package:fetu/features/split_tunnel/services/russian_apps_bypass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  const node = ServerNode(
    id: 'test-node',
    name: 'Test Node',
    countryCode: 'US',
    address: '1.2.3.4',
    protocol: ProtocolType.shadowsocks,
    config: {
      'server_port': 8388,
      'method': '2022-blake3-aes-256-gcm',
      'password': 'pw',
    },
  );

  group('RussianAppsBypass', () {
    test('исключает российские приложения только в умном режиме на Android',
        () {
      final smart = RussianAppsBypass.resolve(
        enabled: true,
        mode: RoutingMode.smart,
        isAndroid: true,
        rules: const [],
      );
      expect(
        smart,
        containsAll([
          'ru.oneme.app',
          'ru.sberbankmobile',
          'com.vkontakte.android',
          'ru.yandex.searchplugin',
          'ru.rostel.gosuslugi',
        ]),
      );
      expect(
        RussianAppsBypass.resolve(
          enabled: true,
          mode: RoutingMode.global,
          isAndroid: true,
          rules: const [],
        ),
        isEmpty,
      );
      expect(
        RussianAppsBypass.resolve(
          enabled: false,
          mode: RoutingMode.smart,
          isAndroid: true,
          rules: const [],
        ),
        isEmpty,
      );
      expect(
        RussianAppsBypass.resolve(
          enabled: true,
          mode: RoutingMode.smart,
          isAndroid: false,
          rules: const [],
        ),
        isEmpty,
      );
    });

    test('явное правило «Через VPN» возвращает приложение внутрь туннеля', () {
      final packages = RussianAppsBypass.resolve(
        enabled: true,
        mode: RoutingMode.smart,
        isAndroid: true,
        rules: const [
          SplitRule(
            id: 'user:sber',
            type: RuleType.app,
            pattern: 'ru.sberbankmobile',
            action: RuleAction.proxy,
          ),
        ],
      );
      expect(packages, isNot(contains('ru.sberbankmobile')));
      expect(packages, contains('ru.oneme.app'));
    });

    test('единый тумблер региона RU управляет и сайтами, и приложениями',
        () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final storage = TestStorage();
      final controller = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
      );
      addTearDown(controller.dispose);
      final ruPack = RegionalPackCatalog.regionalPackFor('RU')!;

      expect(controller.isPackEnabled(ruPack), isTrue);
      expect(controller.bypassRussianApps, isTrue);
      expect(
        controller.buildRoutingSnapshot().excludePackages,
        contains('ru.oneme.app'),
      );

      await controller.setPackEnabled(ruPack.id, false);
      expect(controller.bypassRussianApps, isFalse);
      expect(controller.buildRoutingSnapshot().excludePackages, isEmpty);

      final restored = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
      );
      addTearDown(restored.dispose);
      await restored.initialize();
      expect(restored.isPackEnabled(ruPack), isFalse);
      expect(restored.bypassRussianApps, isFalse);
    });

    test(
        'строгая изоляция очищает исключения и конфиг содержит exclude_package',
        () {
      const snapshot = RoutingSnapshot(
        mode: RoutingMode.smart,
        excludePackages: ['ru.oneme.app', 'ru.sberbankmobile'],
      );
      final strict = IsolationPolicyResolver.apply(
        snapshot,
        const StrictIsolationSettings(enabled: true),
      );
      expect(strict.excludePackages, isEmpty);
      expect(strict.mode, RoutingMode.global);

      final config = jsonDecode(
        SingBoxConfigGenerator.generate(node, routing: snapshot),
      ) as Map<String, dynamic>;
      final tun = (config['inbounds'] as List).first as Map<String, dynamic>;
      expect(
        tun['exclude_package'],
        ['ru.oneme.app', 'ru.sberbankmobile'],
      );

      final plain = jsonDecode(SingBoxConfigGenerator.generate(node))
          as Map<String, dynamic>;
      final plainTun =
          (plain['inbounds'] as List).first as Map<String, dynamic>;
      expect(plainTun.containsKey('exclude_package'), isFalse);
    });
  });
}
