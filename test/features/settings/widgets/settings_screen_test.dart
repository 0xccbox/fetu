// Тесты экрана настроек: короткие названия и капсулы, мини-окна темы,
// языка, режима и маршрутизации (выбор применяется в один тап).

import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/utils/app_version.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/services/background_protection_service.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/settings/controllers/background_protection_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/controllers/shell_access_controller.dart';
import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:fetu/features/settings/models/subscription_auto_update_interval.dart';
import 'package:fetu/features/settings/screens/settings_screen.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/settings/widgets/background_protection_rows.dart';
import 'package:fetu/features/settings/widgets/settings_card.dart';
import 'package:fetu/features/settings/widgets/settings_routing_tile.dart';
import 'package:fetu/features/settings/widgets/settings_value_pill.dart';
import 'package:fetu/features/settings/widgets/shell_access_rows.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/widgets/routing_screen.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

DiagnosticSnapshot _testSnapshot() => const DiagnosticSnapshot(
      tunnelMode: 'mock',
      connectionState: vpn.ConnectionState.connected,
      activeSplitRules: 2,
      totalSplitRules: 2,
    );

/// Набор контроллеров и общий вьюпорт для тестов экрана настроек.
class _Env {
  _Env._(this.storage, this.theme, this.settings, this.split, this.diag);

  final TestStorage storage;
  final ThemeController theme;
  final SettingsController settings;
  final SplitTunnelController split;
  final DiagnosticsController diag;

  static Future<_Env> create() async {
    final storage = TestStorage();
    final theme = ThemeController(storage);
    await theme.initialize();
    final settings = SettingsController(
      service: SettingsService(storage: storage),
    );
    await settings.initialize();
    return _Env._(
      storage,
      theme,
      settings,
      SplitTunnelController(storage: storage),
      DiagnosticsController(
        probe: RealDelayProbe(),
        builder: DiagnosticReportBuilder(snapshotProvider: _testSnapshot),
        isTunnelActive: () => true,
      ),
    );
  }

  Widget app(Widget home) => MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsController>.value(value: settings),
          ChangeNotifierProvider<ThemeController>.value(value: theme),
          ChangeNotifierProvider<SplitTunnelController>.value(value: split),
          ChangeNotifierProvider<DiagnosticsController>.value(value: diag),
        ],
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('ru'), Locale('en')],
          locale: const Locale('ru'),
          home: home,
        ),
      );
}

/// Высокий вьюпорт: ленивый ListView иначе не строит нижние разделы.
void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

/// Раскрывает свёрнутые группы настроек по их заголовкам.
Future<void> _expand(WidgetTester tester, List<String> titles) async {
  for (final title in titles) {
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
  }
}

