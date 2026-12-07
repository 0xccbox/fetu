// Тесты единого экрана «Маршрутизация» (RoutingScreen): режимы в 1 тап,
// вкладки «Сайты / Списки», подсказки по режиму, страна, добавление сайта,
// блок провайдера и обход домашней сети.

import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/widgets/routing_screen.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

const _providerPack = RoutingPack(
  id: 'provider:ru_direct',
  title: 'Россия напрямую',
  action: RuleAction.direct,
  category: RoutingPackCategory.regionalDirect,
  source: RoutingPackSource.provider,
  ruleSetUrls: ['https://example.org/ru.srs'],
);

void main() {
  Future<SplitTunnelController> pumpScreen(WidgetTester tester) async {
    final split = SplitTunnelController(
      storage: TestStorage(),
      initialRegionCode: 'RU',
    );
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      split.dispose();
    });
    await tester.pumpWidget(
      ChangeNotifierProvider<SplitTunnelController>.value(
        value: split,
        child: const MaterialApp(
          locale: Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RoutingScreen(showAppsOverride: false),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return split;
  }

  Future<void> openLists(WidgetTester tester) async {
    await tester.tap(find.text('Списки'));
    await tester.pumpAndSettle();
  }

  group('RoutingScreen — единый экран маршрутизации', () {
    testWidgets('режимы названы понятно и переключаются в 1 тап',
        (tester) async {
      final split = await pumpScreen(tester);

      expect(find.text('Что идёт через VPN?'.toUpperCase()), findsOneWidget);
      expect(find.text('Всё через VPN'), findsOneWidget);
      expect(find.text('Всё, кроме местного'), findsOneWidget);
      expect(find.text('Только выбранное'), findsOneWidget);
      expect(find.text('Умный доступ'), findsNothing);
      expect(find.text('РАСШИРЕННЫЕ ПРАВИЛА'), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);

      await tester.tap(find.text('Только выбранное'));
      await tester.pumpAndSettle();
      expect(split.mode, RoutingMode.selective);
    });

    testWidgets('вкладки без Android: только «Сайты» и «Списки»',
        (tester) async {
      await pumpScreen(tester);

      expect(find.text('Приложения'), findsNothing);
      expect(find.text('Сайты'), findsOneWidget);
      expect(find.text('Списки'), findsOneWidget);
    });

    testWidgets('подсказка вкладки «Сайты» зависит от режима', (tester) async {
      final split = await pumpScreen(tester);

      expect(find.textContaining('Проверьте сайт и решите'), findsOneWidget);
      await split.setRoutingMode(RoutingMode.selective);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Добавьте сайты, которые должны идти через VPN'),
        findsOneWidget,
      );
    });

    testWidgets('«Списки» показывают только те, что действуют в режиме',
        (tester) async {
      final split = await pumpScreen(tester);
      await openLists(tester);

      // Всё, кроме местного: местные сайты и реклама; AI и соцсети — не нужны.
      expect(find.textContaining('Местные сервисы и банки'), findsOneWidget);
      expect(find.text('Блокировка рекламы и трекеров'), findsOneWidget);
      expect(find.text('AI-сервисы'), findsNothing);
      expect(find.text('Видео и соцсети'), findsNothing);

      // Только выбранное: наоборот, нужны сервисы «через VPN».
      await split.setRoutingMode(RoutingMode.selective);
      await tester.pumpAndSettle();
      expect(find.text('AI-сервисы'), findsOneWidget);
      expect(find.text('Видео и соцсети'), findsOneWidget);
      expect(find.textContaining('Местные сервисы и банки'), findsNothing);

      // Всё через VPN: только блокировка рекламы.
      await split.setRoutingMode(RoutingMode.global);
      await tester.pumpAndSettle();
      expect(find.text('Блокировка рекламы и трекеров'), findsOneWidget);
      expect(find.text('AI-сервисы'), findsNothing);
    });

    testWidgets('списки провайдера выделены блоком с его названием',
        (tester) async {
      final split = await pumpScreen(tester);
      await openLists(tester);
      split.syncProviderState(
        providerName: 'Демо-провайдер',
        providerPacks: const [_providerPack],
      );
      await tester.pumpAndSettle();

      expect(find.text('СПИСКИ ДЕМО-ПРОВАЙДЕР'), findsOneWidget);
      expect(find.text('Россия напрямую'), findsOneWidget);
    });

    testWidgets('список провайдера не пропадает, когда режим его не использует',
        (tester) async {
      final split = await pumpScreen(tester);
      await openLists(tester);
      split.syncProviderState(
        providerName: 'Демо-провайдер',
        providerPacks: const [_providerPack],
      );
      await split.setRoutingMode(RoutingMode.selective);
      await tester.pumpAndSettle();

      expect(find.text('Россия напрямую'), findsOneWidget);
      expect(find.text('Не действует в этом режиме'), findsOneWidget);
    });

    testWidgets('если провайдер не передаёт списки, об этом сказано прямо',
        (tester) async {
      await pumpScreen(tester);
      await openLists(tester);

      expect(
        find.textContaining('Провайдер не передаёт свои списки'),
        findsOneWidget,
      );
    });

    testWidgets('страна выбирается в мини-окне', (tester) async {
      final split = await pumpScreen(tester);
      await openLists(tester);

      expect(find.text('Россия'), findsOneWidget);
      await tester.tap(find.text('Ваша страна'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Турция'));
      await tester.pumpAndSettle();

      expect(split.regionCode, 'TR');
    });

    testWidgets('сайт проверяется и добавляется в 1 тап', (tester) async {
      final split = await pumpScreen(tester);

      await tester.enterText(find.byType(TextField), 'https://example.org/x');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('example.org сейчас идёт через VPN'),
        findsOneWidget,
      );

      await tester.tap(find.text('Напрямую'));
      await tester.pumpAndSettle();

      expect(split.userRules.any((r) => r.pattern == 'example.org'), isTrue);
      expect(find.text('example.org'), findsOneWidget);
    });

    testWidgets('«Домашняя сеть напрямую» переключается на этом же экране',
        (tester) async {
      final split = await pumpScreen(tester);

      final before = split.bypassLocalNetwork;
      await tester.tap(find.text('Домашняя сеть напрямую'));
      await tester.pumpAndSettle();
      expect(split.bypassLocalNetwork, !before);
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

      await tester.tap(find.text('Списки'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
