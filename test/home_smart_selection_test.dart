import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/connection/widgets/connection_status_panel.dart';
import 'package:fetu/features/connection/widgets/smart_selection_button.dart';
import 'package:fetu/features/servers/models/smart_select_api.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/widgets/node_protocol_menu.dart';
import 'package:fetu/features/subscription/widgets/server_entry.dart';
import 'package:fetu/features/subscription/widgets/server_selection_tile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/home_test_harness.dart';
import 'helpers/subscription_fixtures.dart';
import 'mocks/mock_vpn_method_channel.dart';

const _window = Size(900, 520);
const _fastHost = 'fast.example';

Finder get _smartButton => find.byType(SmartSelectionButton);

Finder _tile(String name) => find.widgetWithText(ServerSelectionTile, name);

bool _active(WidgetTester tester, String name) =>
    tester.widget<ServerSelectionTile>(_tile(name)).active;

VpnConnectionService _mock() => VpnConnectionService(mode: VpnServiceMode.mock);

/// Отключает mock-туннель, чтобы тест не оставлял активных таймеров.
Future<void> _finish(WidgetTester tester, VpnConnectionService session) async {
  await tester.runAsync(session.disconnect);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('на телефоне умный выбор подключает лучший сервер без пинга', (
    tester,
  ) async {
    await setUpHomeDependencies(tcpProbe: _probe);
    final session = _mock();
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: _fixture(),
      service: session,
    );
    await tester.tap(_smartButton.hitTestable());
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      _tile('Tokyo'),
      120,
      scrollable: verticalScrollable,
    );
    await tester.pumpAndSettle();

    // Умный выбор сам подключает лучший сервер: карточка становится активной.
    expect(
      tester.widget<SmartSelectionButton>(_smartButton).isSelected,
      isTrue,
    );
    expect(session.currentNode?.name, 'Tokyo');
    // В строке сервера пинг не показывается — только статус соединения.
    expect(
      find.descendant(
        of: _tile('Tokyo'),
        matching: find.textContaining('ms'),
      ),
      findsNothing,
    );
    expect(_active(tester, 'Tokyo'), isFalse);
    await _finish(tester, session);
  });

  for (final succeeds in [true, false]) {
    testWidgets(
        'обновление на телефоне сохраняет действия и показывает статус над выбором '
        '(${succeeds ? 'успех' : 'ошибка'})', (tester) async {
      const url = 'https://provider.example/sub';
      // Ответ и завершение принадлежат той же реальной зоне, что и запрос.
      final (response, completed) = (await tester.runAsync(
        () async => (Completer<String>(), Completer<void>()),
      ))!;
      final fixture = {
        ..._fixture(),
        'update': {'url': url},
      };
      await setUpHomeDependencies(
        fetcher: (requestedUrl) {
          expect(requestedUrl, url);
          return response.future;
        },
      );
      await bootHome(tester, const Size(390, 820), subscription: fixture);
      final more = find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == 'More actions',
      );
      final scroll = tester.state<ScrollableState>(verticalScrollable).position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pumpAndSettle();

      // Обновление больше не висит отдельной иконкой: только меню «⋯».
      expect(find.byTooltip('Refresh'), findsNothing);
      final moreCenterBefore = tester.getCenter(more);
      final smartTopBefore = tester.getTopLeft(_smartButton).dy;
      final subscriptions = GetIt.instance<SubscriptionController>();
      final original = subscriptions.subscription;
      void onChanged() {
        if (subscriptions.refreshStatus?.inProgress == false &&
            !completed.isCompleted) {
          completed.complete();
        }
      }

      subscriptions.addListener(onChanged);
      try {
        await tester.tap(more.hitTestable());
        await tester.pumpAndSettle();
        final refreshItem = find.text('Refresh subscription');
        expect(find.byType(PopoverTile), findsWidgets);
        expect(refreshItem, findsOneWidget);
        expect(
          find.text('Download a fresh list of servers'),
          findsOneWidget,
        );
        expect(find.text('Account & plan'), findsOneWidget);
        expect(find.text('Plan, traffic, and devices'), findsOneWidget);
        expect(find.text('Remove subscription'), findsOneWidget);
        expect(
          find.text('Remove this provider from the device'),
          findsOneWidget,
        );
        expect(
          tester.getTopLeft(refreshItem).dy,
          lessThan(tester.getTopLeft(find.text('Account & plan')).dy),
        );
        expect(
          tester.getTopLeft(find.text('Account & plan')).dy,
          lessThan(tester.getTopLeft(find.text('Remove subscription')).dy),
        );
        // Пункт меню запускает onSelected после закрытия оверлея, поэтому
        // сначала прокручиваем анимацию закрытия, затем — реальный HTTP.
        await tester.tap(refreshItem);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        // Пока идёт обновление, единственное действие шапки отключено.
        expect(more.hitTestable(), findsOneWidget);
        expect(tester.getCenter(more), moreCenterBefore);
        expect(
          tester.widget<IconButton>(more).onPressed,
          isNull,
        );
        void expectStatusAboveSmart(String text, {bool isError = false}) {
          final status = find.text(text);
          expect(status.hitTestable(), findsOneWidget);
          if (isError) {
            expect(
              tester.getTopLeft(status).dy,
              greaterThan(tester.getBottomLeft(more).dy),
            );
          } else {
            expect(tester.getTopLeft(_smartButton).dy, smartTopBefore);
          }
          expect(
            tester.getBottomLeft(status).dy,
            lessThan(tester.getTopLeft(_smartButton).dy),
          );
        }

        expectStatusAboveSmart('Updating subscription…');
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(ConnectionStatusPanel),
            matching: find.byType(LinearProgressIndicator),
          ),
          findsNothing,
          reason: 'индикатор обновления не дублируется в панели подключения',
        );
        await tester.runAsync(() async {
          if (succeeds) {
            response.complete(asJson({...fixture, 'name': 'Updated VPN'}));
          } else {
            response.completeError(
              DioException(
                requestOptions: RequestOptions(path: url),
                type: DioExceptionType.connectionError,
              ),
            );
          }
        });
        // Обновление запущено в fake-зоне, поэтому готовый ответ принимает
        // pump; runAsync нужен только чтобы дать отработать isolate-парсеру.
        for (var i = 0; i < 100 && !completed.isCompleted; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
        }
        expect(completed.isCompleted, isTrue);
        await tester.pumpAndSettle();
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expectStatusAboveSmart(
          succeeds
              ? 'Subscription updated'
              : 'Network unavailable or the subscription server did not respond',
          isError: !succeeds,
        );
        expect(tester.widget<IconButton>(more).onPressed, isNotNull);
        if (succeeds) {
          expect(subscriptions.subscription?.name, 'Updated VPN');
        } else {
          expect(subscriptions.subscription, same(original));
        }
        // Плашка «обновлено» снимается по таймеру в 4 секунды.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      } finally {
        subscriptions.removeListener(onChanged);
      }
    });
  }

  testWidgets('запоздалый умный выбор не перезаписывает ручной',
      (tester) async {
    final pending = Completer<Duration?>();
    await setUpHomeDependencies(
      tcpProbe: (host, port, timeout) =>
          host == _fastHost ? pending.future : _probe(host, port, timeout),
    );
    final session = _mock();
    await bootHome(tester, _window, subscription: _fixture(), service: session);

    await tester.tap(_smartButton);
    await tester.pump();
    expect(tester.widget<SmartSelectionButton>(_smartButton).isLoading, isTrue);
    await tester.tap(_tile('Berlin'));
    await tester.pump();
    expect(
      tester.widget<ServerSelectionTile>(_tile('Berlin')).selected,
      isTrue,
    );

    pending.complete(const Duration(milliseconds: 20));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // Ручной выбор победил: туннель на Berlin, рекомендация не применилась.
    expect(session.currentNode?.name, 'Berlin');
    expect(_active(tester, 'Berlin'), isTrue);
    expect(_active(tester, 'Tokyo'), isFalse);
    final berlinMenu = tester.widget<NodeProtocolMenu>(
      find.descendant(
        of: _tile('Berlin'),
        matching: find.byType(NodeProtocolMenu),
      ),
    );
    expect(
      berlinMenu.actual,
      isNotNull,
      reason: 'ручной выбор по-прежнему подсвечивает активный протокол',
    );
    expect(
      tester.widget<SmartSelectionButton>(_smartButton).isSelected,
      isFalse,
    );
    await _finish(tester, session);
  });

  testWidgets('умный выбор не меняет узел после неудачного подключения', (
    tester,
  ) async {
    final pending = Completer<Duration?>();
    final session = RejectedHomeSession();
    await setUpHomeDependencies(
      tcpProbe: (host, port, timeout) =>
          host == _fastHost ? pending.future : _probe(host, port, timeout),
    );
    await bootHome(tester, _window, subscription: _fixture(), service: session);

    await tester.tap(_smartButton);
    await tester.pump();
    await tester.tap(_tile('Berlin'));
    await tester.pump();
    expect(session.attemptedNode?.name, 'Berlin');

    pending.complete(const Duration(milliseconds: 20));
    await tester.pumpAndSettle();
    // Запоздалая рекомендация не запускает подключение к другому узлу.
    expect(session.attemptedNode?.name, 'Berlin');
    expect(_active(tester, 'Tokyo'), isFalse);
  });

  testWidgets('совпадающий ID не путает активный сервер с соседним', (
    tester,
  ) async {
    await setUpHomeDependencies(tcpProbe: _probe);
    final session = _mock();
    await bootHome(
      tester,
      _window,
      subscription: _fixture(sameId: true),
      service: session,
    );

    await tester.tap(_smartButton);
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SmartSelectionButton>(_smartButton).isSelected,
      isTrue,
    );
    expect(session.currentNode?.name, 'Tokyo');
    expect(_active(tester, 'Berlin'), isFalse);

    // Тап по соседу с тем же id переключает туннель именно на него.
    await tester.tap(_tile('Berlin'));
    await tester.pumpAndSettle();
    expect(session.currentNode?.name, 'Berlin');
    expect(_active(tester, 'Berlin'), isTrue);
    expect(_active(tester, 'Tokyo'), isFalse);
    expect(
      tester.widget<SmartSelectionButton>(_smartButton).isSelected,
      isFalse,
    );
    await _finish(tester, session);
  });
  testWidgets('после неудачи доступны ручной выбор и новый замер',
      (tester) async {
    var reachable = false;
    await setUpHomeDependencies(
      tcpProbe: (host, port, timeout) async =>
          reachable ? await _probe(host, port, timeout) : null,
    );
    final session = _mock();
    await bootHome(tester, _window, subscription: _fixture(), service: session);

    await tester.tap(_smartButton);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Could not recommend a server. Try again or choose manually.',
      ),
      findsOneWidget,
    );
    // Без рекомендации туннель не запускается, серверы остаются доступны.
    expect(find.text('Not protected'), findsOneWidget);
    expect(_active(tester, 'Tokyo'), isFalse);

    reachable = true;
    await tester.tap(_smartButton);
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SmartSelectionButton>(_smartButton).isSelected,
      isTrue,
    );
    expect(session.currentNode?.name, 'Tokyo');
    await _finish(tester, session);
  });

  testWidgets('строка без города, выбор канала — окошком', (tester) async {
    await setUpHomeDependencies(tcpProbe: _probe);
    await bootHome(tester, _window, subscription: _fixture());

    // Город не дублируется в строке: название уже содержит страну.
    expect(find.textContaining('Amsterdam'), findsNothing);

    // Протоколы — в компактном меню канала прямо на карточке.
    final menu = find.descendant(
      of: find.byType(ServerEntry),
      matching: find.byType(NodeProtocolMenu),
    );
    await tester.scrollUntilVisible(
      menu.first,
      120,
      scrollable: verticalScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(menu.first);
    await tester.pumpAndSettle();

    // Компактное окошко рядом с бейджем, а не полноэкранная шторка.
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Auto'), findsWidgets);
    expect(find.text('Hysteria 2'), findsOneWidget);
  });

  testWidgets(
      'одноканальный сервер показывает тихую подпись справа и подключается '
      'при тапе по ней', (tester) async {
    final sub = {
      ...minimalSubscription(
        nodes: [
          _node('berlin', 'Berlin', 'slow.example'),
          {
            'id': 'oslo',
            'name': 'Oslo',
            'country': 'NO',
            'domains': [
              {'address': _fastHost, 'type': 'domain', 'status': 'active'},
            ],
            'protocols': [
              {
                'type': 'vless',
                'port': 443,
                'credentials': {
                  'uuid': '11111111-1111-1111-1111-111111111111',
                  'transport': 'ws',
                },
              },
            ],
          },
        ],
      ),
    };

    await setUpHomeDependencies(tcpProbe: _probe);
    final session = _mock();
    await bootHome(tester, _window, subscription: sub, service: session);

    await tester.scrollUntilVisible(
      _tile('Oslo'),
      120,
      scrollable: verticalScrollable,
    );
    await tester.pumpAndSettle();

    // Одноканальный узел показывает короткую подпись справа, без пилюли-меню.
    final osloMenu = find.descendant(
      of: _tile('Oslo'),
      matching: find.byType(NodeProtocolMenu),
    );
    expect(osloMenu, findsNothing);
    final wsLabel = find.descendant(
      of: _tile('Oslo'),
      matching: find.text('VLESS WS'),
    );
    expect(wsLabel, findsOneWidget);
    expect(find.textContaining('· VLESS'), findsNothing);

    // Тап по правой подписи протокола подключает сам сервер.
    await tester.tap(wsLabel);
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(session.currentNode?.name, 'Oslo');
    await _finish(tester, session);
  });

  testWidgets('узел-заглушка умного выбора скрыт из ручного списка', (
    tester,
  ) async {
    await setUpHomeDependencies(tcpProbe: _probe);
    final fixture = {
      ...minimalSubscription(
        nodes: [
          _node('autopilot', 'Autopilot', 'auto.example'),
          _node('berlin', 'Berlin', 'slow.example'),
        ],
      ),
      'branding': {
        'app_name': 'Fetu',
        'features': {
          'smart_selection': {
            'enabled': true,
            'hide_node_ids': ['autopilot'],
          },
        },
      },
    };
    await bootHome(tester, _window, subscription: fixture);

    // Заглушка не рендерится, обычный сервер остался.
    expect(find.text('Autopilot'), findsNothing);
    expect(find.widgetWithText(ServerSelectionTile, 'Berlin'), findsOneWidget);
    expect(find.byType(SmartSelectionButton), findsOneWidget);
  });

  testWidgets('кнопка умного выбора показывает причину от провайдера', (
    tester,
  ) async {
    await setUpHomeDependencies(
      tcpProbe: _probe,
      smartSelectHandler: (_) async => const SmartSelectApiResponse(
        serverId: 'tokyo',
        reasonText: 'Свободнее на 40%',
      ),
    );
    final fixture = {
      ...minimalSubscription(
        nodes: [
          _node('berlin', 'Berlin', 'slow.example'),
          _node('tokyo', 'Tokyo', _fastHost),
        ],
      ),
      'branding': {
        'app_name': 'Fetu',
        'features': {
          'smart_selection': true,
          'smart_selection_url': 'https://api.example/smart',
        },
      },
    };
    final session = _mock();
    await bootHome(tester, _window, subscription: fixture, service: session);

    await tester.tap(_smartButton.hitTestable());
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.text('Свободнее на 40%'), findsOneWidget);

    // При обновлении подписки (например, на возврате из фона) умный выбор
    // не сбрасывается на обычный сервер и сохраняет подпись причины.
    await tester.runAsync(() async {
      await GetIt.instance<SubscriptionController>().addFromRaw(
        asJson({...fixture, 'name': 'Refreshed VPN'}),
      );
    });
    await tester.pumpAndSettle();

    expect(
      tester.widget<SmartSelectionButton>(_smartButton).isSelected,
      isTrue,
    );
    expect(find.text('Свободнее на 40%'), findsOneWidget);
    expect(_active(tester, 'Tokyo'), isFalse);
    await _finish(tester, session);
  });

  testWidgets('старая подписка без hide_node_ids: «Автопилот» не показан', (
    tester,
  ) async {
    await setUpHomeDependencies(tcpProbe: _probe);
    final fixture = {
      ...minimalSubscription(
        nodes: [
          {..._node('eu-1', '🇪🇺 Автопилот (Лучший)', 'auto.example')},
          _node('berlin', 'Berlin', 'slow.example'),
          _node('tokyo', 'Tokyo', _fastHost),
        ],
      ),
      // Форма до v2.1: только булев флаг, без hide_node_ids.
      'branding': {
        'app_name': 'Fetu',
        'features': {'smart_selection': true},
      },
    };
    await bootHome(tester, _window, subscription: fixture);

    expect(find.textContaining('Автопилот'), findsNothing);
    expect(find.byType(SmartSelectionButton), findsOneWidget);
    expect(find.widgetWithText(ServerSelectionTile, 'Berlin'), findsOneWidget);
  });

  testWidgets(
      'при подключении умный выбор не подсвечивает сервер в списке и '
      'сбрасывается после отключения', (tester) async {
    await setUpHomeDependencies(tcpProbe: _probe);
    final session = _mock();
    await bootHome(tester, _window, subscription: _fixture(), service: session);

    await tester.tap(_smartButton.hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    // Пока идёт подключение: карточка умного выбора в процессе, строки списка спокойны.
    final whileConnecting = tester.widget<SmartSelectionButton>(_smartButton);
    expect(whileConnecting.isConnecting, isTrue);
    expect(whileConnecting.isSelected, isFalse);
    expect(
      tester.widget<ServerSelectionTile>(_tile('Tokyo')).selected,
      isFalse,
    );
    expect(
      tester.widget<ServerSelectionTile>(_tile('Berlin')).selected,
      isFalse,
    );

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    final whileConnected = tester.widget<SmartSelectionButton>(_smartButton);
    expect(whileConnected.isSelected, isTrue);
    expect(whileConnected.isConnecting, isFalse);

    // Активный узел умного выбора не получает ни метки, ни подсветки:
    // единственный акцент — сама карточка умного выбора.
    final smartTokyo = tester.widget<ServerSelectionTile>(_tile('Tokyo'));
    expect(smartTokyo.active, isFalse);
    expect(smartTokyo.selected, isFalse);
    expect(find.text('Current'), findsNothing);
    final tokyoMenu = tester.widget<NodeProtocolMenu>(
      find.descendant(
        of: _tile('Tokyo'),
        matching: find.byType(NodeProtocolMenu),
      ),
    );
    expect(
      tokyoMenu.actual,
      isNull,
      reason: 'фактический канал не должен красить протокол в умном режиме',
    );
    expect(
      find.descendant(of: _tile('Berlin'), matching: find.text('Current')),
      findsNothing,
    );

    await _finish(tester, session);

    // После отключения умный выбор не остаётся «Подключено» при «Не защищено».
    final afterDisconnect = tester.widget<SmartSelectionButton>(_smartButton);
    expect(afterDisconnect.isSelected, isFalse);
    expect(afterDisconnect.isConnecting, isFalse);
    expect(find.text('Current'), findsNothing);
    expect(find.text('Not protected'), findsOneWidget);
  });

  testWidgets(
      'переключение между серверами сразу показывает процесс на новом узле '
      'без залипания предыдущего', (tester) async {
    await setUpHomeDependencies(tcpProbe: _probe);
    final channel = _HoldReloadChannel();
    addTearDown(channel.dispose);
    final session = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
    );
    await bootHome(tester, _window, subscription: _fixture(), service: session);

    // Подключаемся к Berlin.
    await tester.tap(_tile('Berlin').hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(_active(tester, 'Berlin'), isTrue);

    // Тапаем Tokyo: reloadConfig удерживаем на Completer.
    await tester.tap(_tile('Tokyo').hitTestable());
    await tester.pump();
    await tester.pump();

    final berlinMid = tester.widget<ServerSelectionTile>(_tile('Berlin'));
    final tokyoMid = tester.widget<ServerSelectionTile>(_tile('Tokyo'));
    expect(berlinMid.active, isFalse);
    expect(berlinMid.busy, isFalse);
    expect(tokyoMid.selected, isTrue);
    expect(tokyoMid.busy, isFalse);

    channel.completeReload();
    await tester.pumpAndSettle();

    expect(_active(tester, 'Berlin'), isFalse);
    expect(_active(tester, 'Tokyo'), isTrue);
    await _finish(tester, session);
  });

  testWidgets(
      'переключение с обычного сервера на умный выбор переводит карточку в '
      'подключение, а строки списка держит спокойными', (tester) async {
    await setUpHomeDependencies(tcpProbe: _probe);
    final channel = _HoldReloadChannel();
    addTearDown(channel.dispose);
    final session = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
    );
    await bootHome(tester, _window, subscription: _fixture(), service: session);

    await tester.tap(_tile('Berlin').hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(_active(tester, 'Berlin'), isTrue);

    // Нажимаем «Умный выбор»: он выберет быстрый Tokyo и начнёт reloadConfig.
    await tester.tap(_smartButton.hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();

    final smartMid = tester.widget<SmartSelectionButton>(_smartButton);
    final berlinMid = tester.widget<ServerSelectionTile>(_tile('Berlin'));
    final tokyoMid = tester.widget<ServerSelectionTile>(_tile('Tokyo'));
    expect(smartMid.isConnecting, isTrue);
    expect(smartMid.isSelected, isFalse);
    expect(berlinMid.active, isFalse);
    expect(berlinMid.busy, isFalse);
    expect(tokyoMid.active, isFalse);
    expect(tokyoMid.busy, isFalse);

    channel.completeReload();
    await tester.pumpAndSettle();

    final smartAfter = tester.widget<SmartSelectionButton>(_smartButton);
    expect(smartAfter.isSelected, isTrue);
    expect(smartAfter.isConnecting, isFalse);
    await _finish(tester, session);
  });
}

class _HoldReloadChannel extends MockVpnMethodChannel {
  Completer<void>? _pendingReload;

  @override
  Future<void> reloadConfig(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    final gate = Completer<void>();
    _pendingReload = gate;
    await gate.future;
    await super.reloadConfig(
      configJson,
      killSwitchEnabled: killSwitchEnabled,
    );
  }

  void completeReload() {
    final gate = _pendingReload;
    _pendingReload = null;
    if (gate != null && !gate.isCompleted) {
      gate.complete();
    }
  }
}

Future<Duration?> _probe(String host, int _, Duration __) async =>
    Duration(milliseconds: host == _fastHost ? 20 : 90);

Map<String, dynamic> _fixture({bool sameId = false}) => {
      ...minimalSubscription(
        nodes: [
          _node('berlin', 'Berlin', 'slow.example'),
          _node(sameId ? 'berlin' : 'tokyo', 'Tokyo', _fastHost),
        ],
      ),
      'branding': {
        'app_name': 'Fetu',
        'features': {'smart_selection': true},
      },
    };

Map<String, dynamic> _node(String id, String name, String host) => {
      ...validNode(id: id),
      'name': name,
      'domains': [
        {'address': host, 'type': 'domain', 'status': 'active'},
      ],
    };
