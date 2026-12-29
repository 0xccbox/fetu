/// Тесты рекомендаций провайдера при уже сохранённых настройках (аудит B46).
library;

import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  late TestStorage storage;
  late SplitTunnelController controller;

  setUp(() {
    storage = TestStorage();
    controller = SplitTunnelController(
      storage: storage,
      onRulesChanged: () async {},
    );
  });

  tearDown(() {
    controller.dispose();
  });

  test('B46: без своих настроек рекомендация провайдера применяется сразу',
      () async {
    controller.syncProviderState(
      providerPacks: const [],
      suggestedMode: RoutingMode.global,
      suggestedSplitDns: false,
    );

    expect(controller.mode, RoutingMode.global);
    expect(controller.pendingProviderSuggestion, isNull);
  });

  test('B46: при своих настройках рекомендация показывается, а не теряется',
      () async {
    await controller.setRoutingMode(RoutingMode.selective);
    expect(controller.mode, RoutingMode.selective);

    controller.syncProviderState(
      providerPacks: const [],
      suggestedMode: RoutingMode.global,
      suggestedSplitDns: false,
    );

    // Пользовательский выбор не перетёрт молча.
    expect(controller.mode, RoutingMode.selective);
    expect(controller.pendingProviderSuggestion, isNotNull);
    expect(
      controller.pendingProviderSuggestion!.mode,
      RoutingMode.global,
    );
  });

  test('B46: «Применить» сохраняет рекомендованные настройки', () async {
    await controller.setRoutingMode(RoutingMode.selective);
    controller.syncProviderState(
      providerPacks: const [],
      suggestedMode: RoutingMode.global,
      suggestedSplitDns: false,
    );

    await controller.applyPendingSuggestion();

    expect(controller.mode, RoutingMode.global);
    expect(controller.splitDnsEnabled, isFalse);
    expect(controller.pendingProviderSuggestion, isNull);
    final raw = await storage.read(
      key: SplitTunnelConstants.configStorageKey,
    );
    expect(raw, contains('"mode":"global"'));
  });

  test('B46: «Оставить мои» не меняет настройки и не повторяет подсказку',
      () async {
    await controller.setRoutingMode(RoutingMode.selective);
    controller.syncProviderState(
      providerPacks: const [],
      suggestedMode: RoutingMode.global,
    );
    expect(controller.pendingProviderSuggestion, isNotNull);

    controller.dismissPendingSuggestion();
    expect(controller.pendingProviderSuggestion, isNull);
    expect(controller.mode, RoutingMode.selective);

    // Повторная синхронизация с тем же предложением не докучает снова.
    controller.syncProviderState(
      providerPacks: const [],
      suggestedMode: RoutingMode.global,
    );
    expect(controller.pendingProviderSuggestion, isNull);
  });

  test('B46: совпадающее предложение не показывается', () async {
    await controller.addRule(
      type: RuleType.domainSuffix,
      pattern: 'mine.example',
      action: RuleAction.direct,
    );
    expect(controller.mode, RoutingMode.smart);

    controller.syncProviderState(
      providerPacks: const [],
      suggestedMode: RoutingMode.smart,
    );

    expect(controller.pendingProviderSuggestion, isNull);
  });
}
