/// Быстрый пресет «Steam и игры напрямую»: папки библиотек, режимы, сброс, поиск.
library;

import 'package:fetu/core/platform/desktop_apps_channel.dart';
import 'package:fetu/features/split_tunnel/controllers/desktop_app_picker_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/services/desktop_app_resolver.dart';
import 'package:fetu/features/split_tunnel/services/rule_engine.dart';
import 'package:fetu/features/split_tunnel/services/split_rule_validator.dart';
import 'package:fetu/features/split_tunnel/widgets/desktop_app_rules_section.dart';
import 'package:fetu/features/split_tunnel/widgets/steam_direct_preset_card.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

Widget _ruHost(
  Widget child, {
  required SplitTunnelController split,
  bool wrapInSection = false,
}) {
  return ChangeNotifierProvider<SplitTunnelController>.value(
    value: split,
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: const [Locale('ru'), Locale('en')],
      locale: const Locale('ru'),
      home: Scaffold(
        body: wrapInSection ? child : CustomScrollView(slivers: [child]),
      ),
    ),
  );
}

DesktopAppPickerController _steamPicker({bool includeSteam = true}) =>
    DesktopAppPickerController(
      loadPrograms: () async => [
        if (includeSteam)
          const DesktopProgramRecord(
            label: 'Steam',
            executablePath: r'C:\Steam\steam.exe',
          ),
        const DesktopProgramRecord(
          label: 'Telegram',
          executablePath: r'C:\Telegram\Telegram.exe',
        ),
      ],
      loadProcesses: () async => const [],
      loadIcon: (_) async => null,
      resolver: DesktopAppResolver(
        caseInsensitivePaths: true,
        readTextFile: (path) async {
          if (path.endsWith('libraryfolders.vdf')) {
            return '"libraryfolders"\n{\n  "1"\n  {\n    "path"\t\t"D:\\\\Games"\n  }\n}';
          }
          return null;
        },
      ),
    );

Future<AppLocalizations> _l10n(WidgetTester tester) async {
  await tester.pumpAndSettle();
  return AppLocalizations.of(
    tester.element(find.byType(Scaffold).first),
  )!;
}

