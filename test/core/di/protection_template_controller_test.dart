import 'dart:async';

import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/core/di/modules/protection_template_controller.dart';
import 'package:fetu/features/connection/models/protection_template.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_storage.dart';

/// Тестовое хранилище с управляемой задержкой и имитацией ошибки записи.
class _ControlledStorage extends TestStorage {
  bool failNextConfigWrite = false;

  /// Постоянный сбой записи маршрута (пока флаг не снимут) — для проверки,
  /// что при неустранённой ошибке полная защита не снимается.
  bool failConfigWrites = false;
  Completer<void>? writeGate;
  final List<String> events = <String>[];

  @override
  Future<void> write({required String key, required String value}) async {
    if (key == SplitTunnelConstants.configStorageKey) {
      events.add('write:routing');
      final gate = writeGate;
      if (gate != null) {
        await gate.future;
      }
      if (failNextConfigWrite || failConfigWrites) {
        failNextConfigWrite = false;
        throw StateError('simulated storage write failure');
      }
    }
    await super.write(key: key, value: value);
  }
}

class _RecordingSettings extends SettingsController {
  _RecordingSettings({
    required super.service,
    required this.events,
  });

  final List<String> events;

  /// Если задано — следующий вызов включения/выключения строгой защиты упадёт
  /// исключением (проверка A42: очередь не должна зависать).
  bool throwNextStrict = false;

  @override
  Future<void> setStrictIsolationEnabled(bool enabled) async {
    events.add('strict:$enabled');
    if (throwNextStrict) {
      throwNextStrict = false;
      throw StateError('simulated strict isolation failure');
    }
    await super.setStrictIsolationEnabled(enabled);
  }
}

