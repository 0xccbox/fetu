/// Вкладка «Приложения» на компьютере: список программ, меню с процессами и
/// папкой, сохранение правила, переключатель папки, поиск и «Запущенные».
library;

import 'package:fetu/core/platform/desktop_apps_channel.dart';
import 'package:fetu/features/split_tunnel/controllers/desktop_app_picker_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/services/desktop_app_resolver.dart';
import 'package:fetu/features/split_tunnel/widgets/desktop_app_rules_section.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

Widget _ruHost(Widget child, {required SplitTunnelController split}) {
  return ChangeNotifierProvider<SplitTunnelController>.value(
    value: split,
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ru'), Locale('en')],
      locale: const Locale('ru'),
      home: Scaffold(body: child),
    ),
  );
}

DesktopAppPickerController _picker() => DesktopAppPickerController(
      loadPrograms: () async => const [
        DesktopProgramRecord(
          label: 'Steam',
          executablePath: r'C:\Steam\steam.exe',
        ),
        DesktopProgramRecord(
          label: 'Telegram',
          executablePath: r'C:\Telegram\Telegram.exe',
        ),
      ],
      loadProcesses: () async => const [
        DesktopProcessRecord(
          name: 'game.exe',
          executablePath: r'C:\Steam\steamapps\common\Game\game.exe',
          description: 'Cool Game',
        ),
      ],
      loadIcon: (_) async => null,
      resolver: DesktopAppResolver(
        caseInsensitivePaths: true,
        readTextFile: (_) async => null,
      ),
    );

void main() {
  testWidgets('Steam: показывает процессы и папку, сохраняет правило',
      (tester) async {
    final split = SplitTunnelController(storage: TestStorage());
    await split.initialize();
    final picker = _picker();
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
      ),
    );
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(DesktopAppRulesSection)),
    )!;
    expect(find.text('Steam'), findsOneWidget);
    expect(find.text('Telegram'), findsOneWidget);

    await tester.tap(find.text('Steam'));
    await tester.pumpAndSettle();

    expect(find.text(l10n.desktopAppsRuleCovers), findsOneWidget);
    expect(find.text('steamwebhelper.exe'), findsOneWidget);
    expect(find.text(l10n.desktopAppsIncludeFolder), findsOneWidget);

    await tester.tap(find.text(l10n.appsPickerActionDirect));
    await tester.pumpAndSettle();

    final rule = split.desktopAppRuleFor(const ['steam.exe']);
    expect(rule, isNotNull);
    expect(rule!.action, RuleAction.direct);
    expect(rule.pattern, contains('steamwebhelper.exe'));
    expect(rule.pathRegex, contains(r'C:\\Steam\\'));
    expect(
      find.text(l10n.routingAppsConfiguredSection.toUpperCase()),
      findsOneWidget,
    );
  });

  testWidgets('переключатель папки снимает маску, поиск ищет по-русски',
      (tester) async {
    final split = SplitTunnelController(storage: TestStorage());
    await split.initialize();
    await split.setDesktopAppRule(
      processNames: const ['steam.exe', 'steamwebhelper.exe'],
      action: RuleAction.direct,
      pathRegex: r'(?i)^(?:C:\\Steam\\)',
    );
    final picker = _picker();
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
      ),
    );
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(DesktopAppRulesSection)),
    )!;

    await tester.tap(find.text('Steam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.desktopAppsIncludeFolder));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.appsPickerActionProxy));
    await tester.pumpAndSettle();

    final rule = split.desktopAppRuleFor(const ['steam.exe'])!;
    expect(rule.action, RuleAction.proxy);
    expect(rule.pathRegex, isNull);

    await tester.enterText(find.byType(TextField), 'телеграм');
    await tester.pumpAndSettle();
    expect(find.text('Telegram'), findsOneWidget);
    expect(find.text('Steam'), findsNothing);
  });

  testWidgets('«Запущенные» показывает игру вне списка установленных',
      (tester) async {
    final split = SplitTunnelController(storage: TestStorage());
    await split.initialize();
    final picker = _picker();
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
      ),
    );
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(DesktopAppRulesSection)),
    )!;

    await tester.tap(find.text(l10n.desktopAppsShowRunning));
    await tester.pumpAndSettle();
    expect(find.text('Cool Game'), findsOneWidget);
    expect(find.text('Steam'), findsNothing);

    await tester.tap(find.text('Cool Game'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.appsPickerActionBlock));
    await tester.pumpAndSettle();

    final rule = split.desktopAppRuleFor(const ['game.exe']);
    expect(rule, isNotNull);
    expect(rule!.action, RuleAction.block);
    expect(rule.pathRegex, contains(r'Game\\'));
  });
}
