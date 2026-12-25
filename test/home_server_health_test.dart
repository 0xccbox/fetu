import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/servers/models/server_health.dart';
import 'package:fetu/features/subscription/widgets/server_health_dot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/home_test_harness.dart';
import 'helpers/subscription_fixtures.dart';

Map<String, dynamic> _node(
  String id,
  String name,
  String country,
  String host,
) {
  final base = validNode(id: id);
  final tcp = (base['protocols'] as List)
      .cast<Map<String, dynamic>>()
      .where((protocol) => protocol['type'] != 'hysteria2')
      .toList();
  return {
    ...base,
    'name': name,
    'country': country,
    'domains': [
      {
        'address': host,
        'priority': 1,
        'type': 'domain',
        'status': 'active',
      },
    ],
    'protocols': tcp,
  };
}

Map<String, dynamic> _udpNode(String id, String name) => {
      ...udpOnlyNode(id: id),
      'name': name,
      'country': 'NO',
      'domains': [
        {
          'address': 'oslo.example',
          'priority': 1,
          'type': 'domain',
          'status': 'active',
        },
      ],
    };

Future<Duration?> _probe(String host, int port, Duration timeout) async {
  if (host == 'berlin.example') return const Duration(milliseconds: 35);
  return null;
}

Map<String, dynamic> _fixture() => minimalSubscription(
      nodes: [
        _node('berlin', 'Berlin', 'DE', 'berlin.example'),
        _node('tokyo', 'Tokyo', 'JP', 'tokyo.example'),
        _udpNode('oslo', 'Oslo'),
      ],
    );

/// Даёт проверке завершиться и перерисовать список.
Future<void> _waitForHealth(WidgetTester tester, String text) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find.text(text).evaluate().isNotEmpty) return;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => setUpHomeDependencies(tcpProbe: _probe));

  testWidgets(
      'меню «Проверить серверы» показывает отвечающие, молчащие и непроверяемые узлы',
      (tester) async {
    await bootHome(
      tester,
      const Size(390, 900),
      locale: const Locale('ru'),
      subscription: _fixture(),
    );
    expect(find.text('Проверка серверов'), findsNothing);
    expect(find.byType(ServerHealthDot), findsNothing);

    await tester.tap(find.byTooltip('Ещё действия'));
    await tester.pumpAndSettle();
    expect(find.text('Проверить серверы'), findsOneWidget);
    await tester.tap(find.text('Проверить серверы'));
    await _waitForHealth(
      tester,
      'Отвечают: 1 · Не отвечают: 1 · Без проверки: 1',
    );

    expect(
      find.text('Отвечают: 1 · Не отвечают: 1 · Без проверки: 1'),
      findsOneWidget,
    );
    // Итог проверки не подменён сообщением об обновлении подписки.
    expect(find.text('Подписки обновлены'), findsNothing);
    // Отдельной плашки над «Умным выбором сервера» больше нет.
    expect(find.text('Отвечают: 1'), findsNothing);
    final states = tester
        .widgetList<ServerHealthDot>(find.byType(ServerHealthDot))
        .map((dot) => dot.result?.state)
        .toList();
    expect(
      states,
      containsAll([
        ServerHealthState.reachable,
        ServerHealthState.unreachable,
        ServerHealthState.unsupported,
      ]),
    );
    final labels = tester
        .widgetList<Semantics>(find.byType(Semantics))
        .map((widget) => widget.properties.label)
        .whereType<String>();
    expect(labels, contains('Сервер отвечает'));
    expect(labels, contains('Сервер не отвечает'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'ошибка подключения предлагает проверить серверы и показывает итог',
      (tester) async {
    await bootHome(
      tester,
      const Size(390, 900),
      locale: const Locale('ru'),
      subscription: _fixture(),
      service: _FailingSession(),
    );

    await tester.tap(serverRow('Berlin').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Ошибка'), findsOneWidget);
    expect(find.text('Повторить'), findsOneWidget);
    expect(find.text('Ещё'), findsOneWidget);
    expect(find.text('Проверить серверы'), findsNothing);

    await tester.tap(find.text('Ещё'));
    await tester.pumpAndSettle();
    expect(find.text('Проверить все серверы'), findsOneWidget);
    await tester.tap(find.text('Проверить все серверы'));
    await _waitForHealth(
      tester,
      'Отвечают: 1 · Не отвечают: 1 · Без проверки: 1',
    );
    expect(
      find.text('Отвечают: 1 · Не отвечают: 1 · Без проверки: 1'),
      findsOneWidget,
    );
    expect(find.text('Отвечают: 1'), findsNothing);
    expect(find.text('Ошибка'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

/// Сессия, у которой любое подключение падает до запуска туннеля.
class _FailingSession extends VpnConnectionService {
  _FailingSession() : super(mode: VpnServiceMode.mock);

  @override
  Future<void> connect(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const [],
    List<ServerNode> relayCandidates = const [],
    bool isSmart = false,
    String? smartReason,
  }) async {
    throw StateError('connect failed');
  }
}
