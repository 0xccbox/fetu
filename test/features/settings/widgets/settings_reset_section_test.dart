import 'package:fetu/core/di/modules/app_reset_coordinator.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:fetu/features/settings/screens/settings_screen.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

void main() {
  Future<
      ({
        TestStorage storage,
        SettingsController settings,
        ThemeController theme,
        SplitTunnelController split,
        DiagnosticsController diag,
      })> buildControllers() async {
    final storage = TestStorage();
    final settings = SettingsController(
      service: SettingsService(storage: storage),
    );
    await settings.initialize();
    final theme = ThemeController(storage);
    await theme.initialize();
    final split = SplitTunnelController(storage: storage);
    final diag = DiagnosticsController(
      probe: RealDelayProbe(),
      builder: DiagnosticReportBuilder(
        snapshotProvider: () => const DiagnosticSnapshot(
          tunnelMode: 'mock',
          connectionState: vpn.ConnectionState.disconnected,
          activeSplitRules: 0,
          totalSplitRules: 0,
        ),
      ),
      isTunnelActive: () => false,
    );
    return (
      storage: storage,
      settings: settings,
      theme: theme,
      split: split,
      diag: diag,
    );
  }

  testWidgets('SettingsScreen подтверждает полный сброс и возвращает на корень',
      (tester) async {
    final env = await buildControllers();
    await env.settings.setLanguage(AppLanguageMode.en);
    final reset = AppResetCoordinator(
      settings: env.settings,
      theme: env.theme,
      clearAllStorageOverride: env.storage.clear,
      disableAutostartOverride: () async {},
    );
    addTearDown(() {
      reset.dispose();
      env.diag.dispose();
      env.split.dispose();
      env.settings.dispose();
      env.theme.dispose();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsController>.value(value: env.settings),
          ChangeNotifierProvider<ThemeController>.value(value: env.theme),
          ChangeNotifierProvider<SplitTunnelController>.value(value: env.split),
          ChangeNotifierProvider<DiagnosticsController>.value(value: env.diag),
          ChangeNotifierProvider<AppResetCoordinator>.value(value: reset),
        ],
        child: MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  Text(
                    context.watch<SettingsController>().language ==
                            AppLanguageMode.system
                        ? 'FRESH_INSTALL'
                        : 'ONBOARDED',
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsScreen(),
                      ),
                    ),
                    child: const Text('OPEN_SETTINGS'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ONBOARDED'), findsOneWidget);

    await tester.tap(find.text('OPEN_SETTINGS'));
    await tester.pumpAndSettle();

    // Отдельной карточки сброса внизу нет: сброс живёт внутри «Системы».
    expect(find.text('Полный сброс приложения'), findsNothing);
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Система'),
      250,
      scrollable: list,
    );
    await tester.ensureVisible(find.text('Система'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Система'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Полный сброс приложения'),
      250,
      scrollable: list,
    );
    await tester.ensureVisible(find.text('Полный сброс приложения'));
    await tester.pumpAndSettle();

    // Отмена в диалоге не сбрасывает данные.
    await tester.tap(find.text('Полный сброс приложения'));
    await tester.pumpAndSettle();
    expect(find.text('Сбросить Fetu к начальному виду?'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(env.settings.language, AppLanguageMode.en);

    // Подтверждение сносит данные и закрывает экран настроек до корня.
    await tester.tap(find.text('Полный сброс приложения'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сбросить всё'));
    await tester.pumpAndSettle();

    expect(env.settings.language, AppLanguageMode.system);
    expect(find.text('FRESH_INSTALL'), findsOneWidget);
  });

  testWidgets('при ошибке полного сброса показывается понятное уведомление',
      (tester) async {
    final env = await buildControllers();
    await env.settings.setLanguage(AppLanguageMode.en);
    final reset = AppResetCoordinator(
      settings: env.settings,
      theme: env.theme,
      clearAllStorageOverride: () async => throw StateError('storage error'),
    );
    addTearDown(() {
      reset.dispose();
      env.diag.dispose();
      env.split.dispose();
      env.settings.dispose();
      env.theme.dispose();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsController>.value(value: env.settings),
          ChangeNotifierProvider<ThemeController>.value(value: env.theme),
          ChangeNotifierProvider<SplitTunnelController>.value(value: env.split),
          ChangeNotifierProvider<DiagnosticsController>.value(value: env.diag),
          ChangeNotifierProvider<AppResetCoordinator>.value(value: reset),
        ],
        child: const MaterialApp(
          locale: Locale('ru'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Система'),
      250,
      scrollable: list,
    );
    await tester.ensureVisible(find.text('Система'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Система'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Полный сброс приложения'),
      250,
      scrollable: list,
    );
    await tester.ensureVisible(find.text('Полный сброс приложения'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Полный сброс приложения'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сбросить всё'));
    await tester.pumpAndSettle();

    expect(
      find.text('Не удалось полностью сбросить данные. Попробуйте ещё раз.'),
      findsOneWidget,
    );
    expect(env.settings.language, AppLanguageMode.en);
  });
}
