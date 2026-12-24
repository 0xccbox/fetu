import 'dart:async';

import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/widgets/node_protocol_menu.dart';
import 'package:fetu/features/subscription/widgets/server_entry.dart';
import 'package:fetu/features/subscription/widgets/server_selection_tile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/home_test_harness.dart';
import 'helpers/subscription_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => setUpHomeDependencies());

  testWidgets(
      'тап по другому серверу при активном VPN переключает узел без Disconnect и даёт отменить',
      (tester) async {
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    final states = <vpn.ConnectionState>[];
    session.stateStream.listen(states.add);
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: _fixture(),
      service: session,
    );

    await tester.tap(serverRow('Berlin').hitTestable());
    await settleConnection(tester);
    expect(session.currentState, vpn.ConnectionState.connected);
    expect(session.currentNode?.name, 'Berlin');

    final tokyo = find.widgetWithText(ServerSelectionTile, 'Tokyo');
    await tester.scrollUntilVisible(
      tokyo,
      120,
      scrollable: verticalScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(tokyo.hitTestable());
    await tester.pumpAndSettle();

    expect(session.currentState, vpn.ConnectionState.connected);
    expect(session.currentNode?.name, 'Tokyo');
    expect(states, isNot(contains(vpn.ConnectionState.disconnecting)));
    expect(tester.widget<ServerSelectionTile>(tokyo).active, isTrue);
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);

    // Тап по прежнему серверу возвращает его тоже без разрыва туннеля.
    await tester.tap(serverRow('Berlin').hitTestable());
    await tester.pumpAndSettle();
    expect(session.currentNode?.name, 'Berlin');
    expect(states, isNot(contains(vpn.ConnectionState.disconnecting)));

    await tester.runAsync(() => session.disconnect());
    await tester.pumpAndSettle();
  });

  testWidgets('во время обновления подписки активный сервер переключается', (
    tester,
  ) async {
    final gate = Completer<String>();
    await GetIt.instance.reset();
    await setUpHomeDependencies(fetcher: (_) => gate.future);
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: {
        ..._fixture(),
        'update': {
          'url': 'https://provider.example/sub',
          'interval': 3600,
        },
      },
      service: session,
    );

    await tester.tap(serverRow('Berlin').hitTestable());
    await settleConnection(tester);
    expect(session.currentNode?.name, 'Berlin');

    final tokyo = find.widgetWithText(ServerSelectionTile, 'Tokyo');
    await tester.scrollUntilVisible(
      tokyo,
      120,
      scrollable: verticalScrollable,
    );
    await tester.pumpAndSettle();

    final controller = GetIt.instance<SubscriptionController>();
    late Future<void> refresh;
    await tester.runAsync(() async {
      refresh = controller.refresh();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pump();
    expect(controller.isLoading, isTrue);
    expect(tester.widget<ServerSelectionTile>(tokyo).onTap, isNotNull);

    await tester.tap(tokyo.hitTestable());
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(session.currentState, vpn.ConnectionState.connected);
    expect(session.currentNode?.name, 'Tokyo');

    await tester.runAsync(() async {
      gate.complete(asJson(_fixture()));
      await refresh;
    });
    await tester.pumpAndSettle();

    await tester.runAsync(() => session.disconnect());
    await tester.pumpAndSettle();
  });

  testWidgets('выбор AnyTLS в шторке канала сохраняется и применяется', (
    tester,
  ) async {
    final session = _RecordingSession();
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: _fixture(),
      service: session,
    );

    await _selectProtocol(tester, 'Berlin', 'AnyTLS');

    final preferences = GetIt.instance<NodeProtocolPreferenceController>();
    expect(preferences.preferenceFor('berlin'), ProtocolType.anytls);

    final scroll = tester.state<ScrollableState>(verticalScrollable).position;
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.tap(serverRow('Berlin').hitTestable());
    await tester.pumpAndSettle();

    expect(session.attemptedNode?.protocol, ProtocolType.anytls);
    expect(session.attemptedCandidates.first.protocol, ProtocolType.anytls);
    expect(tester.takeException(), isNull);
  });

  testWidgets('после обновления подписки меню переключает активный протокол', (
    tester,
  ) async {
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: _fixture(),
      service: session,
    );

    await tester.tap(serverRow('Berlin').hitTestable());
    await settleConnection(tester);
    expect(session.currentNode?.protocol, ProtocolType.hysteria2);

    // Новый снимок подписки: объекты узлов пересозданы, id прежние.
    await tester.runAsync(
      () => GetIt.instance<SubscriptionController>().addFromRaw(
        asJson(_fixture()),
      ),
    );
    await tester.pumpAndSettle();

    final berlin = find.widgetWithText(ServerSelectionTile, 'Berlin');
    expect(tester.widget<ServerSelectionTile>(berlin).active, isTrue);

    await _selectProtocol(tester, 'Berlin', 'AnyTLS');

    expect(session.currentNode?.protocol, ProtocolType.anytls);
    expect(
      GetIt.instance<NodeProtocolPreferenceController>()
          .preferenceFor('berlin'),
      ProtocolType.anytls,
    );

    await tester.runAsync(() => session.disconnect());
    await tester.pumpAndSettle();
  });

  testWidgets('меню канала переключает протокол активного узла на лету', (
    tester,
  ) async {
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: _fixture(),
      service: session,
    );

    await tester.tap(serverRow('Berlin').hitTestable());
    await settleConnection(tester);
    expect(session.currentNode?.protocol, ProtocolType.hysteria2);

    // Язычок активного узла в режиме «Авто» остаётся «Авто» (как у соседей);
    // фактический канал виден в окошке.
    final tongue = find.descendant(
      of: find.ancestor(
        of: find.widgetWithText(ServerSelectionTile, 'Berlin'),
        matching: find.byType(ServerEntry),
      ),
      matching: find.byType(NodeProtocolMenu),
    );
    await tester.scrollUntilVisible(
      tongue,
      120,
      scrollable: verticalScrollable,
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: tongue, matching: find.text('Auto')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tongue, matching: find.textContaining('Hysteria')),
      findsNothing,
    );

    // В окошке фактический канал помечен «Active now».
    await tester.tap(tongue);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Active now'), findsOneWidget);
    await tester.tap(find.text('AnyTLS').last);
    await tester.pumpAndSettle();

    expect(session.currentState, vpn.ConnectionState.connected);
    expect(session.currentNode?.protocol, ProtocolType.anytls);
    expect(
      GetIt.instance<NodeProtocolPreferenceController>()
          .preferenceFor('berlin'),
      ProtocolType.anytls,
    );
    expect(tester.takeException(), isNull);

    await tester.runAsync(() => session.disconnect());
    await tester.pumpAndSettle();
  });
  testWidgets('«Авто» при включённом VPN возвращает лучший канал на лету', (
    tester,
  ) async {
    final session = VpnConnectionService(mode: VpnServiceMode.mock);
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: _fixture(),
      service: session,
    );

    await tester.tap(serverRow('Berlin').hitTestable());
    await settleConnection(tester);
    expect(session.currentNode?.protocol, ProtocolType.hysteria2);

    // Закрепляем AnyTLS на лету.
    await _selectProtocol(tester, 'Berlin', 'AnyTLS');
    expect(session.currentNode?.protocol, ProtocolType.anytls);

    // Возвращаем «Авто»: канал пересчитывается и меняется без разрыва.
    await _selectProtocol(tester, 'Berlin', 'Auto');

    expect(session.currentState, vpn.ConnectionState.connected);
    expect(session.currentNode?.protocol, ProtocolType.hysteria2);
    expect(
      GetIt.instance<NodeProtocolPreferenceController>()
          .preferenceFor('berlin'),
      isNull,
    );
    expect(tester.takeException(), isNull);

    await tester.runAsync(() => session.disconnect());
    await tester.pumpAndSettle();
  });
}