Future<_Env> _pumpSettings(WidgetTester tester) async {
  final env = await _Env.create();
  _tall(tester);
  await tester.pumpWidget(env.app(const SettingsScreen()));
  await tester.pumpAndSettle();
  return env;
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

  group('SettingsScreen', () {
    testWidgets('показывает короткие названия и значения в капсулах',
        (tester) async {
      await _pumpSettings(tester);

      expect(find.text('Настройки'), findsOneWidget);
      // Экран открывается со свёрнутыми группами: строк внутри ещё нет.
      for (final group in [
        'Внешний вид',
        'Сеть и подключение',
        'Защита и приватность',
        'Помощь и диагностика',
        'О приложении',
      ]) {
        expect(find.text(group), findsOneWidget);
      }
      // Маршрутизация — не группа, а переход на отдельный экран со сводкой.
      expect(find.text('Маршрутизация'), findsOneWidget);
      expect(find.text('Кроме местного'), findsOneWidget);
      expect(find.text('Тема'), findsNothing);
      expect(find.text('Защита от утечек'), findsNothing);
      // Единственная видимая капсула — режим маршрутизации.
      expect(find.byType(SettingsValuePill), findsOneWidget);

      await _expand(tester, [
        'Внешний вид',
        'Сеть и подключение',
        'Защита и приватность',
      ]);

      // Короткие названия рядов и значения-капсулы.
      for (final label in [
        'Тема',
        'Язык',
        'Маршрутизация',
        'DNS и фильтрация',
        'Защита от утечек',
        'Обновление подписок',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Система'), findsOneWidget);
      expect(find.text('Тёмная'), findsOneWidget);
      expect(find.text('От сервиса'), findsOneWidget);
      // У строк «Внешнего вида» есть пояснения, а выбранные значения
      // нейтральные: зелёный цвет остаётся только для защиты/включённых
      // настроек, а не для любого выбора.
      expect(find.text('Светлая, тёмная или как в системе'), findsOneWidget);
      expect(find.text('Язык интерфейса приложения'), findsOneWidget);
      for (final value in ['Тёмная', 'Система']) {
        expect(
          tester
              .widget<SettingsValuePill>(
                find.widgetWithText(SettingsValuePill, value),
              )
              .active,
          isFalse,
        );
      }
      // Капсулы только там, где есть выбор или переход (тема, язык, сплит, DNS, автоподключение, роуминг, автообновление),
      // а переключатели защиты — в единых тумблерах AppSwitch.
      expect(find.byType(SettingsValuePill), findsNWidgets(7));
      // В группе защиты на виду два тумблера: утечки и полная защита.
      expect(find.byType(AppSwitch), findsNWidgets(2));
      // «Помощь и диагностика» всегда на виду.
      expect(find.byIcon(Icons.help_outline_rounded), findsOneWidget);
      expect(
        tester
            .widget<SettingsValuePill>(
              find.widgetWithText(SettingsValuePill, 'Cloudflare'),
            )
            .active,
        isFalse,
      );
    });

    testWidgets(
        'на ТВ заголовок группы показывает рамку фокуса и раскрывается пультом',
        (tester) async {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(() {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic;
      });
      await _pumpSettings(tester);

      final header = find
          .ancestor(
            of: find.text('Внешний вид'),
            matching: find.byType(FocusHighlightBox),
          )
          .first;
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: header, matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).border, isNotNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(find.text('Тема'), findsOneWidget);
    });

    testWidgets('«О приложении» раскрывается на месте, без отдельной шторки',
        (tester) async {
      await _pumpSettings(tester);

      expect(find.text('О приложении'), findsOneWidget);
      expect(find.textContaining('Fetu · v'), findsOneWidget);

      await tester.tap(find.text('О приложении'));
      await tester.pumpAndSettle();

      final l10n =
          AppLocalizations.of(tester.element(find.byType(SettingsScreen)))!;
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Условия использования'), findsOneWidget);
      expect(find.text('Политика конфиденциальности'), findsOneWidget);
      expect(find.text('Проверить обновления'), findsOneWidget);
      expect(find.text('Что видит Fetu'), findsOneWidget);
      expect(find.text('Технические сведения'), findsOneWidget);
      expect(
        find.text(l10n.settingsVersion(AppVersionResolver.fullVersion)),
        findsOneWidget,
      );

      // «Что видит Fetu» — вложенное раскрытие в той же карточке, не шторка.
      await tester.ensureVisible(find.text('Что видит Fetu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Что видит Fetu'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text(l10n.settingsFactsTelemetryTitle), findsOneWidget);
      expect(find.text(l10n.settingsFactsTelemetryValue), findsOneWidget);
      expect(find.text(l10n.settingsFactsStoredTitle), findsOneWidget);

      // Технические сведения (ядро и протоколы) — тоже на месте.
      await tester.ensureVisible(find.text('Технические сведения'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Технические сведения'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.settingsAboutCoreTitle), findsOneWidget);
      expect(find.text(l10n.settingsAboutProtocolsTitle), findsOneWidget);
    });

    testWidgets('тема переключается в мини-окне', (tester) async {
      final env = await _pumpSettings(tester);
      await _expand(tester, ['Внешний вид']);

      await tester.tap(find.text('Тема'));
      await tester.pumpAndSettle();
      // Тёмная — и в капсуле, и в окне.
      expect(find.text('Светлая'), findsOneWidget);
      expect(find.text('Тёмная'), findsNWidgets(2));

      await tester.tap(find.text('Светлая'));
      await tester.pumpAndSettle();
      expect(env.theme.themeMode, AppThemeMode.light);
      expect(find.text('Тёмная'), findsNothing);

      await tester.tap(find.text('Тема'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Тёмная'));
      await tester.pumpAndSettle();
      expect(env.theme.themeMode, AppThemeMode.dark);
    });

    testWidgets('язык переключается и сохраняется', (tester) async {
      final env = await _pumpSettings(tester);
      await _expand(tester, ['Внешний вид']);

      await tester.tap(find.text('Язык'));
      await tester.pumpAndSettle();
      expect(find.text('Система'), findsNWidgets(2));
      expect(find.text('Английский'), findsOneWidget);

      await tester.tap(find.text('Английский'));
      await tester.pumpAndSettle();
      expect(env.settings.language, AppLanguageMode.en);
      expect(await env.storage.read(key: 'fetu.settings.ui_language'), 'en');
    });

    testWidgets('маршрутизация открывается отдельным экраном в 1 тап',
        (tester) async {
      final env = await _pumpSettings(tester);

      await tester.tap(find.text('Маршрутизация'));
      await tester.pumpAndSettle();

      expect(find.byType(RoutingScreen), findsOneWidget);
      expect(find.text('Всё через VPN'), findsOneWidget);
      expect(find.text('Всё, кроме местного'), findsOneWidget);
      expect(find.text('Только выбранное'), findsOneWidget);

      await tester.tap(find.text('Всё через VPN'));
      await tester.pumpAndSettle();
      expect(env.split.mode, RoutingMode.global);

      // Назад в настройки: капсула показывает новый режим, без дубля в тексте.
      Navigator.of(tester.element(find.byType(RoutingScreen))).pop();
      await tester.pumpAndSettle();
      final pill = tester.widget<SettingsValuePill>(
        find.widgetWithText(SettingsValuePill, 'Всё'),
      );
      expect(pill.label, 'Всё');
      expect(pill.active, isFalse);
      expect(find.text('Всё через VPN'), findsNothing);
    });

    testWidgets('интервал автообновления подписок выбирается и сохраняется',
        (tester) async {
      final env = await _pumpSettings(tester);
      await _expand(tester, ['Сеть и подключение']);

      await tester.tap(find.text('Обновление подписок'));
      await tester.pumpAndSettle();

      expect(find.text('Как у сервиса (Авто)'), findsOneWidget);
      expect(find.text('Каждые 6 часов'), findsOneWidget);

      await tester.tap(find.text('Каждые 6 часов'));
      await tester.pumpAndSettle();

      expect(
        env.settings.subscriptionAutoUpdate,
        SubscriptionAutoUpdateInterval.hours6,
      );
      expect(
        await env.storage.read(key: 'fetu.settings.subscription_auto_update'),
        '6h',
      );
      expect(find.text('6 ч'), findsOneWidget);
    });

    testWidgets('«Помощь и диагностика» раскрывает диагностику на месте',
        (tester) async {
      await _pumpSettings(tester);

      expect(find.text('Ключи доступа (vpn://)'), findsNothing);
      await _expand(tester, ['Помощь и диагностика']);

      // Отдельной шторки нет: блоки диагностики появились в самой группе.
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Проверка соединения'), findsOneWidget);
      expect(find.text('Состояние туннеля'), findsOneWidget);
      expect(find.text('Диагностический отчёт'), findsOneWidget);
      expect(find.text('Журнал событий'), findsOneWidget);
      expect(find.text('Показать текст отчёта'), findsOneWidget);
      expect(find.text('Скопировать'), findsOneWidget);
      expect(find.text('Поделиться'), findsOneWidget);
      expect(find.text('Копировать лог'), findsOneWidget);
      expect(find.text('Обновить лог'), findsOneWidget);
      expect(find.text('DEVELOPER_META'), findsNothing);
    });
  });

  group('ShellAccessRows', () {
    testWidgets('уведомления нажимаются даже когда уже включены',
        (tester) async {
      const channel = MethodChannel('test/shell-rows-widget');
      final calls = <String>[];
      var tileAdded = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'areNotificationsEnabled' => true,
          'isQuickTileAdded' => tileAdded,
          'requestOrOpenNotificationSettings' => true,
          'requestAddQuickTile' => 'added',
          _ => null,
        };
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final env = await _Env.create();
      final controller = ShellAccessController(
        shell: AndroidShellChannel(channel: channel),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        env.app(
          Scaffold(
            body: SettingsCard(
              child: ShellAccessRows(
                divider: const Divider(height: 1),
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Включены'), findsOneWidget);
      await tester.tap(find.text('Уведомления'));
      await tester.pumpAndSettle();
      expect(calls, contains('requestOrOpenNotificationSettings'));

      tileAdded = true;
      await tester.tap(find.text('Плитка в шторке'));
      await tester.pumpAndSettle();
      expect(calls, contains('requestAddQuickTile'));
      expect(find.text('Добавлена'), findsOneWidget);
    });
  });

  group('BackgroundProtectionRows', () {
    testWidgets(
        'скрывает автозапуск без поддержки и в один тап включает батарею',
        (tester) async {
      const channel = MethodChannel('test/bg-rows-widget');
      final calls = <String>[];
      var ignored = false;
      var hasAutostart = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'isIgnoringBatteryOptimizations' => ignored,
          'hasVendorAutostartSettings' => hasAutostart,
          'requestIgnoreBatteryOptimizations' => true,
          'openAppBatterySettings' => true,
          _ => null,
        };
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final env = await _Env.create();
      final controller = BackgroundProtectionController(
        service: BackgroundProtectionService(channel: channel),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        env.app(
          Scaffold(
            body: SettingsCard(
              child: BackgroundProtectionRows(
                divider: const Divider(height: 1),
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Энергосбережение'), findsOneWidget);
      expect(find.text('Включить'), findsOneWidget);
      expect(find.text('Автозапуск'), findsNothing);

      ignored = true;
      await tester.tap(find.text('Энергосбережение'));
      await tester.pumpAndSettle();
      expect(calls, contains('requestIgnoreBatteryOptimizations'));
      expect(find.text('Защищено'), findsOneWidget);

      // Когда защита уже включена, тап открывает мини-окно со статусом и кнопкой.
      await tester.tap(find.text('Энергосбережение'));
      await tester.pumpAndSettle();
      expect(find.text('Настройки батареи'), findsOneWidget);
      await tester.tap(find.text('Настройки батареи'));
      await tester.pumpAndSettle();
      expect(calls, contains('openAppBatterySettings'));

      // Если на устройстве есть вендорский автозапуск — строка появляется.
      hasAutostart = true;
      await controller.refresh();
      await tester.pumpAndSettle();
      expect(find.text('Автозапуск'), findsOneWidget);
      await tester.tap(find.text('Автозапуск'));
      await tester.pumpAndSettle();
      expect(calls, contains('openVendorAutostartSettings'));
    });
  });

  group('SettingsRoutingTile', () {
    testWidgets(
        'показывает общий подзаголовок и режим в нейтральной капсуле без дубля',
        (tester) async {
      final env = await _Env.create();
      addTearDown(() => env.split.dispose());
      await env.split.initialize();
      await env.split.setAppRule('com.android.chrome', RuleAction.direct);
      await env.split.addRule(
        type: RuleType.domainSuffix,
        pattern: 'vk.com',
        action: RuleAction.direct,
      );

      await tester.pumpWidget(
        env.app(
          const Scaffold(
            body: SettingsCard(child: SettingsRoutingTile()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Что идёт через VPN, а что напрямую'),
        findsOneWidget,
      );
      final pill = tester.widget<SettingsValuePill>(
        find.byType(SettingsValuePill),
      );
      expect(pill.label, 'Кроме местного');
      expect(pill.active, isFalse);
      expect(find.textContaining('Исключений:'), findsNothing);
      expect(find.textContaining('Кроме местного ·'), findsNothing);
    });

    testWidgets('при строгой изоляции показывает режим Всё и зелёную капсулу',
        (tester) async {
      final env = await _Env.create();
      addTearDown(() => env.split.dispose());
      await env.split.initialize();
      await env.split.setRoutingMode(RoutingMode.selective);
      await env.split.addRule(
        type: RuleType.domainSuffix,
        pattern: 'example.com',
        action: RuleAction.direct,
      );
      await env.split.addRule(
        type: RuleType.domainSuffix,
        pattern: 'ads.example.com',
        action: RuleAction.block,
      );
      await env.settings.setStrictIsolationEnabled(true);

      await tester.pumpWidget(
        env.app(
          const Scaffold(
            body: SettingsCard(child: SettingsRoutingTile()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final pill = tester.widget<SettingsValuePill>(
        find.byType(SettingsValuePill),
      );
      expect(pill.label, 'Всё');
      expect(pill.active, isTrue);
      expect(find.text('Выбранное'), findsNothing);
      expect(find.textContaining('Исключений:'), findsNothing);
    });
  });
}
