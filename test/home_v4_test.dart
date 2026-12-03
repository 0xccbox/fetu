import 'dart:convert';

import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/features/connection/models/connection_metrics.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/connection/widgets/compact_connect_button.dart';
import 'package:fetu/features/connection/widgets/connection_button.dart';
import 'package:fetu/features/connection/widgets/connection_panel.dart';
import 'package:fetu/features/connection/widgets/connection_status_widget.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:fetu/features/subscription/widgets/server_location.dart';
import 'package:fetu/features/subscription/widgets/server_selection_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'helpers/home_test_harness.dart';
import 'helpers/subscription_fixtures.dart';

const _url = 'https://provider.example/sub';
const _message = 'Сервис в бета-тесте. Мы регулярно улучшаем стабильность '
    'работы VPN и проверяем качество связи. Если возникла проблема, '
    'напишите нам через кнопку поддержки, чтобы мы могли помочь.';

Finder get _button => find.byType(ConnectionButton);
Finder get _compact => find.byType(CompactConnectButton);
Finder get _dashboard => find.byType(ConnectionStatusWidget);
Finder get _panel => find.byType(ConnectionPanel);
CountryFlag _tileFlag(WidgetTester tester, String name) =>
    tester.widget<CountryFlag>(
      find
          .descendant(
            of: find.widgetWithText(ServerSelectionTile, name),
            matching: find.byType(CountryFlag),
          )
          .first,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => setUpHomeDependencies());

  testWidgets(
      'без подписки дашборд сверху, за ним круглая кнопка подключения и список',
      (
    tester,
  ) async {
    await bootHome(tester, const Size(405, 888));
    expect(_button.hitTestable(), findsOneWidget);
    expect(connectionLabel(tester), 'Connect');
    expect(find.text('No available servers'), findsOneWidget);
    final dashboardRect = tester.getRect(_dashboard);
    final buttonRect = tester.getRect(_button);
    expect(buttonRect.top, greaterThan(dashboardRect.bottom));
    expect(buttonRect.bottom, lessThan(800));
    expect(find.byType(CountryFlag), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'порядок блоков (дашборд → кнопка → текст/ссылки → серверы) и сворачивание шапки',
      (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 24);
    tester.view.viewPadding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await bootHome(
      tester,
      const Size(390, 800),
      subscription: _fixture(many: true),
    );
    final dashboardRect = tester.getRect(_dashboard);
    final buttonRect = tester.getRect(_button);
    expect(dashboardRect.top, lessThan(80));
    expect(buttonRect.top, greaterThan(dashboardRect.bottom));
    expect(_compact.hitTestable(), findsNothing);

    final download = tester.getCenter(find.text('Download'));
    final upload = tester.getCenter(find.text('Upload'));
    final ping = tester.getCenter(find.text('Ping'));
    final traffic = tester.getCenter(find.text('Traffic'));
    expect(download.dx, lessThan(upload.dx));
    expect(download.dy, closeTo(upload.dy, 1));
    expect(ping.dy, greaterThan(download.dy));
    expect(ping.dy, closeTo(traffic.dy, 1));
    expect(ping.dx, closeTo(download.dx, 1));
    expect(traffic.dx, closeTo(upload.dx, 1));
    expect(
      find.descendant(of: _dashboard, matching: find.byType(CountryFlag)),
      findsNothing,
    );
    expect(
      find.descendant(of: _panel, matching: find.byType(CountryFlag)),
      findsNothing,
    );
    expect(_tileFlag(tester, 'Berlin-01').country, 'DE');

    final notice = find.text(_message);
    final title = find.text('Test VPN');
    expect(tester.widget<Text>(notice).maxLines, isNull);
    expect(tester.getTopLeft(notice).dy, greaterThan(buttonRect.bottom));
    for (final label in ['Website', 'Bot', 'Support']) {
      final link = find.text(label).hitTestable();
      expect(link, findsOneWidget);
      expect(
        tester.getBottomLeft(link).dy,
        lessThan(tester.getTopLeft(title).dy),
      );
    }
    final add = find.byTooltip('Add').hitTestable();
    expect(
      tester.getBottomLeft(notice).dy,
      lessThan(tester.getTopLeft(add).dy),
    );

    final scroll = tester.state<ScrollableState>(verticalScrollable).position;
    scroll.jumpTo(120);
    await tester.pumpAndSettle();
    final alphas = tester
        .widgetList<Opacity>(
          find.ancestor(
            of: _panel,
            matching: find.byType(Opacity),
          ),
        )
        .map((widget) => widget.opacity);
    expect(alphas.any((alpha) => alpha > 0 && alpha < 1), isTrue);

    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(_button.hitTestable(), findsNothing);
    expect(_dashboard.hitTestable(), findsNothing);
    expect(_compact.hitTestable(), findsOneWidget);
    expect(find.text('Website').hitTestable(), findsNothing);

    final server =
        find.widgetWithText(ServerSelectionTile, 'Tokyo-8').hitTestable();
    await tester.tap(server);
    await tester.pumpAndSettle();
    expect(tester.widget<ServerSelectionTile>(server).selected, isTrue);

    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(_button.hitTestable(), findsOneWidget);
    expect(_compact.hitTestable(), findsNothing);
    await tester.scrollUntilVisible(
      find.widgetWithText(ServerSelectionTile, 'Tokyo-8'),
      120,
      scrollable: verticalScrollable,
    );
    await tester.pumpAndSettle();
    expect(_tileFlag(tester, 'Tokyo-8').country, 'JP');
    expect(tester.takeException(), isNull);
  });

  testWidgets('320 dp и текст 200%: читаемое объявление, ссылки и серверы', (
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

    final details = find.byTooltip('Другие ссылки');
    await tester.ensureVisible(details);
    await tester.pumpAndSettle();
    final notice = find.text(_message);
    expect(tester.getSize(notice).height, greaterThan(150));
    expect(tester.widget<Text>(notice).maxLines, isNull);
    await tester.tap(details.hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Extra provider link 1'), findsOneWidget);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(verticalScrollable).position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.byType(ServerSelectionTile).hitTestable(), findsWidgets);
    expect(_compact.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('широкое окно: слева сервис и серверы, справа дашборд и кнопка', (
    tester,
  ) async {
    await bootHome(
      tester,
      const Size(900, 540),
      subscription: _fixture(many: true),
    );
    final firstTile =
        find.widgetWithText(ServerSelectionTile, 'Berlin-01').hitTestable();
    expect(
      tester.getCenter(firstTile).dx,
      lessThan(tester.getCenter(_button).dx),
    );
    expect(
      tester.getCenter(find.text(_message)).dx,
      lessThan(tester.getCenter(_dashboard).dx),
    );
    expect(
      tester.getTopLeft(_button).dy,
      greaterThan(tester.getBottomLeft(_dashboard).dy),
    );
    expect(tester.getSize(_dashboard).height, lessThan(150));
    final position = tester.state<ScrollableState>(verticalScrollable).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(firstTile, findsNothing);
    position.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.tap(firstTile);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(390, 790);
    await tester.pumpAndSettle();
    final mobileTile = find.widgetWithText(ServerSelectionTile, 'Berlin-01');
    await tester.scrollUntilVisible(
      mobileTile,
      120,
      scrollable: verticalScrollable,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<ServerSelectionTile>(mobileTile).selected, isTrue);
    expect(connectionLabel(tester), 'Connect');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'на Windows отображается локальный флаг выбранного сервера',
    (tester) async {
      await bootHome(tester, const Size(900, 540), subscription: _fixture());
      final flag = find
          .descendant(
            of: find.byType(ServerSelectionTile),
            matching: find.byType(CountryFlag),
          )
          .first;
      final loader = find.descendant(
        of: flag,
        matching: find.byWidgetPredicate((widget) => widget is FutureBuilder),
      );
      await tester.runAsync(() => tester.widget<FutureBuilder>(loader).future!);
      await tester.pumpAndSettle();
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

  testWidgets('короткое окно: скролл дашборда/кнопки и форма над клавиатурой', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await bootHome(
      tester,
      const Size(568, 320),
      subscription: _fixture(many: true),
    );
    expect(tester.getTopLeft(_dashboard).dy, lessThan(80));
    await tester.scrollUntilVisible(
      find.widgetWithText(ServerSelectionTile, 'Tokyo-8'),
      120,
      scrollable: verticalScrollable,
    );
    expect(find.byType(ServerSelectionTile).hitTestable(), findsWidgets);
    expect(_dashboard.hitTestable(), findsNothing);

    await GetIt.instance<SubscriptionController>().remove();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      _button,
      -120,
      scrollable: verticalScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(_button.hitTestable());
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'VPN://subscribe?data=test&sig=test',
    );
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
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ошибка видна в компактной шапке после прокрутки при тексте 200%',
      (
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
    final last = find.widgetWithText(ServerSelectionTile, 'Tokyo-8');
    await tester.scrollUntilVisible(last, 120, scrollable: verticalScrollable);
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(verticalScrollable).position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(_compact.hitTestable(), findsOneWidget);
    await tester.tap(last.hitTestable());
    await tester.pumpAndSettle();
    expect(tester.widget<ServerSelectionTile>(last).selected, isTrue);
    await tester.tap(_compact.hitTestable());
    await tester.pumpAndSettle();
    expect(service.attemptedNode?.name, 'Tokyo-8');
    expect(
      find.text('В этой сборке отсутствует сетевое ядро').hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('круглая кнопка включает и отключает VPN', (tester) async {
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(390, 800),
      subscription: _fixture(),
      service: session,
    );
    await tester.tap(_button.hitTestable());
    await tester.pump();
    expect(session.currentState, vpn.ConnectionState.connecting);
    expect(tester.widget<ConnectionButton>(_button).onPressed, isNull);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(session.currentState, vpn.ConnectionState.connected);
    expect(connectionLabel(tester), 'Disconnect');
    expect(_tileFlag(tester, 'Berlin-01').country, 'DE');
    await tester.tap(_button.hitTestable());
    await tester.pump();
    expect(session.currentState, vpn.ConnectionState.disconnecting);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(session.currentState, vpn.ConnectionState.disconnected);
    expect(connectionLabel(tester), 'Connect');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'активная сессия сохраняет флаг, таймер и метрики при замене подписки', (
    tester,
  ) async {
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
    final timer = find.descendant(of: _button, matching: find.text('00:02:04'));
    expect(timer.hitTestable(), findsOneWidget);
    expect(find.text('42 ms'), findsOneWidget);
    expect(find.text('4.0 KB/s'), findsOneWidget);
    expect(find.text('2.0 KB/s'), findsOneWidget);
    expect(find.text('1.5 KB'), findsOneWidget);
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
    // Тестовая сессия не передаёт origin, поэтому карточка не помечается
    // активной, но выбор другого сервера при подключении уже разрешён.
    expect(tile.active, isFalse);
    expect(tile.onTap, isNotNull);
    expect(connectionLabel(tester), 'Disconnect');
    final action = find.bySemanticsLabel('Disconnect, $title');
    expect(action, findsOneWidget);
    expect(tester.getSemantics(action).getSemanticsData().value, '00:02:04');
    expect(timer.hitTestable(), findsOneWidget);
    final scroll = tester.state<ScrollableState>(verticalScrollable).position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    final compactFlag = tester.widget<CountryFlag>(
      find.descendant(of: _compact, matching: find.byType(CountryFlag)).first,
    );
    expect(compactFlag.country, 'DE');
    expect(tester.takeException(), isNull);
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
    expect(find.byTooltip('Refresh').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Subscription').hitTestable());
    await tester.pumpAndSettle();
    expect(
      find.byTooltip('Refresh subscription').hitTestable(),
      findsOneWidget,
    );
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
            for (var i = 1; i <= 8; i++)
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
