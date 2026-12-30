/// UI выбора «Через сервер…» у приложения Android: вложенный список серверов,
/// недоступный узел не выбирается, строгая защита отключает выбор.
library;

import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/features/split_tunnel/models/exit_server_option.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/widgets/app_picker_tile.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _app = InstalledAppInfo(
  packageName: 'com.example.bank',
  label: 'Банк',
  isSystem: false,
);

const _servers = [
  ExitServerOption(id: 'us-1', name: 'Pinned US', countryCode: 'US'),
  ExitServerOption(id: 'de-1', name: 'Pinned DE', countryCode: 'DE'),
  ExitServerOption(
    id: 'module-1',
    name: 'Module',
    countryCode: 'NL',
    unavailableReason: 'unsupported_protocol',
  ),
];

Widget _host(Widget child) => MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('меню показывает «Через сервер…», выбор сервера отдаёт id',
      (tester) async {
    RuleAction? pickedAction;
    String? pickedExit;
    await tester.pumpWidget(
      _host(
        AppPickerTile(
          app: _app,
          action: null,
          loadIcon: (_) async => null,
          routingMode: RoutingMode.global,
          availableServers: _servers,
          onSelected: (action, {String? exitServerId}) {
            pickedAction = action;
            pickedExit = exitServerId;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(AppPickerTile));
    await tester.pumpAndSettle();
    expect(find.text('Через сервер…'), findsOneWidget);
    expect(find.text('Блок'), findsWidgets);

    await tester.tap(find.text('Через сервер…'));
    await tester.pumpAndSettle();
    expect(find.text('Через какой сервер?'), findsOneWidget);
    expect(find.text('Pinned US'), findsOneWidget);
    expect(find.text('Pinned DE'), findsOneWidget);

    await tester.tap(find.text('Pinned DE'));
    await tester.pumpAndSettle();
    expect(pickedAction, RuleAction.server);
    expect(pickedExit, 'de-1');
  });

  testWidgets('недоступный сервер не выбирается', (tester) async {
    String? pickedExit = 'untouched';
    await tester.pumpWidget(
      _host(
        AppPickerTile(
          app: _app,
          action: RuleAction.server,
          exitServerId: 'us-1',
          loadIcon: (_) async => null,
          routingMode: RoutingMode.global,
          availableServers: _servers,
          onSelected: (action, {String? exitServerId}) {
            pickedExit = exitServerId;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pinned US'), findsWidgets);

    await tester.tap(find.byType(AppPickerTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Через сервер…').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Module'));
    await tester.pumpAndSettle();
    expect(pickedExit, 'untouched', reason: 'недоступный вариант не кликается');
  });

  testWidgets('в строгой защите пункт сервера отключён', (tester) async {
    await tester.pumpWidget(
      _host(
        AppPickerTile(
          app: _app,
          action: null,
          loadIcon: (_) async => null,
          routingMode: RoutingMode.global,
          strictIsolation: true,
          availableServers: _servers,
          onSelected: (action, {String? exitServerId}) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AppPickerTile));
    await tester.pumpAndSettle();
    expect(find.text('Через сервер…'), findsOneWidget);
    await tester.tap(find.text('Через сервер…'));
    await tester.pumpAndSettle();
    // Второй список не открылся.
    expect(find.text('Через какой сервер?'), findsNothing);
  });

  testWidgets('правило с пропавшим сервером показывает предупреждение',
      (tester) async {
    await tester.pumpWidget(
      _host(
        AppPickerTile(
          app: _app,
          action: RuleAction.server,
          exitServerId: 'gone-1',
          loadIcon: (_) async => null,
          routingMode: RoutingMode.global,
          availableServers: _servers,
          onSelected: (action, {String? exitServerId}) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Сервер недоступен'), findsWidgets);
    expect(find.textContaining('ждёт'), findsWidgets);
  });
}