/// Открывает окошко канала на строке [serverName] и выбирает [protocol].
Future<void> _selectProtocol(
  WidgetTester tester,
  String serverName,
  String protocol,
) async {
  final menu = find.descendant(
    of: find.ancestor(
      of: find.widgetWithText(ServerSelectionTile, serverName),
      matching: find.byType(ServerEntry),
    ),
    matching: find.byType(NodeProtocolMenu),
  );
  await tester.scrollUntilVisible(
    menu,
    120,
    scrollable: verticalScrollable,
  );
  await tester.pumpAndSettle();
  await tester.tap(menu);
  await tester.pumpAndSettle();
  await tester.tap(find.text(protocol).last);
  await tester.pumpAndSettle();
}

Map<String, dynamic> _fixture() => minimalSubscription(
      nodes: [
        _node('berlin', 'Berlin', 'DE'),
        _node('tokyo', 'Tokyo', 'JP'),
      ],
    );

Map<String, dynamic> _node(String id, String name, String country) => {
      'id': id,
      'name': name,
      'country': country,
      'domains': [
        {
          'address': '$id.example.com',
          'priority': 1,
          'type': 'domain',
          'status': 'active',
        },
      ],
      'protocols': [
        {
          'type': 'hysteria2',
          'port': 443,
          'priority': 1,
          'password': 'hy2-password',
        },
        {
          'type': 'anytls',
          'port': 8443,
          'priority': 2,
          'password': 'anytls-password',
          'tls_sni': 'cdn.example.com',
          'fp': 'chrome',
        },
      ],
    };

class _RecordingSession extends VpnConnectionService {
  _RecordingSession() : super(mode: VpnServiceMode.mock);

  ServerNode? attemptedNode;
  List<ServerNode> attemptedCandidates = const <ServerNode>[];

  @override
  Future<void> connect(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) async {
    attemptedNode = node;
    attemptedCandidates = fallbackNodes;
  }
}