void main() {
  Future<
      ({
        _ControlledStorage storage,
        _RecordingSettings settings,
        SplitTunnelController split,
        ProtectionTemplateController templates,
        List<String> events,
      })> buildHarness({bool tunnelActive = false}) async {
    final storage = _ControlledStorage();
    await storage.init();
    final events = storage.events;
    final settings = _RecordingSettings(
      service: SettingsService(storage: storage),
      events: events,
    );
    await settings.initialize();
    final split = SplitTunnelController(storage: storage);
    await split.initialize();
    final templates = ProtectionTemplateController(
      settings: settings,
      splitTunnel: split,
      isTunnelActive: () => tunnelActive,
    );
    addTearDown(() {
      templates.dispose();
      split.dispose();
      settings.dispose();
    });
    return (
      storage: storage,
      settings: settings,
      split: split,
      templates: templates,
      events: events,
    );
  }

  test('active отражает strict isolation и режим маршрутизации честно',
      () async {
    final h = await buildHarness();
    expect(h.templates.active, ProtectionTemplate.smart);

    await h.split.setRoutingMode(RoutingMode.selective);
    expect(h.templates.active, ProtectionTemplate.selective);

    // Ручной global без полной защиты не должен выдавать себя за «Максимум».
    await h.split.setRoutingMode(RoutingMode.global);
    expect(h.templates.active, isNull);

    await h.settings.setStrictIsolationEnabled(true);
    expect(h.templates.active, ProtectionTemplate.maximum);

    // Выключение полной защиты в щитке возвращает сохранённый режим.
    await h.split.setRoutingMode(RoutingMode.smart);
    expect(h.templates.active, ProtectionTemplate.maximum);
    await h.settings.setStrictIsolationEnabled(false);
    expect(h.templates.active, ProtectionTemplate.smart);
  });

  test('включение Максимума не затирает прежний режим smart/selective',
      () async {
    final h = await buildHarness();
    await h.split.setRoutingMode(RoutingMode.selective);
    final res = await h.templates.select(ProtectionTemplate.maximum);

    expect(res.changed, isTrue);
    expect(res.partial, isFalse);
    expect(res.tunnelActive, isFalse);
    expect(h.settings.strictIsolationEnabled, isTrue);
    expect(h.split.mode, RoutingMode.selective);
    expect(h.templates.active, ProtectionTemplate.maximum);

    await h.settings.setStrictIsolationEnabled(false);
    expect(h.templates.active, ProtectionTemplate.selective);
  });

  test('выход из Максимума сначала меняет режим, потом снимает строгую защиту',
      () async {
    final h = await buildHarness(tunnelActive: true);
    await h.split.setRoutingMode(RoutingMode.smart);
    await h.settings.setStrictIsolationEnabled(true);
    h.events.clear();

    final res = await h.templates.select(ProtectionTemplate.selective);
    expect(res.changed, isTrue);
    expect(res.tunnelActive, isTrue);
    expect(res.selectiveEmpty, isTrue);
    expect(res.partial, isFalse);
    expect(
      h.events.indexOf('write:routing'),
      lessThan(h.events.indexOf('strict:false')),
    );
    expect(h.templates.active, ProtectionTemplate.selective);
  });

  test('при ошибке сохранения режима остаёмся в полной защите (fail-closed)',
      () async {
    final h = await buildHarness();
    await h.split.setRoutingMode(RoutingMode.smart);
    await h.settings.setStrictIsolationEnabled(true);
    h.events.clear();
    h.storage.failNextConfigWrite = true;

    final res = await h.templates.select(ProtectionTemplate.selective);
    expect(res.partial, isTrue);
    expect(h.settings.strictIsolationEnabled, isTrue);
    expect(h.templates.active, ProtectionTemplate.maximum);
    expect(h.events.contains('strict:false'), isFalse);
  });

  test('повторный выход из Максимума при ошибке маршрута всё равно fail-closed',
      () async {
    final h = await buildHarness();
    await h.split.setRoutingMode(RoutingMode.smart);
    await h.settings.setStrictIsolationEnabled(true);
    h.events.clear();
    // Сбой записи не снят: повторные нажатия не должны обходить защиту.
    h.storage.failConfigWrites = true;

    final first = await h.templates.select(ProtectionTemplate.selective);
    expect(first.partial, isTrue);
    expect(h.settings.strictIsolationEnabled, isTrue);
    expect(h.events.contains('strict:false'), isFalse);

    // Повторное нажатие, пока ошибка сохранения маршрута не снята, не должно
    // сбрасывать полную защиту.
    final second = await h.templates.select(ProtectionTemplate.selective);
    expect(second.partial, isTrue);
    expect(h.settings.strictIsolationEnabled, isTrue);
    expect(h.templates.active, ProtectionTemplate.maximum);
    expect(h.events.contains('strict:false'), isFalse);

    // После устранения сбоя откатанное состояние позволяет безопасно применить
    // выбор заново: сначала режим маршрута, затем снятие полной защиты.
    h.storage.failConfigWrites = false;
    h.events.clear();
    final third = await h.templates.select(ProtectionTemplate.selective);
    expect(third.partial, isFalse);
    expect(h.settings.strictIsolationEnabled, isFalse);
    expect(
      h.events.indexOf('write:routing'),
      lessThan(h.events.indexOf('strict:false')),
    );
  });

  test('быстрые переключения склеиваются и подавляют промежуточное уведомление',
      () async {
    final h = await buildHarness();
    await h.split.setRoutingMode(RoutingMode.smart);
    await h.settings.setStrictIsolationEnabled(true);
    h.events.clear();

    final gate = Completer<void>();
    h.storage.writeGate = gate;

    final first = h.templates.select(ProtectionTemplate.selective);
    final second = h.templates.select(ProtectionTemplate.maximum);
    await Future<void>.delayed(Duration.zero);
    gate.complete();
    h.storage.writeGate = null;
    final results = await Future.wait([first, second]);

    expect(results.first.changed, isFalse);
    expect(h.settings.strictIsolationEnabled, isTrue);
    expect(h.templates.active, ProtectionTemplate.maximum);
    expect(h.events.contains('strict:false'), isFalse);
  });

  test('dispose во время очереди завершает все ожидающие Future без зависания',
      () async {
    final storage = _ControlledStorage();
    await storage.init();
    final settings = _RecordingSettings(
      service: SettingsService(storage: storage),
      events: storage.events,
    );
    await settings.initialize();
    final split = SplitTunnelController(storage: storage);
    await split.initialize();
    final templates = ProtectionTemplateController(
      settings: settings,
      splitTunnel: split,
      isTunnelActive: () => false,
    );
    addTearDown(() {
      split.dispose();
      settings.dispose();
    });

    await split.setRoutingMode(RoutingMode.smart);
    await settings.setStrictIsolationEnabled(true);

    final gate = Completer<void>();
    storage.writeGate = gate;

    final first = templates.select(ProtectionTemplate.selective);
    final second = templates.select(ProtectionTemplate.smart);
    await Future<void>.delayed(Duration.zero);

    templates.dispose();
    gate.complete();
    storage.writeGate = null;

    final results =
        await Future.wait([first, second]).timeout(const Duration(seconds: 2));
    expect(results.every((r) => !r.changed), isTrue);
  });

  test('hasSelectiveRules учитывает только включённые proxy-правила', () async {
    final h = await buildHarness();
    await h.split.addRule(
      type: RuleType.domainSuffix,
      pattern: 'bank.example',
      action: RuleAction.direct,
    );
    expect(h.templates.hasSelectiveRules, isFalse);

    await h.split.addRule(
      type: RuleType.domainSuffix,
      pattern: 'video.example',
      action: RuleAction.proxy,
    );
    expect(h.templates.hasSelectiveRules, isTrue);

    final proxyRule = h.split.rules.firstWhere(
      (r) => r.pattern == 'video.example',
    );
    await h.split.setRuleEnabled(proxyRule.id, false);
    expect(h.templates.hasSelectiveRules, isFalse);
  });

  test('A41: промежуточный ожидающий получает свой шаблон, а не последний',
      () async {
    final h = await buildHarness();
    await h.split.setRoutingMode(RoutingMode.smart);
    await h.settings.setStrictIsolationEnabled(true);
    h.events.clear();

    final gate = Completer<void>();
    h.storage.writeGate = gate;

    final first = h.templates.select(ProtectionTemplate.selective);
    final second = h.templates.select(ProtectionTemplate.maximum);
    final third = h.templates.select(ProtectionTemplate.smart);
    await Future<void>.delayed(Duration.zero);
    gate.complete();
    h.storage.writeGate = null;
    final results = await Future.wait([first, second, third]);

    // Первый вызов — это Future всей очереди: он возвращает итог последнего
    // применения. Промежуточный ожидающий (второй) обязан получить СВОЙ шаблон.
    expect(results[1].changed, isFalse);
    expect(results[1].template, ProtectionTemplate.maximum);
    expect(results[2].template, ProtectionTemplate.smart);
  });

  test('A42: исключение при применении не зависает и даёт partial-результат',
      () async {
    final h = await buildHarness();
    await h.split.setRoutingMode(RoutingMode.smart);
    await h.settings.setStrictIsolationEnabled(true);
    h.events.clear();
    h.settings.throwNextStrict = true;

    final result = await h.templates
        .select(ProtectionTemplate.selective)
        .timeout(const Duration(seconds: 2));

    expect(result.template, ProtectionTemplate.selective);
    expect(result.partial, isTrue);
    expect(h.templates.isApplying, isFalse);

    // После сбоя очередь снова работоспособна.
    final next = await h.templates
        .select(ProtectionTemplate.selective)
        .timeout(const Duration(seconds: 2));
    expect(next.partial, isFalse);
  });
}
