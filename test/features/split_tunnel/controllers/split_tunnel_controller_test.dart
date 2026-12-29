import 'dart:convert';

import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/connection/models/config_generation_exception.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/models/split_tunnel_error.dart';
import 'package:fetu/features/split_tunnel/services/preset_rule_sets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  late TestStorage storage;
  late List<List<SplitRule>> changeLog;
  late SplitTunnelController controller;

  setUp(() {
    storage = TestStorage();
    changeLog = [];
    controller = SplitTunnelController(
      storage: storage,
      onRulesChanged: () async {
        changeLog.add(controller.activeRules);
      },
    );
  });

  tearDown(() {
    controller.dispose();
  });

  group('SplitTunnelController', () {
    test('initialize без хранилища — пустой список без ошибок', () async {
      final bare = SplitTunnelController();
      await bare.initialize();

      expect(bare.rules, isEmpty);
      expect(bare.errorMessage, isNull);
      bare.dispose();
    });

    test('addRule добавляет правило и вызывает колбэк изменений', () async {
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'VK.com',
        action: RuleAction.direct,
      );

      expect(controller.rules, hasLength(1));
      expect(
        controller.rules.first.pattern,
        'vk.com',
        reason: 'домены нормализуются',
      );
      expect(controller.errorMessage, isNull);
      expect(changeLog, hasLength(1));
      expect(changeLog.first, hasLength(1));
    });

    test('addRule отклоняет пустой и короткий паттерн', () async {
      await controller.addRule(
        type: RuleType.domain,
        pattern: 'v',
        action: RuleAction.proxy,
      );

      expect(controller.rules, isEmpty);
      expect(controller.errorMessage, isNotNull);
      expect(changeLog, isEmpty, reason: 'колбэк не должен вызываться');
    });

    test('ручные GeoIP-правила допускают только private', () async {
      for (final pattern in ['ru', 'private, ru']) {
        await controller.addRule(
          type: RuleType.geoip,
          pattern: pattern,
          action: RuleAction.block,
        );
        expect(controller.rules, isEmpty);
        expect(controller.errorMessage, isNotNull);
      }
      expect(changeLog, isEmpty);

      await controller.addRule(
        type: RuleType.geoip,
        pattern: 'PRIVATE',
        action: RuleAction.block,
      );
      expect(controller.rules.single.pattern, 'private');
      expect(controller.errorMessage, isNull);
    });

    test('addRule отклоняет некорректный regex', () async {
      await controller.addRule(
        type: RuleType.domainRegex,
        pattern: r'^[broken',
        action: RuleAction.block,
      );

      expect(controller.rules, isEmpty);
      expect(controller.errorMessage, 'Некорректное регулярное выражение');
    });

    test('addRule отклоняет дубликат типа+паттерна', () async {
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'vk.com',
        action: RuleAction.direct,
      );
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'vk.com',
        action: RuleAction.proxy,
      );

      expect(controller.rules, hasLength(1));
      expect(controller.errorMessage, 'Такое правило уже существует');
    });

    test('setRuleEnabled переключает правило и activeRules', () async {
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'vk.com',
        action: RuleAction.direct,
      );
      final id = controller.rules.first.id;

      await controller.setRuleEnabled(id, false);

      expect(controller.rules.first.enabled, isFalse);
      expect(controller.activeRules, isEmpty);

      await controller.setRuleEnabled(id, true);
      expect(controller.activeRules, hasLength(1));
    });

    test('updateRule меняет правило по id', () async {
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'vk.com',
        action: RuleAction.direct,
      );
      final id = controller.rules.first.id;

      await controller.updateRule(
        id,
        type: RuleType.domain,
        pattern: 'ok.ru',
        action: RuleAction.block,
      );

      expect(controller.rules, hasLength(1));
      expect(controller.rules.first.pattern, 'ok.ru');
      expect(controller.rules.first.action, RuleAction.block);
      expect(controller.rules.first.type, RuleType.domain);
    });

    test('removeRule и clearAll очищают список', () async {
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'vk.com',
        action: RuleAction.direct,
      );
      await controller.removeRule(controller.rules.first.id);
      expect(controller.rules, isEmpty);

      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'vk.com',
        action: RuleAction.direct,
      );
      await controller.clearAll();
      expect(controller.rules, isEmpty);
    });

    test('applyPreset идемпотентен и помечается isPresetApplied', () async {
      await controller.applyPreset('ads_block');

      expect(
        controller.rules,
        hasLength(PresetRuleSets.adAndTrackers.rules.length),
      );
      expect(controller.isPresetApplied('ads_block'), isTrue);

      await controller.applyPreset('ads_block');
      expect(
        controller.rules,
        hasLength(PresetRuleSets.adAndTrackers.rules.length),
        reason: 'повторное применение не дублирует',
      );
    });

    test('isPresetApplied возвращает false при выключенном правиле', () async {
      await controller.applyPreset('ads_block');
      final id = controller.rules.first.id;

      await controller.setRuleEnabled(id, false);

      expect(controller.isPresetApplied('ads_block'), isFalse);
    });

    test('removePreset удаляет только правила набора', () async {
      await controller.applyPreset('ads_block');
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'vk.com',
        action: RuleAction.direct,
      );

      await controller.removePreset('ads_block');

      expect(controller.rules, hasLength(1));
      expect(controller.rules.first.builtin, isFalse);
    });

    test('unknown preset отклоняется с ошибкой', () async {
      await controller.applyPreset('nope');

      expect(controller.rules, isEmpty);
      expect(controller.errorMessage, isNotNull);
    });

    test('правила персистятся в хранилище и восстанавливаются', () async {
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'vk.com',
        action: RuleAction.direct,
      );
      await controller.applyPreset('social_proxy');

      final raw = await storage.read(key: SplitTunnelConstants.storageKey);
      expect(raw, isNotNull);

      final restored = SplitTunnelController(storage: storage);
      await restored.initialize();

      expect(
        restored.rules,
        hasLength(1 + PresetRuleSets.socialNetworks.rules.length),
      );
      expect(restored.rules.first.pattern, 'vk.com');
      expect(restored.errorMessage, isNull);
      restored.dispose();
    });

    test('битое хранилище не ломает initialize', () async {
      await storage.write(
        key: SplitTunnelConstants.storageKey,
        value: 'not json',
      );

      final broken = SplitTunnelController(storage: storage);
      await broken.initialize();

      expect(broken.rules, isEmpty);
      expect(broken.errorMessage, isNotNull);
      broken.dispose();
    });

    test('сбой reload не теряет правила и сообщает ошибку', () async {
      final failing = SplitTunnelController(
        storage: storage,
        onRulesChanged: () async => throw Exception('native channel down'),
      );

      await failing.addRule(
        type: RuleType.domainSuffix,
        pattern: 'vk.com',
        action: RuleAction.direct,
      );

      expect(failing.rules, hasLength(1), reason: 'правила сохранены');
      expect(failing.errorMessage, contains('native channel down'));
      expect(failing.errorCode, SplitTunnelError.reloadFailed);
      failing.dispose();
    });

    test('неподдерживаемое ядром правило сохраняется и показывает подсказку',
        () async {
      final blocked = SplitTunnelController(
        storage: storage,
        onRulesChanged: () async => throw const ConfigGenerationException(
          'Unsupported routing rule.',
          failure: ConfigGenerationFailure.unsupportedRouting,
        ),
      );

      await blocked.setRoutingMode(RoutingMode.smart);

      expect(blocked.mode, RoutingMode.smart, reason: 'настройка сохранена');
      expect(blocked.errorCode, SplitTunnelError.rulesUnsupportedByCore);
      expect(blocked.errorCode!.isNotice, isTrue);
      expect(blocked.errorMessage, contains('Unsupported routing rule'));
      blocked.dispose();
    });

    test('подсказка снимается, когда правила заработали, а ошибка — нет',
        () async {
      final noticed = SplitTunnelController(
        storage: storage,
        onRulesChanged: () async => throw const ConfigGenerationException(
          'Unsupported routing rule.',
          failure: ConfigGenerationFailure.unsupportedRouting,
        ),
      );
      final failed = SplitTunnelController(
        storage: storage,
        onRulesChanged: () async => throw Exception('native channel down'),
      );
      await noticed.setRoutingMode(RoutingMode.smart);
      await failed.addRule(
        type: RuleType.domainSuffix,
        pattern: 'vk.com',
        action: RuleAction.direct,
      );
      expect(failed.errorCode, SplitTunnelError.reloadFailed);
      expect(failed.errorCode!.isNotice, isFalse);

      noticed.clearNotice();
      failed.clearNotice();

      expect(noticed.errorCode, isNull);
      expect(failed.errorCode, SplitTunnelError.reloadFailed);
      noticed.dispose();
      failed.dispose();
    });

    test('другой отказ генератора остаётся сбоем reload', () async {
      final failing = SplitTunnelController(
        storage: storage,
        onRulesChanged: () async => throw const ConfigGenerationException(
          'Hysteria2 config missing required field: password',
          failure: ConfigGenerationFailure.other,
        ),
      );

      await failing.setRoutingMode(RoutingMode.smart);

      expect(failing.errorCode, SplitTunnelError.reloadFailed);
      failing.dispose();
    });

    test('toJson-снимок в хранилище проходит валидацию JSON', () async {
      await controller.addRule(
        type: RuleType.domainRegex,
        pattern: r'^ads\d*\.',
        action: RuleAction.block,
      );

      final raw = await storage.read(key: SplitTunnelConstants.storageKey);
      final decoded = jsonDecode(raw!) as List<dynamic>;
      final firstRule = decoded.first as Map<String, dynamic>;

      expect(decoded, isNotEmpty);
      expect(
        firstRule['pattern'],
        r'^ads\d*\.',
        reason: 'regex сохраняется как есть',
      );
    });

    test('B79: сбой записи правил откатывает состояние в памяти', () async {
      final flaky = _FlakyStorage();
      final c = SplitTunnelController(
        storage: flaky,
        onRulesChanged: () async {},
      );
      await c.addRule(
        type: RuleType.domainSuffix,
        pattern: 'keep.example',
        action: RuleAction.direct,
      );
      expect(c.rules, hasLength(1));
      final before = c.rules;

      flaky.failWrites = true;
      await c.addRule(
        type: RuleType.domainSuffix,
        pattern: 'fail.example',
        action: RuleAction.proxy,
      );

      expect(c.errorCode, SplitTunnelError.saveFailed);
      expect(c.rules, equals(before));
      expect(c.rules.single.pattern, 'keep.example');
      c.dispose();
    });

    test('B45: resetToDefaults сохраняет сброс через общую очередь', () async {
      await controller.addRule(
        type: RuleType.domainSuffix,
        pattern: 'old.example',
        action: RuleAction.block,
      );
      expect(controller.rules, hasLength(1));

      await controller.resetToDefaults();

      expect(controller.rules, isEmpty);
      final raw = await storage.read(key: SplitTunnelConstants.storageKey);
      expect(raw, isNotNull);
      expect(jsonDecode(raw!) as List<dynamic>, isEmpty);
    });

    test('B47: нечитаемые правила при загрузке дают видимое предупреждение',
        () async {
      await storage.write(
        key: SplitTunnelConstants.storageKey,
        value: jsonEncode([
          const SplitRule(
            id: 'bad-regex',
            type: RuleType.domainRegex,
            pattern: '^[broken',
            action: RuleAction.block,
          ).toJson(),
          const SplitRule(
            id: '',
            type: RuleType.domainSuffix,
            pattern: 'no-id.example',
            action: RuleAction.direct,
          ).toJson(),
          const SplitRule(
            id: 'good',
            type: RuleType.domainSuffix,
            pattern: 'good.example',
            action: RuleAction.direct,
          ).toJson(),
        ]),
      );
      final reloaded = SplitTunnelController(storage: storage);
      await reloaded.initialize();

      expect(reloaded.rules.map((r) => r.id), ['good']);
      expect(reloaded.skippedRulesOnLoad, 2);
      reloaded.dispose();
    });

    test('B42: устаревшее geoip-правило при загрузке пропускается с подсказкой',
        () async {
      await storage.write(
        key: SplitTunnelConstants.storageKey,
        value: jsonEncode([
          const SplitRule(
            id: 'legacy',
            type: RuleType.geoip,
            pattern: 'ru',
            action: RuleAction.block,
          ).toJson(),
          const SplitRule(
            id: 'ok',
            type: RuleType.domainSuffix,
            pattern: 'ok.example',
            action: RuleAction.direct,
          ).toJson(),
        ]),
      );
      final reloaded = SplitTunnelController(storage: storage);
      await reloaded.initialize();

      expect(reloaded.rules.map((r) => r.id), ['ok']);
      expect(reloaded.errorCode, SplitTunnelError.invalidGeoip);
      expect(reloaded.errorCode!.isNotice, isTrue);
      reloaded.dispose();
    });
  });
}

/// Хранилище, у которого можно включить сбой записи (B79).
class _FlakyStorage extends TestStorage {
  bool failWrites = false;

  @override
  Future<void> write({required String key, required String value}) async {
    if (failWrites) throw StateError('disk full');
    await super.write(key: key, value: value);
  }
}
