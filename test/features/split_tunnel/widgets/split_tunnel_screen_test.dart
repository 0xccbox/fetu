import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/ui_experience_mode.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/screens/split_tunnel_screen.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

void main() {
  Widget buildApp({
    required SplitTunnelController splitController,
    required SettingsController settingsController,
  }) =>
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SplitTunnelController>.value(
            value: splitController,
          ),
          ChangeNotifierProvider<SettingsController>.value(
            value: settingsController,
          ),
        ],
        child: const MaterialApp(
          locale: Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SplitTunnelScreen(),
        ),
      );

  group('SplitTunnelScreen — Simple / Advanced UX', () {
    testWidgets(
        'в простом режиме скрывает FAB, позволяет переключать режимы в 1 тап',
        (tester) async {
      final storage = TestStorage();
      final split = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
      );
      final settings = SettingsController(
        service: SettingsService(storage: storage),
      );
      await settings.setMode(UiExperienceMode.simple);

      await tester.pumpWidget(
        buildApp(splitController: split, settingsController: settings),
      );
      await tester.pumpAndSettle();

      // В простом режиме нет сложного FAB ручного regex/CIDR-диалога.
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Умный доступ'), findsOneWidget);
      expect(find.text('Весь трафик через VPN'), findsOneWidget);
      expect(find.text('Только выбранные'), findsOneWidget);

      await tester.tap(find.text('Только выбранные'));
      await tester.pumpAndSettle();

      expect(split.mode, RoutingMode.selective);

      split.dispose();
      settings.dispose();
    });

    testWidgets('в расширенном режиме показывает FAB и технические бейджи',
        (tester) async {
      final storage = TestStorage();
      final split = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
      );
      final settings = SettingsController(
        service: SettingsService(storage: storage),
      );
      await settings.setMode(UiExperienceMode.advanced);

      await tester.pumpWidget(
        buildApp(splitController: split, settingsController: settings),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FloatingActionButton), findsOneWidget);

      split.dispose();
      settings.dispose();
    });

    testWidgets(
        'быстрая проверка URL показывает маршрут и добавляет сайт в 1 тап',
        (tester) async {
      final storage = TestStorage();
      final split = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
      );
      final settings = SettingsController(
        service: SettingsService(storage: storage),
      );
      await settings.setMode(UiExperienceMode.simple);

      await tester.pumpWidget(
        buildApp(splitController: split, settingsController: settings),
      );
      await tester.pumpAndSettle();

      final listScrollable = find.byType(Scrollable).first;
      final field = find.byType(TextField);
      await tester.scrollUntilVisible(field, 200, scrollable: listScrollable);
      await tester.enterText(field, 'https://example.org/test');
      await tester.pumpAndSettle();

      expect(
        find.textContaining('example.org сейчас идёт через VPN'),
        findsOneWidget,
      );

      final directBtn = find.text('Напрямую');
      await tester.scrollUntilVisible(
        directBtn,
        100,
        scrollable: listScrollable,
      );
      await tester.tap(directBtn);
      await tester.pumpAndSettle();

      expect(
        split.userRules.any((r) => r.pattern == 'example.org'),
        isTrue,
      );

      split.dispose();
      settings.dispose();
    });
  });
}
