// Тесты шторки «Маршрутизация» (SplitTunnelBody): режимы в 1 тап, выбор
// страны, добавление сайта, показ только действующих в режиме списков,
// отдельный блок и заметка о провайдере без своих списков.

import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/widgets/split_tunnel_body.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

void main() {
  Future<SplitTunnelController> pumpBody(WidgetTester tester) async {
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
          home: Scaffold(body: SplitTunnelBody()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return split;
  }

  group('SplitTunnelBody — единый простой вид', () {
    testWidgets('режимы переключаются в 1 тап, технических правил нет',
        (tester) async {
      final split = await pumpBody(tester);

      expect(find.text('Умный доступ'), findsOneWidget);
      expect(find.text('Всё через VPN'), findsOneWidget);
      expect(find.text('Только выбранные'), findsOneWidget);
      expect(find.text('РАСШИРЕННЫЕ ПРАВИЛА'), findsNothing);
      expect(find.text('УМНЫЕ НАСТРОЙКИ'), findsNothing);
      expect(find.text('Умный DNS'), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);

      await tester.tap(find.text('Только выбранные'));
      await tester.pumpAndSettle();
      expect(split.mode, RoutingMode.selective);
    });

    testWidgets('показывает только списки, которые действуют в режиме',
        (tester) async {
      final split = await pumpBody(tester);

      // Умный доступ: местные сайты и реклама; AI и соцсети — не нужны.
      expect(find.textContaining('Местные сервисы и банки'), findsOneWidget);
      expect(find.text('Блокировка рекламы и трекеров'), findsOneWidget);
      expect(find.text('AI-сервисы'), findsNothing);
      expect(find.text('Видео и соцсети'), findsNothing);

      // Только выбранные: наоборот, нужны сервисы «через VPN».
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

    testWidgets('списки провайдера выделены отдельным блоком с его названием',
        (tester) async {
      final split = await pumpBody(tester);
      split.syncProviderState(
        providerName: 'Демо-провайдер',
        providerPacks: const [
          RoutingPack(
            id: 'provider:ru_direct',
            title: 'Россия напрямую',
            action: RuleAction.direct,
            category: RoutingPackCategory.regionalDirect,
            source: RoutingPackSource.provider,
            ruleSetUrls: ['https://example.org/ru.srs'],
          ),
        ],
      );
      await tester.pumpAndSettle();

      expect(find.text('СПИСКИ ДЕМО-ПРОВАЙДЕР'), findsOneWidget);
      expect(find.text('Россия напрямую'), findsOneWidget);
    });
    testWidgets('список провайдера не пропадает, когда режим его не использует',
        (tester) async {
      final split = await pumpBody(tester);
      split.syncProviderState(
        providerName: 'Демо-провайдер',
        providerPacks: const [
          RoutingPack(
            id: 'provider:ru_direct',
            title: 'Россия напрямую',
            action: RuleAction.direct,
            category: RoutingPackCategory.regionalDirect,
            source: RoutingPackSource.provider,
            ruleSetUrls: ['https://example.org/ru.srs'],
          ),
        ],
      );
      await split.setRoutingMode(RoutingMode.selective);
      await tester.pumpAndSettle();

      expect(find.text('Россия напрямую'), findsOneWidget);
      expect(find.text('Не действует в этом режиме'), findsOneWidget);
    });

    testWidgets('если провайдер не передаёт списки, об этом сказано прямо',
        (tester) async {
      await pumpBody(tester);

      expect(
        find.textContaining('Провайдер не передаёт свои списки'),
        findsOneWidget,
      );
    });
    testWidgets('страна выбирается в мини-окне', (tester) async {
      final split = await pumpBody(tester);

      expect(find.text('Россия'), findsOneWidget);
      await tester.tap(find.text('Ваша страна'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Турция'));
      await tester.pumpAndSettle();

      expect(split.regionCode, 'TR');
    });

    testWidgets('сайт проверяется и добавляется в 1 тап', (tester) async {
      final split = await pumpBody(tester);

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
  });
}
