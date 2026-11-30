import 'dart:async';

import 'package:fetu/features/connection/widgets/connection_button.dart';
import 'package:fetu/features/connection/widgets/smart_selection_button.dart';
import 'package:fetu/features/subscription/widgets/server_selection_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
    await tester.tap(find.byType(ConnectionButton).hitTestable());
    await tester.pumpAndSettle();

    await tester.tap(_smartButton.hitTestable());
    await tester.pumpAndSettle();

    // Панель подключения занимает почти весь экран: список строится лениво.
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
