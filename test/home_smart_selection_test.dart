import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fetu/features/connection/widgets/connection_button.dart';
import 'package:fetu/features/connection/widgets/connection_panel.dart';
import 'package:fetu/features/connection/widgets/smart_selection_button.dart';
import 'package:fetu/features/servers/models/smart_select_api.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/ui_experience_mode.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/widgets/node_protocol_menu.dart';
import 'package:fetu/features/subscription/widgets/server_entry.dart';
import 'package:fetu/features/subscription/widgets/server_selection_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'helpers/home_test_harness.dart';
import 'helpers/subscription_fixtures.dart';

const _window = Size(900, 520);
const _fastHost = 'fast.example';

Finder get _smartButton => find.byType(SmartSelectionButton);

Finder _tile(String name) => find.widgetWithText(ServerSelectionTile, name);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('на телефоне умный выбор показывает лучший сервер и его пинг', (
    tester,
  ) async {
    await setUpHomeDependencies(tcpProbe: _probe);
    await bootHome(tester, const Size(390, 820), subscription: _fixture());
    await tester.tap(_smartButton.hitTestable());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      _tile('Tokyo'),
      120,
      scrollable: verticalScrollable,
    );
    await tester.pumpAndSettle();

    expect(tester.widget<ServerSelectionTile>(_tile('Tokyo')).selected, isTrue);
    expect(
      find.descendant(of: _tile('Tokyo'), matching: find.text('20 ms')),
      findsOneWidget,
    );
    expect(connectionLabel(tester), 'Connect');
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
      Finder actionNamed(String label) => find.byWidgetPredicate(
            (widget) => widget is IconButton && widget.tooltip == label,
          );
      final refresh = actionNamed('Refresh');
      final actions = [refresh, actionNamed('Remove'), actionNamed('Add')];
      final scroll = tester.state<ScrollableState>(verticalScrollable).position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pumpAndSettle();

      final positions = [
        for (final action in actions) tester.getCenter(action),
      ];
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
        // Настоящая подписка парсится в isolate, вне FakeAsync.
        await tester.runAsync(() => tester.tap(refresh.hitTestable()));
        await tester.pump();
        for (var i = 0; i < actions.length; i++) {
          final action = actions[i];
          expect(action.hitTestable(), findsOneWidget);
          expect(tester.getCenter(action), positions[i]);
          expect(tester.widget<IconButton>(action).onPressed, isNull);
        }
        void expectStatusAboveSmart(String text) {
          final status = find.text(text);
          expect(status.hitTestable(), findsOneWidget);
          expect(
            tester.getTopLeft(status).dy,
            greaterThan(tester.getBottomLeft(refresh).dy),
          );
          expect(
            tester.getBottomLeft(status).dy,
            lessThan(tester.getTopLeft(_smartButton).dy),
          );
        }

        expectStatusAboveSmart('Updating subscription…');
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(ConnectionPanel),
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
          await completed.future;
        });
        await tester.pumpAndSettle();
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expectStatusAboveSmart(
          succeeds
              ? 'Subscription updated'
              : 'Network unavailable or the subscription server did not respond',
        );
        expect(tester.widget<IconButton>(refresh).onPressed, isNotNull);
        if (succeeds) {
          expect(subscriptions.subscription?.name, 'Updated VPN');
        } else {
          expect(subscriptions.subscription, same(original));
        }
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
    await bootHome(tester, _window, subscription: _fixture());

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
    await tester.pumpAndSettle();

    expect(
      tester.widget<ServerSelectionTile>(_tile('Berlin')).selected,
      isTrue,
    );
    expect(
      tester.widget<ServerSelectionTile>(_tile('Tokyo')).selected,
      isFalse,
    );
    expect(
      tester.widget<SmartSelectionButton>(_smartButton).isSelected,
      isFalse,
    );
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

    await tester.tap(_tile('Berlin'));
    await tester.pumpAndSettle();
    await tester.tap(_smartButton);
    await tester.pump();
    await tester.tap(find.byType(ConnectionButton).hitTestable());
    await tester.pump();
    expect(session.attemptedNode?.name, 'Berlin');

    pending.complete(const Duration(milliseconds: 20));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ServerSelectionTile>(_tile('Berlin')).selected,
      isTrue,
    );
    expect(
      tester.widget<ServerSelectionTile>(_tile('Tokyo')).selected,
      isFalse,
    );
  });

  testWidgets('совпадающий ID не делает ручной выбор рекомендацией', (
    tester,
  ) async {
    await setUpHomeDependencies(tcpProbe: _probe);
    await bootHome(tester, _window, subscription: _fixture(sameId: true));

    await tester.tap(_smartButton);
    await tester.pumpAndSettle();
    expect(tester.widget<ServerSelectionTile>(_tile('Tokyo')).selected, isTrue);
    expect(
      tester.widget<SmartSelectionButton>(_smartButton).isSelected,
      isTrue,
    );
    expect(tester.widget<ServerSelectionTile>(_tile('Berlin')).latencyMs, 90);
    expect(tester.widget<ServerSelectionTile>(_tile('Tokyo')).latencyMs, 20);

    await tester.tap(_tile('Tokyo'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SmartSelectionButton>(_smartButton).isSelected,
      isFalse,
    );
    await tester.tap(_tile('Berlin'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ServerSelectionTile>(_tile('Berlin')).selected,
      isTrue,
    );
    expect(
      tester.widget<SmartSelectionButton>(_smartButton).isSelected,
      isFalse,
    );
  });

  testWidgets('после неудачи доступны ручной выбор и новый замер',
      (tester) async {
    var reachable = false;
    await setUpHomeDependencies(
      tcpProbe: (host, port, timeout) async =>
          reachable ? await _probe(host, port, timeout) : null,
    );
    await bootHome(tester, _window, subscription: _fixture());

    await tester.tap(_smartButton);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Could not recommend a server. Try again or choose manually.',
      ),
      findsOneWidget,
    );
    expect(find.byType(ConnectionButton).hitTestable(), findsOneWidget);
    // Без рекомендации «Старт» берёт первый сервер, а не подбирает его скорером.
    expect(connectionLabel(tester), 'Connect');
    expect(
      tester.widget<ServerSelectionTile>(_tile('Tokyo')).selected,
      isFalse,
    );

    reachable = true;
    await tester.tap(_smartButton);
    await tester.pumpAndSettle();
    expect(tester.widget<ServerSelectionTile>(_tile('Tokyo')).selected, isTrue);
  });

  testWidgets('в расширенном режиме карточка показывает город и меню канала',
      (tester) async {
    await setUpHomeDependencies(tcpProbe: _probe);
    await GetIt.instance<SettingsController>()
        .setMode(UiExperienceMode.advanced);
    await bootHome(tester, _window, subscription: _fixture());

    // Город остаётся в подписи карточки.
    expect(find.text('Amsterdam'), findsWidgets);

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

    expect(find.text('Auto'), findsWidgets);
    expect(find.text('Hysteria 2'), findsOneWidget);
  });

  testWidgets('в простом режиме на карточках нет протокольного UI', (
    tester,
  ) async {
    await setUpHomeDependencies(tcpProbe: _probe);
    await bootHome(tester, _window, subscription: _fixture());

    expect(find.byType(NodeProtocolMenu), findsNothing);
    // Карточки остались кликабельными, шеврон на месте.
    expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);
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
    await bootHome(tester, _window, subscription: fixture);

    await tester.tap(_smartButton.hitTestable());
    await tester.pumpAndSettle();

    expect(find.text('Свободнее на 40%'), findsOneWidget);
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
