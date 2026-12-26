// Тесты единого экрана «Маршрутизация» (RoutingScreen):
// режимы, вкладки, честная строгая изоляция, единая карточка провайдера
// (и авто/ручной выбор среди нескольких), готовые геобазы с кнопкой
// скачивания, свои .srs-ссылки и обход домашней сети.

import 'package:fetu/core/di/modules/protection_template_controller.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/controllers/app_picker_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/provider_routing_profile.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_set_source_spec.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/widgets/app_rules_section.dart';
import 'package:fetu/features/split_tunnel/widgets/routing_screen.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

const _providerPack = RoutingPack(
  id: 'provider:ru_direct',
  title: 'Россия напрямую',
  action: RuleAction.direct,
  category: RoutingPackCategory.regionalDirect,
  source: RoutingPackSource.provider,
  ruleSetUrls: ['https://example.org/ru.srs'],
  enabledByDefault: true,
);

const _providerBPack = RoutingPack(
  id: 'provider:x2-unblock',
  title: 'Обход Б',
  action: RuleAction.proxy,
  category: RoutingPackCategory.unblockProxy,
  source: RoutingPackSource.provider,
  ruleSetUrls: ['https://example.org/b.srs'],
  enabledByDefault: true,
);

void main() {
  Future<({SplitTunnelController split, SettingsController settings})>
      pumpScreen(
    WidgetTester tester, {
    OnSyncGeoRuleSets? onSyncGeoRuleSets,
    OnInvalidateGeoRuleSet? onInvalidateGeoRuleSet,
    OnRefreshProviderRuleSets? onRefreshProviderRuleSets,
    OnRemoveProviderRuleSets? onRemoveProviderRuleSets,
    bool strictIsolation = false,
  }) async {
    final KeyValueStorage storage = TestStorage();
    final settings =
        SettingsController(service: SettingsService(storage: storage));
    await settings.initialize();
    if (strictIsolation) {
      await settings.setStrictIsolationEnabled(true);
    }
    final split = SplitTunnelController(
      storage: storage,
      initialRegionCode: 'RU',
      onSyncGeoRuleSets: onSyncGeoRuleSets,
      onInvalidateGeoRuleSet: onInvalidateGeoRuleSet,
      onRefreshProviderRuleSets: onRefreshProviderRuleSets,
      onRemoveProviderRuleSets: onRemoveProviderRuleSets,
    );
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      split.dispose();
      settings.dispose();
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SplitTunnelController>.value(value: split),
          ChangeNotifierProvider<SettingsController>.value(value: settings),
        ],
        child: const MaterialApp(
          locale: Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RoutingScreen(showAppsOverride: false),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (split: split, settings: settings);
  }

  Future<void> openLists(WidgetTester tester) async {
    await tester.tap(find.text('Списки'));
    await tester.pumpAndSettle();
  }

  group('RoutingScreen — единый экран маршрутизации', () {
    testWidgets('режимы названы понятно и переключаются в 1 тап',
        (tester) async {
      final res = await pumpScreen(tester);

      expect(find.text('Что идёт через VPN?'.toUpperCase()), findsOneWidget);
      expect(find.text('Всё через VPN'), findsOneWidget);
      expect(find.text('Всё, кроме местного'), findsOneWidget);
      expect(find.text('Только выбранное'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);

      await tester.tap(find.text('Только выбранное'));
      await tester.pumpAndSettle();
      expect(res.split.mode, RoutingMode.selective);
    });

    testWidgets('при строгой изоляции баннер скрыт, а обходы заблокированы',
        (tester) async {
      await pumpScreen(tester, strictIsolation: true);

      expect(find.text('Строгая защита активна'), findsNothing);

      await openLists(tester);
      // В режиме «Всё через VPN»/строгой изоляции обходные базы и домашняя сеть не показаны.
      expect(find.text('Блокировка рекламы и трекеров'), findsNothing);
      expect(find.text('Домашняя сеть напрямую'), findsNothing);
      expect(find.text('Сайты и банки (Россия) — напрямую'), findsNothing);
    });

    testWidgets(
        'при строгой изоляции выбор режима переключает режим и снимает полную защиту',
        (tester) async {
      final res = await pumpScreen(tester, strictIsolation: true);

      await tester.tap(find.text('Только выбранное'));
      await tester.pumpAndSettle();
      expect(res.split.mode, RoutingMode.selective);
      expect(res.settings.strictIsolationEnabled, isFalse);

      // Возврат в строгую защиту и выбор «Всё, кроме местного» тоже работает.
      await res.settings.setStrictIsolationEnabled(true);
      await tester.pumpAndSettle();
      expect(find.text('Строгая защита активна'), findsNothing);
      await tester.tap(find.text('Всё, кроме местного'));
      await tester.pumpAndSettle();
      expect(res.split.mode, RoutingMode.smart);
      expect(res.settings.strictIsolationEnabled, isFalse);
    });

    testWidgets(
        'при зарегистрированном ProtectionTemplateController снятие строгой защиты идёт через него',
        (tester) async {
      final res = await pumpScreen(tester, strictIsolation: true);
      final templates = ProtectionTemplateController(
        settings: res.settings,
        splitTunnel: res.split,
        isTunnelActive: () => false,
      );
      if (sl.isRegistered<ProtectionTemplateController>()) {
        await sl.unregister<ProtectionTemplateController>();
      }
      sl.registerSingleton<ProtectionTemplateController>(templates);
      addTearDown(() async {
        if (sl.isRegistered<ProtectionTemplateController>()) {
          await sl.unregister<ProtectionTemplateController>();
        }
        templates.dispose();
      });

      await tester.tap(find.text('Только выбранное'));
      await tester.pumpAndSettle();
      expect(res.split.mode, RoutingMode.selective);
      expect(res.settings.strictIsolationEnabled, isFalse);
    });

    testWidgets('вкладки без Android: только «Сайты» и «Списки»',
        (tester) async {
      await pumpScreen(tester);

      expect(find.text('Приложения'), findsNothing);
      expect(find.text('Сайты'), findsOneWidget);
      expect(find.text('Списки'), findsOneWidget);
    });

    testWidgets('подсказка вкладки «Сайты» зависит от режима', (tester) async {
      final res = await pumpScreen(tester);

      expect(
        find.textContaining('Проверьте сайт или добавьте своё правило'),
        findsOneWidget,
      );
      await res.split.setRoutingMode(RoutingMode.selective);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Добавьте сайты, которые должны идти через VPN'),
        findsOneWidget,
      );
    });

    testWidgets(
        '«Списки» без дублей показывают файлы и источники GitHub-списков',
        (tester) async {
      final res = await pumpScreen(tester);
      await openLists(tester);

      // Страны, реклама и дублирующая карточка региона удалены из UI.
      expect(find.text('Ваша страна'), findsNothing);
      expect(find.text('Блокировка рекламы и трекеров'), findsNothing);
      expect(find.text('Домашняя сеть напрямую'), findsNothing);
      expect(find.text('Сайты и банки (Россия) — напрямую'), findsNothing);
      // В умном режиме регионом управляет единый переключатель вверху,
      // поэтому второго списка геобаз нет.
      expect(find.text('ГОТОВЫЕ СПИСКИ · GITHUB'), findsNothing);
      expect(
        find.text('Недоступные напрямую ресурсы — через VPN'),
        findsNothing,
      );
      expect(find.text('AI-сервисы — через VPN'), findsNothing);
      expect(find.text('Видео и соцсети — через VPN'), findsNothing);

      // Только выбранное: сервисы «через VPN» и конкретные имена файлов.
      await res.split.setRoutingMode(RoutingMode.selective);
      await tester.pumpAndSettle();
      expect(find.text('ГОТОВЫЕ СПИСКИ · GITHUB'), findsOneWidget);
      expect(
        find.text('Недоступные напрямую ресурсы — через VPN'),
        findsOneWidget,
      );
      expect(find.textContaining('geosite-ru-blocked.srs'), findsOneWidget);
      expect(
        find.textContaining('runetfreedom/russia-v2ray-rules-dat'),
        findsOneWidget,
      );
      expect(find.text('AI-сервисы — через VPN'), findsOneWidget);
      expect(find.text('Видео и соцсети — через VPN'), findsOneWidget);
      expect(find.text('Сайты и банки (Россия) — напрямую'), findsNothing);

      // Всё через VPN: блок готовых списков не мешается под руками.
      await res.split.setRoutingMode(RoutingMode.global);
      await tester.pumpAndSettle();
      expect(find.text('ГОТОВЫЕ СПИСКИ · GITHUB'), findsNothing);
      expect(find.text('AI-сервисы — через VPN'), findsNothing);
    });

    testWidgets(
        'провайдер показан плоской карточкой с ручным обновлением и удалением',
        (tester) async {
      String? refreshedId;
      String? removedId;
      late SplitTunnelController split;
      final res = await pumpScreen(
        tester,
        onRefreshProviderRuleSets: (id) async {
          refreshedId = id;
        },
        onRemoveProviderRuleSets: (id) async {
          removedId = id;
          split.syncProviderState(
            providerPacks: const [],
            providerProfiles: const [],
          );
        },
      );
      split = res.split;
      await openLists(tester);
      split.syncProviderState(
        providerName: 'Демо-провайдер',
        providerPacks: const [_providerPack],
        providerProfiles: const [
          ProviderRoutingProfile(
            id: 'sub_demo',
            name: 'Демо-провайдер',
            packs: [_providerPack],
            isPrimary: true,
            isActiveForRouting: true,
          ),
        ],
        statuses: const {'provider:ru_direct': PackSyncStatus.ready},
      );
      await tester.pumpAndSettle();

      expect(find.text('ПРАВИЛА СЕРВИСОВ'), findsOneWidget);
      expect(find.text('Демо-провайдер'), findsOneWidget);
      expect(find.text('Список готов и используется'), findsOneWidget);
      // Аккордеон «Что внутри» полностью убран.
      expect(find.textContaining('Что внутри'), findsNothing);
      expect(find.text('Россия напрямую'), findsNothing);

      await tester.tap(find.byTooltip('Действия').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Обновить'));
      await tester.pumpAndSettle();
      expect(refreshedId, 'sub_demo');

      await tester.tap(find.byTooltip('Действия').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Удалить список'));
      await tester.pumpAndSettle();
      expect(removedId, 'sub_demo');
      expect(find.text('Демо-провайдер'), findsNothing);
    });

    testWidgets('несколько провайдеров: режим Авто и ручной выбор провайдера',
        (tester) async {
      final res = await pumpScreen(tester);
      await openLists(tester);
      res.split.syncProviderState(
        providerName: 'Сервис А',
        providerPacks: const [_providerPack],
        providerProfiles: const [
          ProviderRoutingProfile(
            id: 'sub_a',
            name: 'Сервис А',
            packs: [_providerPack],
            isPrimary: true,
            isConnectedOwner: true,
            isActiveForRouting: true,
          ),
          ProviderRoutingProfile(
            id: 'sub_b',
            name: 'Сервис Б',
            packs: [_providerBPack],
          ),
        ],
      );
      await tester.pumpAndSettle();

      expect(find.text('Авто (по активному VPN)'), findsOneWidget);
      expect(find.text('Сейчас работают правила: Сервис А'), findsOneWidget);
      expect(find.text('Выбрать'), findsOneWidget);

      await tester.tap(find.text('Выбрать'));
      await tester.pumpAndSettle();
      expect(res.split.selectedProviderId, 'sub_b');
    });

    testWidgets(
        'готовый список скачивается компактно, переключается и удаляется из меню',
        (tester) async {
      var calls = 0;
      String? invalidatedId;
      final res = await pumpScreen(
        tester,
        onSyncGeoRuleSets: (specs, {cacheOnly = false}) async {
          if (cacheOnly) return RuleSetBatchSyncResult.empty;
          calls++;
          return RuleSetBatchSyncResult(
            ruleSetRefs: {
              for (final s in specs)
                s.id: LocalRuleSetRef(
                  tag: s.id,
                  path: '/tmp/${s.id}.srs',
                  action: s.action,
                  isIpOnly: s.isIpOnly,
                ),
            },
            statuses: {for (final s in specs) s.id: PackSyncStatus.ready},
            sizesKb: {for (final s in specs) s.id: 12},
          );
        },
        onInvalidateGeoRuleSet: (id, _) async {
          invalidatedId = id;
        },
      );
      await res.split.setRoutingMode(RoutingMode.selective);
      await openLists(tester);

      expect(find.text('Встроенный запас'), findsNothing);
      expect(find.text('Геофайл готов'), findsNothing);
      // Больших кнопок «Скачать все» / «Обновить все» больше нет.
      expect(find.text('Скачать все'), findsNothing);
      expect(find.text('Обновить все'), findsNothing);
      expect(find.text('ГОТОВЫЕ СПИСКИ · GITHUB'), findsOneWidget);
      expect(
        find.text('Недоступные напрямую ресурсы — через VPN'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.download_rounded), findsWidgets);

      await tester.tap(find.byTooltip('Скачать').first);
      await tester.pumpAndSettle();

      expect(calls, 1);
      expect(find.textContaining('Скачано · 24 КБ'), findsOneWidget);

      // Удаление скачанного списка через компактное меню чистит кэш.
      await tester.tap(find.byTooltip('Действия').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Удалить'));
      await tester.pumpAndSettle();
      expect(invalidatedId, isNotNull);
      expect(find.byIcon(Icons.download_rounded), findsWidgets);
      expect(find.textContaining('Скачано'), findsNothing);
    });

    testWidgets('сайт проверяется и настраивается через единое меню выбора',
        (tester) async {
      final res = await pumpScreen(tester);

      // Без ввода поиска виден каталог популярных сайтов.
      expect(find.text('ПОПУЛЯРНЫЕ САЙТЫ'), findsOneWidget);
      expect(find.text('YouTube'), findsOneWidget);
      expect(find.text('СберБанк'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'https://example.org/x');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('example.org сейчас идёт через VPN'),
        findsOneWidget,
      );

      // Нажимаем на строку сайта → открывается единое меню как у приложений.
      await tester.tap(find.text('example.org').first);
      await tester.pumpAndSettle();
      expect(find.text('По режиму'), findsWidgets);
      expect(find.text('Блок'), findsWidgets);

      await tester.tap(find.text('Напрямую'));
      await tester.pumpAndSettle();

      expect(
        res.split.userRules.any(
          (r) => r.pattern == 'example.org' && r.action == RuleAction.direct,
        ),
        isTrue,
      );
      expect(find.text('НАСТРОЕННЫЕ'), findsOneWidget);
      expect(find.text('example.org'), findsOneWidget);

      // Повторный тап позволяет сбросить через «По режиму».
      await tester.tap(find.text('example.org').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('По режиму').first);
      await tester.pumpAndSettle();
      expect(
        res.split.userRules.any((r) => r.pattern == 'example.org'),
        isFalse,
      );
    });

    testWidgets('CIDR из поля сайта показывается и добавляется как ip_cidr',
        (tester) async {
      final res = await pumpScreen(tester);

      await tester.enterText(find.byType(TextField), '10.20.0.0/16');
      await tester.pumpAndSettle();
      final tile = find.byKey(const ValueKey('custom:10.20.0.0/16'));
      expect(tile, findsOneWidget);

      await tester.tap(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Напрямую'));
      await tester.pumpAndSettle();

      expect(
        res.split.userRules.any(
          (r) =>
              r.type == RuleType.ipCidr &&
              r.pattern == '10.20.0.0/16' &&
              r.action == RuleAction.direct,
        ),
        isTrue,
      );
    });

    testWidgets(
        'каталог сайтов ищет по опечаткам (.туп), раскладке (c,th) и группирует CDN',
        (tester) async {
      final res = await pumpScreen(tester);

      // Мобильная опечатка «.туп» находит YouTube; сбитая раскладка «c,th» находит СберБанк.
      await tester.enterText(find.byType(TextField), '.туп');
      await tester.pumpAndSettle();
      expect(find.text('YouTube'), findsOneWidget);

      await tester.tap(find.text('YouTube').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Через VPN'));
      await tester.pumpAndSettle();

      // В правилах добавлены все CDN-домены YouTube, а в UI показана одна карточка «YouTube».
      expect(
        res.split.userRules.any((r) => r.pattern == 'googlevideo.com'),
        isTrue,
      );
      expect(find.text('НАСТРОЕННЫЕ'), findsOneWidget);
      expect(find.text('YouTube'), findsOneWidget);

      // Поиск по URL поддомена сохраняет настроенный сервис в «Настроенные».
      await tester.enterText(
        find.byType(TextField),
        'https://m.youtube.com/watch?v=1',
      );
      await tester.pumpAndSettle();
      expect(find.text('НАСТРОЕННЫЕ'), findsOneWidget);
      expect(find.text('YouTube'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'c,th');
      await tester.pumpAndSettle();
      expect(find.text('СберБанк'), findsOneWidget);
    });

    testWidgets(
        'в строгой изоляции блок-сайт не разрешает переключиться в Напрямую/Через VPN',
        (tester) async {
      final res = await pumpScreen(tester, strictIsolation: true);
      await res.split.addQuickSite('ads.example.org', RuleAction.block);
      await tester.pumpAndSettle();

      await tester.tap(find.text('ads.example.org').first);
      await tester.pumpAndSettle();
      expect(find.text('По режиму'), findsWidgets);
      expect(find.text('Блок'), findsWidgets);

      // Тап по «Напрямую» заблокирован и не ломает rule в disabled non-block.
      await tester.tap(find.text('Напрямую'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(
        res.split.userRules.single.action,
        RuleAction.block,
      );
    });

    testWidgets('своя .srs-ссылка добавляется через шторку', (tester) async {
      final res = await pumpScreen(
        tester,
        onSyncGeoRuleSets: (specs, {cacheOnly = false}) async =>
            RuleSetBatchSyncResult(
          ruleSetRefs: {
            for (final s in specs)
              s.id: LocalRuleSetRef(
                tag: s.id,
                path: '/tmp/${s.id}.srs',
                action: s.action,
              ),
          },
          statuses: {for (final s in specs) s.id: PackSyncStatus.ready},
          sizesKb: {for (final s in specs) s.id: 42},
        ),
      );
      await openLists(tester);

      await tester.tap(find.text('Добавить ссылку на .srs'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Ссылка https://.../*.srs'),
        'https://example.org/my-list.srs',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Скачать и добавить'));
      await tester.pumpAndSettle();

      expect(res.split.customRuleSets, hasLength(1));
      expect(find.text('my-list'), findsOneWidget);
      expect(find.textContaining('42 КБ'), findsOneWidget);
    });

    testWidgets('узкий экран 320dp и шрифт ×2: без overflow на всех вкладках',
        (tester) async {
      final split = SplitTunnelController(
        storage: TestStorage(),
        initialRegionCode: 'RU',
      );
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        split.dispose();
      });
      await tester.pumpWidget(
        ChangeNotifierProvider<SplitTunnelController>.value(
          value: split,
          child: const MediaQuery(
            data: MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: MaterialApp(
              locale: Locale('ru'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: RoutingScreen(showAppsOverride: false),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Списки'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Списки'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'шторка своей .srs-ссылки показывает 3 понятных выбора и авто-GeoIP',
        (tester) async {
      final res = await pumpScreen(
        tester,
        onSyncGeoRuleSets: (specs, {cacheOnly = false}) async =>
            RuleSetBatchSyncResult.empty,
      );
      await openLists(tester);

      await tester.tap(find.text('Добавить ссылку на .srs'));
      await tester.pumpAndSettle();

      expect(find.text('Только IP-адреса (GeoIP / CIDR)'), findsNothing);
      expect(
        find.text('Для банков, российских сайтов и локальных сервисов'),
        findsOneWidget,
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Ссылка https://.../*.srs'),
        'https://example.org/geoip-test.srs',
      );
      await tester.tap(
        find.text('Для банков, российских сайтов и локальных сервисов'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Скачать и добавить'));
      await tester.pumpAndSettle();

      expect(res.split.customRuleSets.first.isIpOnly, isTrue);
      expect(res.split.customRuleSets.first.action, RuleAction.direct);
    });

    testWidgets('свой список переключается кнопкой Select с пульта',
        (tester) async {
      final res = await pumpScreen(tester);
      await res.split.addCustomRuleSet(
        url: 'https://example.org/dpad.srs',
        action: RuleAction.proxy,
        name: 'Пультовый список',
      );
      await openLists(tester);
      await tester.pumpAndSettle();
      expect(res.split.customRuleSets.single.enabled, isTrue);

      Focus.of(tester.element(find.text('Пультовый список'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(res.split.customRuleSets.single.enabled, isFalse);
    });

    testWidgets(
        'строгая изоляция выключает non-block свои .srs и вкладку «Приложения»',
        (tester) async {
      final res = await pumpScreen(
        tester,
        strictIsolation: true,
        onSyncGeoRuleSets: (specs, {cacheOnly = false}) async =>
            RuleSetBatchSyncResult.empty,
      );
      await res.split.addCustomRuleSet(
        url: 'https://example.org/custom-direct.srs',
        action: RuleAction.direct,
        name: 'Прямой список',
      );
      await openLists(tester);
      await tester.pumpAndSettle();

      expect(find.text('Прямой список'), findsOneWidget);
      await tester.tap(find.text('Прямой список'), warnIfMissed: false);
      expect(res.split.customRuleSets.single.enabled, isTrue);

      final customSwitch = tester.widget<AppSwitch>(
        find.byType(AppSwitch).last,
      );
      expect(customSwitch.enabled, isFalse);

      final picker = AppPickerController(
        loadApps: ({bool includeSystem = false}) async => const [
          InstalledAppInfo(
            packageName: 'org.example.chrome',
            label: 'Chrome',
            isSystem: false,
          ),
          InstalledAppInfo(
            packageName: 'org.mozilla.firefox',
            label: 'Firefox',
            isSystem: false,
          ),
          InstalledAppInfo(
            packageName: 'com.android.system',
            label: 'System UI',
            isSystem: true,
          ),
        ],
        loadIcon: (_) async => Uint8List(0),
      );
      addTearDown(picker.dispose);

      // При строгой изоляции на вкладке «Приложения» поиск, Системные и тайлы отключены.
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SplitTunnelController>.value(
              value: res.split,
            ),
            ChangeNotifierProvider<SettingsController>.value(
              value: res.settings,
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ru'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  AppRulesSection(
                    pickerController: picker,
                    strictIsolation: true,
                    showPackageIds: false,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Добавить по ID пакета'), findsNothing);
      final searchField = tester.widget<TextField>(find.byType(TextField));
      expect(searchField.enabled, isFalse);
      await tester.tap(find.text('Системные'), warnIfMissed: false);
      expect(picker.includeSystem, isFalse);

      // Без строгой изоляции: системные компоненты отдельно, а дубликаты режима молча приглушаются.
      await res.settings.setStrictIsolationEnabled(false);
      await res.split.setRoutingMode(RoutingMode.smart);
      await res.split.setAppRule('org.example.chrome', RuleAction.direct);
      await res.split.setAppRule('org.mozilla.firefox', RuleAction.proxy);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SplitTunnelController>.value(
              value: res.split,
            ),
            ChangeNotifierProvider<SettingsController>.value(
              value: res.settings,
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ru'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  AppRulesSection(
                    pickerController: picker,
                    strictIsolation: false,
                    showPackageIds: false,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // В простом режиме без advanced скрываем packageName под названием; настроенные вверху.
      expect(find.text('НАСТРОЕННЫЕ'), findsOneWidget);
      expect(find.text('Chrome'), findsOneWidget);
      expect(find.text('Firefox'), findsOneWidget);
      expect(find.text('org.example.chrome'), findsNothing);
      expect(find.text('System UI'), findsNothing);

      // Приложения НЕ попадают во вкладку «Сайты».
      expect(res.split.siteRules, isEmpty);
      expect(res.split.appRules, hasLength(2));

      // Системные показываются отдельно, не смешиваясь с обычными.
      await tester.tap(find.text('Системные'));
      await tester.pumpAndSettle();
      expect(find.text('СИСТЕМНЫЕ КОМПОНЕНТЫ'), findsOneWidget);
      expect(find.text('System UI'), findsOneWidget);
      expect(find.text('Chrome'), findsNothing);

      await tester.tap(find.text('Системные'));
      await tester.pumpAndSettle();

      // Режим «Только выбранное» → правило «Напрямую» молча приглушается с пояснением.
      await res.split.setRoutingMode(RoutingMode.selective);
      await tester.pumpAndSettle();
      expect(find.text('Сейчас и так напрямую'), findsOneWidget);
      expect(find.text('Сейчас и так через VPN'), findsNothing);

      // Режим «Всё через VPN» → правило «Через VPN» молча приглушается с пояснением.
      await res.split.setRoutingMode(RoutingMode.global);
      await tester.pumpAndSettle();
      expect(find.text('Сейчас и так через VPN'), findsOneWidget);
    });

    testWidgets(
        'узкий экран 320dp ×2 со списками провайдеров и своим .srs без overflow',
        (tester) async {
      final storage = TestStorage();
      final split = SplitTunnelController(
        storage: storage,
        initialRegionCode: 'RU',
        onSyncGeoRuleSets: (specs, {cacheOnly = false}) async =>
            RuleSetBatchSyncResult.empty,
      );
      split.syncProviderState(
        providerName: 'Сервис А',
        providerPacks: const [_providerPack],
        providerProfiles: const [
          ProviderRoutingProfile(
            id: 'sub_a',
            name: 'Сервис А Очень Длинное Имя Провайдера',
            packs: [_providerPack],
            isPrimary: true,
            isConnectedOwner: true,
            isActiveForRouting: true,
          ),
          ProviderRoutingProfile(
            id: 'sub_b',
            name: 'Сервис Б',
            packs: [_providerBPack],
          ),
        ],
      );
      await split.addCustomRuleSet(
        url: 'https://example.org/custom-very-long-name-list.srs',
        action: RuleAction.proxy,
        name: 'Очень длинный пользовательский список правил',
      );
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        split.dispose();
      });
      await tester.pumpWidget(
        ChangeNotifierProvider<SplitTunnelController>.value(
          value: split,
          child: const MediaQuery(
            data: MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: MaterialApp(
              locale: Locale('ru'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: RoutingScreen(showAppsOverride: false),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Списки'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Списки'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'вкладки разделяют приложения и сайты, сайты приглушают дубли на 320dp ×2',
        (tester) async {
      final split = SplitTunnelController(
        storage: TestStorage(),
        initialRegionCode: 'RU',
      );
      await split.setAppRule('org.browser.a', RuleAction.direct);
      await split.setAppRule('org.browser.b', RuleAction.proxy);
      await split.addQuickSite('https://example.org', RuleAction.proxy);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        split.dispose();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<SplitTunnelController>.value(
          value: split,
          child: const MediaQuery(
            data: MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: MaterialApp(
              locale: Locale('ru'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: RoutingScreen(showAppsOverride: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);

      await tester.ensureVisible(find.text('Сайты'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сайты'));
      await tester.pumpAndSettle();
      expect(find.text('example.org'), findsOneWidget);
      expect(find.text('org.browser.a'), findsNothing);

      await split.setRoutingMode(RoutingMode.global);
      await tester.pumpAndSettle();
      expect(find.text('Сейчас и так через VPN'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'в «Приложениях» поиск находит программы по опечаткам и русским алиасам',
        (tester) async {
      final res = await pumpScreen(tester);
      final picker = AppPickerController(
        loadApps: ({bool includeSystem = false}) async => const [
          InstalledAppInfo(
            packageName: 'com.google.android.youtube',
            label: 'YouTube',
            isSystem: false,
          ),
          InstalledAppInfo(
            packageName: 'ru.sberbankmobile',
            label: 'SberBank',
            isSystem: false,
          ),
        ],
        loadIcon: (_) async => Uint8List(0),
      );
      addTearDown(picker.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SplitTunnelController>.value(
              value: res.split,
            ),
            ChangeNotifierProvider<SettingsController>.value(
              value: res.settings,
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ru'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  AppRulesSection(
                    pickerController: picker,
                    strictIsolation: false,
                    showPackageIds: false,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '.туп');
      await tester.pumpAndSettle();
      expect(find.text('YouTube'), findsOneWidget);
      expect(find.text('SberBank'), findsNothing);

      await tester.enterText(find.byType(TextField), 'c,th');
      await tester.pumpAndSettle();
      expect(find.text('SberBank'), findsOneWidget);
    });
  });
}