void main() {
  testWidgets(
      'карточка добавляет правило на клиент и все папки библиотек Steam, сброс снимает его',
      (tester) async {
    final split = SplitTunnelController(storage: TestStorage());
    await split.initialize();
    final picker = _steamPicker();
    addTearDown(() {
      picker.dispose();
      split.dispose();
    });

    await tester.pumpWidget(
      _ruHost(
        DesktopAppRulesSection(pickerController: picker),
        split: split,
      ),
    );
    final l10n = await _l10n(tester);
    expect(find.text(l10n.steamDirectPresetTitle), findsOneWidget);
    expect(
      find.text(l10n.steamDirectPresetSubtitleApplyGames),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.byType(SteamDirectPresetCard),
        matching: find.widgetWithText(TextButton, l10n.appsPickerActionDirect),
      ),
    );
    await tester.pumpAndSettle();

    final rule = split.desktopAppRuleFor(const ['steam.exe']);
    expect(rule, isNotNull);
    expect(rule!.action, RuleAction.direct);
    expect(rule.pathRegex, isNotNull);
    // Маска покрывает и сам клиент, и steamapps на втором диске из libraryfolders.vdf.
    expect(rule.pathRegex, contains(r'C:\\Steam\\'));
    expect(rule.pathRegex, contains(r'D:\\Games\\steamapps'));

    final routeRules = RuleEngine.buildRouteRules([rule]);
    expect(routeRules, hasLength(2));
    expect(routeRules.first['process_name'], contains('steamwebhelper.exe'));
    expect(routeRules.last['process_path_regex'], [rule.pathRegex]);
    expect(SplitRuleValidator.isValidPathRegex(rule.pathRegex!), isTrue);
    final folderRegex = RegExp(
      rule.pathRegex!.replaceFirst('(?i)', ''),
      caseSensitive: false,
    );
    expect(
      folderRegex.hasMatch(r'D:\Games\steamapps\common\CS2\cs2.exe'),
      isTrue,
    );
    expect(
      folderRegex.hasMatch(r'C:\OtherApp\game.exe'),
      isFalse,
    );

    // Сброс возвращает Steam к общим правилам режима.
    await tester.tap(
      find.descendant(
        of: find.byType(SteamDirectPresetCard),
        matching: find.widgetWithText(TextButton, l10n.appsPickerActionDefault),
      ),
    );
    await tester.pumpAndSettle();
    expect(split.desktopAppRuleFor(const ['steam.exe']), isNull);
    expect(
      find.descendant(
        of: find.byType(SteamDirectPresetCard),
        matching: find.widgetWithText(TextButton, l10n.appsPickerActionDirect),
      ),
      findsOneWidget,
    );
  });

  testWidgets('папка Steam не найдена: честная подпись и правило по процессам',
      (tester) async {
    final split = SplitTunnelController(storage: TestStorage());
    await split.initialize();
    final picker = _steamPicker(includeSteam: false);
    addTearDown(() {
      picker.dispose();
      split.dispose();
    });

    await tester.pumpWidget(
      _ruHost(
        SliverToBoxAdapter(
          child: SteamDirectPresetCard(
            picker: picker,
            routingMode: RoutingMode.smart,
            strictIsolation: false,
          ),
        ),
        split: split,
      ),
    );
    final l10n = await _l10n(tester);

    expect(
      find.text(l10n.steamDirectPresetSubtitleApplyClientOnly),
      findsOneWidget,
    );
    await tester.tap(find.text(l10n.appsPickerActionDirect));
    await tester.pumpAndSettle();

    final rule = split.desktopAppRuleFor(const ['steam.exe']);
    expect(rule, isNotNull);
    expect(rule!.action, RuleAction.direct);
    expect(rule.pathRegex, isNull);
    expect(
      find.text(l10n.steamDirectPresetSubtitleActiveClientOnly),
      findsOneWidget,
    );
  });

  testWidgets(
      'нажатие до конца сканирования не обещает папки игр и предлагает добавить их после',
      (tester) async {
    final split = SplitTunnelController(storage: TestStorage());
    await split.initialize();
    final picker = _steamPicker();
    addTearDown(() {
      picker.dispose();
      split.dispose();
    });

    await tester.pumpWidget(
      _ruHost(
        SliverToBoxAdapter(
          child: SteamDirectPresetCard(
            picker: picker,
            routingMode: RoutingMode.smart,
            strictIsolation: false,
          ),
        ),
        split: split,
      ),
    );
    final l10n = await _l10n(tester);

    // Папка ещё не известна (picker.load() не вызывался) — ставится правило только на клиент.
    expect(picker.apps, isEmpty);
    await tester.tap(
      find.widgetWithText(TextButton, l10n.appsPickerActionDirect),
    );
    await tester.pumpAndSettle();
    expect(split.desktopAppRuleFor(const ['steam.exe']), isNotNull);
    expect(split.desktopAppRuleFor(const ['steam.exe'])?.pathRegex, isNull);

    // Сканирование завершилось, папка нашлась, но в правиле её по-прежнему нет.
    await tester.runAsync(() => picker.load());
    await tester.pumpAndSettle();
    expect(
      resolveSteamPresetTarget(picker).folderKnown,
      isTrue,
      reason:
          'apps=${picker.apps.map((e) => (e.label, e.pathRegex)).toList()}, '
          'target=${resolveSteamPresetTarget(picker)}',
    );
    expect(split.desktopAppRuleFor(const ['steam.exe'])?.pathRegex, isNull);
    expect(
      find.text(l10n.steamDirectPresetSubtitleActiveGames),
      findsNothing,
      reason:
          'нельзя писать про папки игр, если маска папки не сохранена в правиле',
    );
    expect(
      find.text(l10n.steamDirectPresetSubtitleActiveClientOnly),
      findsOneWidget,
    );

    // Карточка даёт дополнить правило найденной папкой без сброса.
    await tester.tap(
      find.widgetWithText(TextButton, l10n.appsPickerActionDirect),
    );
    await tester.pumpAndSettle();
    final upgraded = split.desktopAppRuleFor(const ['steam.exe']);
    expect(upgraded, isNotNull);
    expect(upgraded!.pathRegex, isNotNull);
    expect(
      find.text(l10n.steamDirectPresetSubtitleActiveGames),
      findsOneWidget,
    );
  });

  testWidgets('режим «только выбранные»: дублирующее правило не создаётся',
      (tester) async {
    final split = SplitTunnelController(storage: TestStorage());
    await split.initialize();
    await split.setRoutingMode(RoutingMode.selective);
    final picker = _steamPicker();
    addTearDown(() {
      picker.dispose();
      split.dispose();
    });

    await tester.pumpWidget(
      _ruHost(
        SliverToBoxAdapter(
          child: SteamDirectPresetCard(
            picker: picker,
            routingMode: RoutingMode.selective,
            strictIsolation: false,
          ),
        ),
        split: split,
      ),
    );
    final l10n = await _l10n(tester);

    expect(find.text(l10n.routingRuleAlreadyDirect), findsOneWidget);
    expect(
      find.widgetWithText(TextButton, l10n.appsPickerActionDirect),
      findsNothing,
    );
    expect(split.desktopAppRuleFor(const ['steam.exe']), isNull);
  });

  testWidgets('строгая изоляция отключает кнопку прямого правила',
      (tester) async {
    final split = SplitTunnelController(storage: TestStorage());
    await split.initialize();
    final picker = _steamPicker();
    addTearDown(() {
      picker.dispose();
      split.dispose();
    });

    await tester.pumpWidget(
      _ruHost(
        SliverToBoxAdapter(
          child: SteamDirectPresetCard(
            picker: picker,
            routingMode: RoutingMode.global,
            strictIsolation: true,
          ),
        ),
        split: split,
      ),
    );
    final l10n = await _l10n(tester);

    expect(find.text(l10n.strictIsolationToggleHint), findsOneWidget);
    expect(
      find.widgetWithText(TextButton, l10n.appsPickerActionDirect),
      findsNothing,
    );
  });

  testWidgets(
      'карточка скрывается во время поиска и возвращается после очистки',
      (tester) async {
    final split = SplitTunnelController(storage: TestStorage());
    await split.initialize();
    final picker = _steamPicker();
    addTearDown(() {
      picker.dispose();
      split.dispose();
    });

    await tester.pumpWidget(
      _ruHost(
        CustomScrollView(
          slivers: [DesktopAppRulesSection(pickerController: picker)],
        ),
        split: split,
        wrapInSection: true,
      ),
    );
    final l10n = await _l10n(tester);
    expect(find.byType(SteamDirectPresetCard), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'телеграм');
    await tester.pumpAndSettle();
    expect(find.byType(SteamDirectPresetCard), findsNothing);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.byType(SteamDirectPresetCard), findsOneWidget);
    expect(find.text(l10n.steamDirectPresetTitle), findsOneWidget);
  });

  testWidgets('узкий экран с крупным шрифтом не даёт переполнения',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final split = SplitTunnelController(storage: TestStorage());
    await split.initialize();
    final picker = _steamPicker();
    addTearDown(() {
      picker.dispose();
      split.dispose();
    });

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(1.5),
        ),
        child: _ruHost(
          DesktopAppRulesSection(pickerController: picker),
          split: split,
        ),
      ),
    );
    final l10n = await _l10n(tester);
    expect(find.text(l10n.steamDirectPresetTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
