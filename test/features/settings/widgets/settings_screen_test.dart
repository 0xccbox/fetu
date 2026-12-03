import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:fetu/features/settings/models/ui_experience_mode.dart';
import 'package:fetu/features/settings/screens/settings_screen.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/settings/widgets/settings_language_segmented_row.dart';
import 'package:fetu/features/settings/widgets/settings_theme_segmented_row.dart';
import 'package:fetu/features/settings/widgets/settings_value_pill.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

DiagnosticSnapshot _testSnapshot() => const DiagnosticSnapshot(
      uiMode: UiExperienceMode.advanced,
      tunnelMode: 'mock',
      connectionState: vpn.ConnectionState.connected,
      activeSplitRules: 2,
      totalSplitRules: 2,
    );

Widget _buildWrapper({
  required Widget child,
  required SettingsController settingsCtrl,
  required ThemeController themeCtrl,
  required SplitTunnelController splitCtrl,
  required DiagnosticsController diagCtrl,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<SettingsController>.value(value: settingsCtrl),
      ChangeNotifierProvider<ThemeController>.value(value: themeCtrl),
      ChangeNotifierProvider<SplitTunnelController>.value(value: splitCtrl),
      ChangeNotifierProvider<DiagnosticsController>.value(value: diagCtrl),
    ],
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ru')],
      locale: const Locale('ru'),
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SettingsValuePill', () {
    testWidgets('рендерит метку и реагирует на нажатие', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsValuePill(
              label: 'Тестовое значение',
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Тестовое значение'), findsOneWidget);
      await tester.tap(find.byType(SettingsValuePill));
      expect(tapped, isTrue);
    });
  });

  group('SettingsThemeSegmentedRow', () {
    testWidgets('переключает тему оформления в контроллере', (tester) async {
      final storage = TestStorage();
      final themeCtrl = ThemeController(storage);
      await themeCtrl.initialize();

      final settingsCtrl = SettingsController(
        service: SettingsService(storage: storage),
      );
      await settingsCtrl.initialize();

      final splitCtrl = SplitTunnelController(storage: storage);
      final diagCtrl = DiagnosticsController(
        probe: RealDelayProbe(),
        builder: DiagnosticReportBuilder(snapshotProvider: _testSnapshot),
        isTunnelActive: () => true,
      );

      await tester.pumpWidget(
        _buildWrapper(
          child: const Scaffold(body: SettingsThemeSegmentedRow()),
          settingsCtrl: settingsCtrl,
          themeCtrl: themeCtrl,
          splitCtrl: splitCtrl,
          diagCtrl: diagCtrl,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Тема оформления'), findsOneWidget);
      expect(find.text('Светлая'), findsOneWidget);
      expect(find.text('Тёмная'), findsOneWidget);
      expect(find.text('Системная'), findsOneWidget);

      // Переключаем на Светлую тему
      await tester.tap(find.text('Светлая'));
      await tester.pumpAndSettle();
      expect(themeCtrl.themeMode, AppThemeMode.light);

      // Переключаем на Тёмную тему
      await tester.tap(find.text('Тёмная'));
      await tester.pumpAndSettle();
      expect(themeCtrl.themeMode, AppThemeMode.dark);
    });
  });

  group('SettingsLanguageSegmentedRow', () {
    testWidgets('переключает язык и сохраняет выбор', (tester) async {
      final storage = TestStorage();
      final themeCtrl = ThemeController(storage);
      await themeCtrl.initialize();

      final settingsCtrl = SettingsController(
        service: SettingsService(storage: storage),
      );
      await settingsCtrl.initialize();

      final splitCtrl = SplitTunnelController(storage: storage);
      final diagCtrl = DiagnosticsController(
        probe: RealDelayProbe(),
        builder: DiagnosticReportBuilder(snapshotProvider: _testSnapshot),
        isTunnelActive: () => true,
      );

      await tester.pumpWidget(
        _buildWrapper(
          child: const Scaffold(body: SettingsLanguageSegmentedRow()),
          settingsCtrl: settingsCtrl,
          themeCtrl: themeCtrl,
          splitCtrl: splitCtrl,
          diagCtrl: diagCtrl,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Язык интерфейса'), findsOneWidget);
      expect(find.text('Система'), findsOneWidget);
      expect(find.text('Русский'), findsOneWidget);
      expect(find.text('Английский'), findsOneWidget);

      await tester.tap(find.text('Английский'));
      await tester.pumpAndSettle();
      expect(settingsCtrl.language, AppLanguageMode.en);
      expect(await storage.read(key: 'fetu.settings.ui_language'), 'en');

      await tester.tap(find.text('Русский'));
      await tester.pumpAndSettle();
      expect(settingsCtrl.language, AppLanguageMode.ru);

      await tester.tap(find.text('Система'));
      await tester.pumpAndSettle();
      expect(settingsCtrl.language, AppLanguageMode.system);
    });
  });

  group('SettingsScreen', () {
    testWidgets(
        'рендерит основные разделы без стрелок › и открывает шторку режима',
        (tester) async {
      final storage = TestStorage();
      final themeCtrl = ThemeController(storage);
      await themeCtrl.initialize();

      final settingsCtrl = SettingsController(
        service: SettingsService(storage: storage),
      );
      await settingsCtrl.initialize();
      await settingsCtrl.setMode(UiExperienceMode.simple);

      final splitCtrl = SplitTunnelController(storage: storage);
      final diagCtrl = DiagnosticsController(
        probe: RealDelayProbe(),
        builder: DiagnosticReportBuilder(snapshotProvider: _testSnapshot),
        isTunnelActive: () => true,
      );

      // Высокий вьюпорт: с переключателем языка экран стал длиннее,
      // и ленивый ListView иначе не строит нижний раздел.
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        _buildWrapper(
          child: const SettingsScreen(),
          settingsCtrl: settingsCtrl,
          themeCtrl: themeCtrl,
          splitCtrl: splitCtrl,
          diagCtrl: diagCtrl,
        ),
      );
      await tester.pumpAndSettle();

      // Заголовок экрана
      expect(find.text('Настройки'), findsOneWidget);

      // Разделы
      expect(find.text('ВНЕШНИЙ ВИД И ИНТЕРФЕЙС'), findsOneWidget);
      expect(find.text('СЕТЬ И ПРАВИЛА'), findsOneWidget);
      expect(find.text('О ПРИЛОЖЕНИИ'), findsOneWidget);

      // Проверяем наличие капсулы режима «Простой режим»
      expect(find.text('Простой режим'), findsOneWidget);

      // Переключатель языка в том же блоке, что и тема
      expect(find.text('Язык интерфейса'), findsOneWidget);
      expect(find.text('Русский'), findsOneWidget);
      expect(find.text('Английский'), findsOneWidget);

      // Тапаем по ряду режима -> открывается шторка
      await tester.tap(find.text('Режим интерфейса'));
      await tester.pumpAndSettle();

      // В шторке есть варианты «Простой режим» и «Расширенный режим»
      expect(find.text('Расширенный режим'), findsOneWidget);

      // Переключаем на «Расширенный режим» в шторке
      await tester.tap(find.text('Расширенный режим'));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      expect(settingsCtrl.mode, UiExperienceMode.advanced);
    });
  });
}
