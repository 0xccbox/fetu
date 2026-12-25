import 'dart:convert';

import 'package:fetu/core/constants/settings_constants.dart';
import 'package:fetu/core/storage/data_disclosure_preferences.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/models/connection_scenario.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/home_test_harness.dart';
import '../../../helpers/subscription_fixtures.dart';

Future<void> _finish(WidgetTester tester, VpnConnectionService session) async {
  await tester.runAsync(session.disconnect);
  await tester.pumpAndSettle();
}

Future<void> _openScenarios(
  WidgetTester tester, {
  String shieldTooltip = 'Protection & privacy',
  String scenariosTitle = 'Scenarios',
}) async {
  // В шапке нет отдельной кнопки сценариев — вход только через меню щита.
  expect(find.byIcon(Icons.style_rounded), findsNothing);
  await tester.tap(find.byTooltip(shieldTooltip));
  await tester.pumpAndSettle();
  final tile = find.widgetWithText(PopoverTile, scenariosTitle);
  await tester.ensureVisible(tile);
  await tester.pumpAndSettle();
  await tester.tap(tile);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'меню щита открывает сценарии, пресет меняет настройки и подключает',
      (tester) async {
    await setUpHomeDependencies();
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(390, 844),
      subscription: minimalSubscription(),
      service: session,
    );

    await _openScenarios(tester);

    expect(find.text('Scenarios'), findsWidgets);
    expect(find.text('Maximum protection'), findsOneWidget);
    expect(find.text('Only what you need'), findsOneWidget);
    expect(find.text('Save current'), findsOneWidget);

    await tester.tap(find.text('Maximum protection'));
    for (var i = 0;
        i < 40 && find.text('Maximum protection').evaluate().isNotEmpty;
        i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text('Maximum protection'), findsNothing);
    expect(
      GetIt.instance<SettingsController>().strictIsolationEnabled,
      isTrue,
    );
    expect(
      GetIt.instance<SplitTunnelController>().mode,
      RoutingMode.global,
    );
    expect(
      find.text('Scenario “Maximum protection” applied'),
      findsOneWidget,
    );

    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(session.currentNode, isNotNull);
    await _finish(tester, session);
  });

  testWidgets('свой сценарий сохраняется с текущих настроек и удаляется',
      (tester) async {
    await setUpHomeDependencies();
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(390, 844),
      subscription: minimalSubscription(),
      service: session,
    );

    await _openScenarios(tester);
    await tester.tap(find.text('Save current'));
    await tester.pumpAndSettle();

    expect(find.text('New scenario'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Work');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('My scenarios'), findsOneWidget);
    expect(find.text('Work'), findsOneWidget);
    expect(find.byTooltip('Delete scenario'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete scenario'));
    await tester.pumpAndSettle();
    expect(find.text('Delete scenario?'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(find.text('Work'), findsNothing);
    expect(find.text('Save current'), findsOneWidget);
    expect(ConnectionScenario.builtIns, isNotEmpty);
  });

  testWidgets(
      'узкий экран выдерживает длинный свой сценарий и предупреждает о замене сервера',
      (tester) async {
    await setUpHomeDependencies();
    const lost = ConnectionScenario(
      id: 'custom:lost',
      preset: ScenarioPreset.custom,
      customName: 'Очень длинное название сценария',
      routingMode: RoutingMode.selective,
      strictIsolation: true,
      smartSelection: false,
      nodeLabel: 'Очень длинное название сервера из подписки',
      channelKey: 'vlessReality:xhttp',
      nodeId: 'gone',
    );
    await GetIt.instance<KeyValueStorage>().write(
      key: SettingsConstants.connectionScenariosStorageKey,
      value: jsonEncode([lost.toJson()]),
    );
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(320, 640),
      locale: const Locale('ru'),
      subscription: minimalSubscription(),
      service: session,
    );

    await _openScenarios(
      tester,
      shieldTooltip: 'Защита и приватность',
      scenariosTitle: 'Сценарии',
    );
    expect(find.text(lost.customName!), findsOneWidget);
    expect(find.text('Мои сценарии'), findsOneWidget);

    final sheetScrollable = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text(lost.customName!),
      120,
      scrollable: sheetScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(lost.customName!).hitTestable());
    for (var i = 0;
        i < 40 && find.text(lost.customName!).evaluate().isNotEmpty;
        i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text(lost.customName!), findsNothing);
    expect(
      find.textContaining('Выбранный сервер недоступен'),
      findsOneWidget,
    );
    expect(
      GetIt.instance<SettingsController>().strictIsolationEnabled,
      isTrue,
    );
    expect(
      GetIt.instance<SplitTunnelController>().mode,
      RoutingMode.selective,
    );

    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await _finish(tester, session);
  });

  testWidgets(
    'на Android отказ от пояснения VPN отменяет сценарий и не меняет настройки',
    (tester) async {
      await setUpHomeDependencies();
      final disclosures = DataDisclosurePreferences(
        GetIt.instance<KeyValueStorage>(),
      );
      await disclosures.initialize();
      GetIt.instance.registerSingleton<DataDisclosurePreferences>(disclosures);
      final session = VpnConnectionService(mode: VpnServiceMode.mock);
      await bootHome(
        tester,
        const Size(390, 844),
        subscription: minimalSubscription(),
        service: session,
      );

      await _openScenarios(tester);
      await tester.tap(find.text('Maximum protection'));
      await tester.pumpAndSettle();

      expect(find.text('How the VPN works'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('How the VPN works'), findsNothing);
      expect(find.text('Maximum protection'), findsOneWidget);
      expect(
        GetIt.instance<SettingsController>().strictIsolationEnabled,
        isFalse,
      );
      expect(GetIt.instance<SplitTunnelController>().mode, RoutingMode.smart);
      expect(session.currentNode, isNull);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );
}
