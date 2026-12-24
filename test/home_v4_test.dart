import 'dart:convert';

import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/features/connection/models/connection_metrics.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/connection/widgets/provider_links_bar.dart';
import 'package:fetu/features/connection/widgets/status_dashboard_card.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:fetu/features/subscription/widgets/server_location.dart';
import 'package:fetu/features/subscription/widgets/server_selection_tile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/home_test_harness.dart';
import 'helpers/subscription_fixtures.dart';

const _url = 'https://provider.example/sub';
const _message = 'Сервис в бета-тесте. Мы регулярно улучшаем стабильность '
    'работы VPN и проверяем качество связи. Если возникла проблема, '
    'напишите нам через кнопку поддержки, чтобы мы могли помочь.';

CountryFlag _tileFlag(WidgetTester tester, String name) =>
    tester.widget<CountryFlag>(
      find
          .descendant(of: serverRow(name), matching: find.byType(CountryFlag))
          .first,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => setUpHomeDependencies());

  testWidgets(
      'без подписки: пассивный статус «Отключено» и пустой список, без нулей',
      (tester) async {
    await bootHome(tester, const Size(405, 888));
    expect(find.text('Disconnected'), findsOneWidget);
    expect(find.text('No servers added yet'), findsOneWidget);
    expect(find.text('Add your first subscription'), findsOneWidget);
    // Мёртвых «0 B/s» до подключения больше нет.
    expect(find.textContaining('B/s'), findsNothing);
    expect(find.byType(CountryFlag), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'удаление подписки сбрасывает ошибку подключения и возвращает пассивный статус',
      (tester) async {
    await bootHome(
      tester,
      const Size(418, 572),
      locale: const Locale('ru'),
      subscription: _fixture(),
      service: RejectedHomeSession(),
    );
    await tester.tap(serverRow('Berlin-01').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Ошибка'), findsOneWidget);
    expect(
      find.text(
        'Эта сборка Fetu не умеет включать VPN. Установите Fetu из официального источника.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Ещё действия').hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Удалить подписку'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Удалить').last);
    await tester.pumpAndSettle();

    expect(find.text('Ошибка'), findsNothing);
    expect(find.text('Отключено'), findsOneWidget);
    expect(find.text('Серверы пока не добавлены'), findsOneWidget);
    expect(find.text('Добавьте первую подписку'), findsOneWidget);
    expect(find.text('Вставить и загрузить'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('в AppBar нет названия сервиса, имя провайдера — над списком',
      (tester) async {
    await bootHome(
      tester,
      const Size(390, 800),
      subscription: _fixture(),
    );
    final appBar = find.byType(AppBar);
    expect(
      find.descendant(of: appBar, matching: find.byType(Text)),
      findsNothing,
    );
    expect(find.text('Test VPN'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Test VPN')).dy,
      greaterThan(tester.getBottomLeft(appBar).dy),
    );
  });

  testWidgets(
      'шапка: статус сверху, при прокрутке — компактная полоса, ссылки в карточке провайдера',
      (tester) async {
    // Тестовый шрифт шире настоящего, поэтому экран шире.
    await bootHome(
      tester,
      const Size(430, 800),
      subscription: _fixture(many: true),
    );
    expect(find.text('Not protected').hitTestable(), findsOneWidget);
    expect(compactBar.hitTestable(), findsNothing);
    for (final label in ['Website', 'Bot', 'Support']) {
      expect(find.text(label).hitTestable(), findsOneWidget);
    }
    // Сообщение провайдера показывается целиком, без кнопок «Ещё/Свернуть».
    final notice = find.text(_message);
    expect(notice, findsOneWidget);
    expect(tester.widget<Text>(notice).maxLines, isNull);
    expect(tester.widget<Text>(notice).overflow, isNull);
    expect(find.text('More'), findsNothing);
    expect(find.text('Show less'), findsNothing);
    // Ссылки находятся под текстом сообщения.
    expect(
      tester.getTopLeft(find.text('Support')).dy,
      greaterThan(tester.getTopLeft(notice).dy),
    );
    expect(_tileFlag(tester, 'Berlin-01').country, 'DE');

    final scroll = tester.state<ScrollableState>(verticalScrollable).position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(compactBar.hitTestable(), findsOneWidget);

    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text('Not protected').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320 dp и текст 200%: нет overflow, только три главные ссылки', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await bootHome(
      tester,
      const Size(320, 620),
      locale: const Locale('ru'),
      subscription: _fixture(many: true),
    );
    expect(tester.takeException(), isNull, reason: 'развёрнутая шапка');

    // Меню «Другие ссылки» убрано: лишние ссылки провайдера не показываются.
    expect(find.byTooltip('Другие ссылки'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(ProviderLinksBar),
        matching: find.byIcon(Icons.more_horiz_rounded),
      ),
      findsNothing,
    );
    expect(find.text('Extra provider link 1'), findsNothing);
    for (final label in ['Сайт', 'Бот', 'Поддержка']) {
      expect(find.text(label), findsOneWidget);
    }

    final scroll = tester.state<ScrollableState>(verticalScrollable).position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.byType(ServerSelectionTile).hitTestable(), findsWidgets);
    expect(compactBar.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('широкое окно: слева серверы, справа статус и ссылки', (
    tester,
  ) async {
    await bootHome(
      tester,
      const Size(900, 540),
      subscription: _fixture(many: true),
    );
    final firstTile = serverRow('Berlin-01').hitTestable();
    expect(
      tester.getCenter(firstTile).dx,
      lessThan(tester.getCenter(statusPanel).dx),
    );
    expect(
      tester.getCenter(find.text(_message)).dx,
      lessThan(tester.getCenter(statusPanel).dx),
    );
    final position = tester.state<ScrollableState>(verticalScrollable).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(firstTile, findsNothing);
    // Статус справа остаётся на месте при прокрутке списка.
    expect(find.text('Not protected').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'на Windows отображается локальный флаг сервера',
    (tester) async {
      await bootHome(tester, const Size(900, 540), subscription: _fixture());
      final flag = find
          .descendant(
            of: find.byType(ServerSelectionTile),
            matching: find.byType(CountryFlag),
          )
          .first;
      // Распакованные PNG флагов кешируются между тестами файла: в этом случае
      // Image.memory уже на экране и FutureBuilder ждать не нужно.
      final loader = find.descendant(
        of: flag,
        matching: find.byWidgetPredicate((widget) => widget is FutureBuilder),
      );
      if (loader.evaluate().isNotEmpty) {
        await tester
            .runAsync(() => tester.widget<FutureBuilder>(loader).future!);
        await tester.pumpAndSettle();
      }
      final image = find.descendant(of: flag, matching: find.byType(Image));
      await tester.runAsync(
        () => precacheImage(
          tester.widget<Image>(image).image,
          tester.element(image),
        ),
      );
      await tester.pumpAndSettle();
      final pixels = find.descendant(of: flag, matching: find.byType(RawImage));
      expect(tester.widget<RawImage>(pixels).image, isNotNull);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets('короткое окно: форма добавления над клавиатурой', (
    tester,
  ) async {
    await GetIt.instance.reset();
    await setUpHomeDependencies(
      fetcher: (_) async => asJson(minimalSubscription()),
    );
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await bootHome(
      tester,
      const Size(568, 320),
      subscription: _fixture(many: true),
    );
    await tester.scrollUntilVisible(
      serverRow('Tokyo-8'),
      120,
      scrollable: verticalScrollable,
    );
    expect(find.byType(ServerSelectionTile).hitTestable(), findsWidgets);

    await GetIt.instance<SubscriptionController>().remove();
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await tester.scrollUntilVisible(
      field,
      120,
      scrollable: verticalScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(field.hitTestable());
    await tester.pumpAndSettle();
    await tester.enterText(field, _url);
    final input = tester.state<EditableTextState>(find.byType(EditableText));
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(
      tester.state<EditableTextState>(find.byType(EditableText)),
      same(input),
    );
    expect(input.widget.focusNode.hasFocus, isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ошибка подключения видна в компактной полосе при тексте 200%', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final service = RejectedHomeSession();
    await bootHome(
      tester,
      const Size(390, 560),
      locale: const Locale('ru'),
      subscription: _fixture(many: true),
      service: service,
    );
    final last = serverRow('Tokyo-8');
    await tester.scrollUntilVisible(last, 120, scrollable: verticalScrollable);
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(verticalScrollable).position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(compactBar.hitTestable(), findsOneWidget);
    await tester.tap(last.hitTestable());
    await tester.pumpAndSettle();
    expect(service.attemptedNode?.name, 'Tokyo-8');
    expect(
      find
          .text(
            'Эта сборка Fetu не умеет включать VPN. Установите Fetu из официального источника.',
          )
          .hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('тап по серверу подключает, повторный тап отключает', (
    tester,
  ) async {
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(390, 800),
      subscription: _fixture(),
      service: session,
    );
    expect(find.text('Disconnect'), findsNothing);
    await tester.tap(serverRow('Berlin-01').hitTestable());
    await tester.pump();
    expect(session.currentState, vpn.ConnectionState.connecting);
    expect(find.text('Connecting'), findsWidgets);
    await settleConnection(tester);
    expect(session.currentState, vpn.ConnectionState.connected);
    expect(session.currentNode?.name, 'Berlin-01');
    expect(find.text('Protected'), findsOneWidget);
    expect(
      tester.widget<ServerSelectionTile>(serverRow('Berlin-01')).active,
      isTrue,
    );

    // Кнопки отключения в шапке нет: отключает тап по активному серверу.
    expect(find.text('Disconnect'), findsNothing);
    await tester.tap(serverRow('Berlin-01').hitTestable());
    await tester.pump();
    expect(session.currentState, vpn.ConnectionState.disconnecting);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(session.currentState, vpn.ConnectionState.disconnected);
    expect(find.text('Not protected'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('тап по активной строке отключает туннель', (tester) async {
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(390, 800),
      subscription: _fixture(),
      service: session,
    );
    await tester.tap(serverRow('Berlin-01').hitTestable());
    await settleConnection(tester);
    expect(session.currentState, vpn.ConnectionState.connected);

    await tester.tap(serverRow('Berlin-01').hitTestable());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(session.currentState, vpn.ConnectionState.disconnected);
    expect(tester.takeException(), isNull);
  });

  testWidgets('активная сессия сохраняет таймер и метрики при замене подписки',
      (tester) async {
    const title =
        'Berlin with a very long server display name from the provider';
    final server = _TestSession(
      SubscriptionNode.fromJson(
        {...validNode(id: 'same'), 'name': title, 'country': 'DE'},
      ).toServerNode(),
    );
    await bootHome(
      tester,
      const Size(320, 680),
      service: server,
      subscription: minimalSubscription(
        nodes: [
          {...validNode(id: 'same'), 'name': title, 'country': 'DE'},
        ],
      ),
    );
    expect(find.textContaining('02:04'), findsOneWidget);
    expect(find.textContaining('4.0 KB/s'), findsOneWidget);
    expect(find.textContaining('2.0 KB/s'), findsOneWidget);
    // Дашборд сессии: подписи отдачи/загрузки, таймер без лишней подписи и трафик под ним.
    for (final label in ['Download', 'Upload']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Time'), findsNothing);
    expect(find.textContaining('MB'), findsOneWidget);
    await tester.runAsync(
      () => GetIt.instance<SubscriptionController>().addFromRaw(
        asJson(
          minimalSubscription(
            nodes: [
              {...validNode(id: 'same'), 'name': 'Tokyo-01', 'country': 'JP'},
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final tile = tester.widget<ServerSelectionTile>(
      find.byType(ServerSelectionTile).hitTestable(),
    );
    // Тестовая сессия не передаёт origin, поэтому строка не помечается
    // активной, но выбор другого сервера при подключении уже разрешён.
    expect(tile.active, isFalse);
    expect(tile.onTap, isNotNull);
    // Туннель без строки в списке: дашборд сохраняет таймер, отключение — через сервер.
    expect(find.textContaining('02:04'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('два провайдера: свои секции со своими ссылками', (
    tester,
  ) async {
    final beta = {
      ...minimalSubscription(
        nodes: [
          for (var i = 1; i <= 3; i++)
            {...validNode(id: 'beta-$i'), 'name': 'Oslo-$i', 'country': 'NO'},
        ],
      ),
      'name': 'Beta VPN',
      'branding': {
        'app_name': 'Beta',
        'links': {'website': 'https://beta.example/'},
      },
    };
    // Глобальный setUp уже поднял зависимости: пересоздаём их с ответом Beta.
    await GetIt.instance.reset();
    await setUpHomeDependencies(fetcher: (_) async => asJson(beta));
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(390, 700),
      subscription: {
        ..._fixture(many: true),
        'name': 'Alpha VPN',
        'branding': {'app_name': 'Alpha', 'message': _message},
      },
      service: session,
    );
    await tester.runAsync(
      () => GetIt.instance<ProvidersController>()
          .addFromUrl('https://beta.example/sub'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alpha VPN'), findsOneWidget);
    // Ссылки у Alpha нет — карточка сообщения без «Website».
    expect(find.text('Website'), findsNothing);

    final scroll = tester.state<ScrollableState>(verticalScrollable).position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('Beta VPN').hitTestable(), findsOneWidget);
    // Секция Beta показывает её сайт в своей карточке ссылок:
    expect(find.text('Website').hitTestable(), findsOneWidget);

    await tester.tap(serverRow('Oslo-2').hitTestable());
    await settleConnection(tester);
    expect(session.currentNode?.name, 'Oslo-2');
    expect(
      tester.widget<ServerSelectionTile>(serverRow('Oslo-2')).active,
      isTrue,
    );
    expect(tester.takeException(), isNull);

    await tester.runAsync(session.disconnect);
    await tester.pumpAndSettle();
  });
  testWidgets('истёкшая подписка: нет серверов, обновление доступно', (
    tester,
  ) async {
    await bootHome(tester, const Size(390, 780));
    final storage = GetIt.instance<KeyValueStorage>();
    await storage.write(
      key: SubscriptionConstants.storageKey,
      value: jsonEncode({
        'url': _url,
        'raw': asJson(minimalSubscription(expireAt: '2020-01-01T00:00:00Z')),
      }),
    );
    await tester.runAsync(GetIt.instance<SubscriptionController>().initialize);
    await tester.pumpAndSettle();
    expect(find.text('Subscription has expired'), findsOneWidget);
    expect(find.byType(ServerSelectionTile), findsNothing);
    expect(find.byTooltip('Refresh').hitTestable(), findsNothing);
    await tester.tap(find.byTooltip('More actions').hitTestable());
    await tester.pumpAndSettle();
    expect(
      find.text('Refresh subscription').hitTestable(),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Subscription').hitTestable());
    await tester.pumpAndSettle();
    expect(find.byTooltip('Refresh').hitTestable(), findsNothing);
    await tester.tap(find.byTooltip('More actions').hitTestable());
    await tester.pumpAndSettle();
    expect(
      find.text('Refresh subscription').hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'карточка статуса сохраняет единую высоту при включении и выключении',
      (tester) async {
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(390, 780),
      service: session,
      subscription: _fixture(),
    );
    final offHeight = tester.getSize(find.byType(StatusDashboardCard)).height;

    await tester.tap(find.text('Berlin-01').hitTestable());
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    final onHeight = tester.getSize(find.byType(StatusDashboardCard)).height;
    expect(onHeight, closeTo(offHeight, 1.0));

    await tester.runAsync(session.disconnect);
    await tester.pumpAndSettle();
  });

  testWidgets(
      'подписка из заголовков панели (Remnawave/3x-UI): текст без обрезки и кнопки Сайт/Бот/Поддержка',
      (tester) async {
    final panelSub = minimalSubscription(
      nodes: [
        {
          ...validNode(id: 'berlin'),
          'name': 'Berlin-01',
          'country': 'DE',
        },
      ],
    );
    panelSub['name'] = 'Capybara VPN';
    panelSub['cabinet'] = {
      'schema': 1,
      'title': 'Capybara VPN',
      'messages': [
        {
          'id': 'panel-announce',
          'placement': ['home', 'profile'],
          'text': _message,
        },
      ],
      'links': [
        {
          'id': 'site',
          'icon': 'site',
          'label': {'ru': 'Личный кабинет', 'en': 'Account'},
          'url': 'https://panel.example/cabinet',
        },
        {
          'id': 'bot',
          'icon': 'bot',
          'label': {'ru': 'Бот', 'en': 'Bot'},
          'url': 'https://t.me/panel_bot',
        },
        {
          'id': 'support',
          'icon': 'support',
          'label': {'ru': 'Поддержка', 'en': 'Support'},
          'url': 'https://t.me/panel_support',
        },
      ],
    };
    await bootHome(
      tester,
      const Size(430, 800),
      locale: const Locale('ru'),
      subscription: panelSub,
    );
    final notice = find.text(_message);
    expect(notice, findsOneWidget);
    expect(tester.widget<Text>(notice).maxLines, isNull);
    expect(tester.widget<Text>(notice).overflow, isNull);
    expect(find.text('Ещё'), findsNothing);
    expect(find.text('Свернуть'), findsNothing);
    for (final label in ['Сайт', 'Бот', 'Поддержка']) {
      expect(find.text(label).hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('английский интерфейс: страны и сообщение подписки на английском',
      (tester) async {
    await bootHome(
      tester,
      const Size(390, 844),
      subscription: _bilingualFixture(),
    );
    expect(find.text('Solis'), findsOneWidget);
    for (final country in ['Latvia', 'Netherlands', 'USA']) {
      expect(find.text(country), findsOneWidget);
    }
    for (final russian in ['Латвия', 'Нидерланды', 'США']) {
      expect(find.text(russian), findsNothing);
    }
    expect(find.text(_enBrandMessage), findsOneWidget);
    expect(find.text(_ruBrandMessage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('русский интерфейс: страны и сообщение подписки на русском',
      (tester) async {
    await bootHome(
      tester,
      const Size(390, 844),
      locale: const Locale('ru'),
      subscription: _bilingualFixture(),
    );
    expect(find.text('Solis'), findsOneWidget);
    for (final country in ['Латвия', 'Нидерланды', 'США']) {
      expect(find.text(country), findsOneWidget);
    }
    for (final english in ['Latvia', 'Netherlands', 'USA']) {
      expect(find.text(english), findsNothing);
    }
    expect(find.text(_ruBrandMessage), findsOneWidget);
    expect(find.text(_enBrandMessage), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _TestSession extends VpnConnectionService {
  _TestSession(this.currentNode) : super(mode: VpnServiceMode.mock);

  @override
  final ServerNode currentNode;

  @override
  vpn.ConnectionState get currentState => vpn.ConnectionState.connected;

  @override
  ConnectionMetrics get currentMetrics => const ConnectionMetrics(
        connectionDuration: 124,
        latency: 42,
        downloadSpeed: 4096,
        uploadSpeed: 2048,
        totalDownloaded: 1024,
        totalUploaded: 512,
      );
}

Map<String, dynamic> _fixture({bool many = false}) => {
      ...minimalSubscription(
        nodes: [
          {
            ...validNode(id: 'berlin'),
            'name': 'Berlin-01',
            'country': 'DE',
            'city': 'Berlin',
          },
          if (many)
            for (var i = 1; i <= 12; i++)
              {
                ...validNode(id: 'tokyo-$i'),
                'name': 'Tokyo-$i',
                'country': 'JP',
                'city': 'Tokyo',
              },
        ],
      ),
      'branding': {
        'app_name': 'Fetu',
        'message': _message,
        'links': {
          'bot': 'https://t.me/example',
          'website': 'https://provider.example/',
          'support': 'https://provider.example/help',
          'custom': [
            {
              'label': 'Extra provider link 1',
              'url': 'https://provider.example/link/1',
            },
          ],
        },
      },
    };

const _ruBrandMessage =
    '☀️ Умный выбор. Быстрый путь.\nНикаких настроек — одно касание, и вы в сети.';
const _enBrandMessage =
    "☀️ Smart choice. Fast path.\nNothing to set up — one tap and you're online.";

Map<String, dynamic> _bilingualFixture() => {
      ...minimalSubscription(
        nodes: [
          {
            ...validNode(id: 'latvia'),
            'name': '🇱🇻 Латвия',
            'country': 'LV',
            'city': 'Riga',
          },
          {
            ...validNode(id: 'netherlands'),
            'name': '🇳🇱 Нидерланды',
            'country': 'NL',
            'city': 'Amsterdam',
          },
          {
            ...validNode(id: 'usa'),
            'name': '🇺🇸 США',
            'country': 'US',
            'city': 'Dallas',
          },
        ],
      ),
      'name': 'Solis',
      'branding': {
        'app_name': 'Solis',
        'company_name': 'Solis',
        'features': {'smart_selection': true},
        'links': {
          'website': 'https://provider.example/',
          'bot': 'https://t.me/example',
          'support': 'https://provider.example/help',
        },
      },
      'cabinet': {
        'schema': 1,
        'title': 'Solis VIP',
        'status': {
          'code': 'active',
          'label': {'ru': 'Активна', 'en': 'Active'},
        },
        'messages': [
          {
            'id': 'brand-notice',
            'placement': ['home', 'profile'],
            'tone': 'info',
            'title': {
              'ru': '☀️ Solis — умный выбор',
              'en': '☀️ Solis — smart choice',
            },
            'text': {'ru': _ruBrandMessage, 'en': _enBrandMessage},
          },
        ],
      },
    };
