import 'dart:async';

import 'package:fetu/features/connection/models/connection_metrics.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/subscription/widgets/server_selection_tile.dart';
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
  final vless =
      (base['protocols'] as List).cast<Map<String, dynamic>>().firstWhere(
            (protocol) => protocol['type'] == 'vless',
          );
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
    'protocols': [vless],
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => setUpHomeDependencies());

  testWidgets(
      'во время подключения выбор другого сервера применяется live-переключением после успеха',
      (tester) async {
    final session = _ManualSession();
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: minimalSubscription(
        nodes: [
          _node('berlin', 'Berlin', 'DE', 'berlin.example'),
          _node('tokyo', 'Tokyo', 'JP', 'tokyo.example'),
        ],
      ),
      service: session,
    );

    await tester.tap(serverRow('Berlin').hitTestable());
    await tester.pump();
    await tester.pump();
    expect(session.connectCalls.map((n) => n.name), ['Berlin']);
    expect(session.currentState, vpn.ConnectionState.connecting);
    expect(find.text('Connecting…'), findsOneWidget);
    expect(find.text('Protected'), findsNothing);

    // Пока попытка Berlin ещё идёт, выбираем Tokyo.
    await tester.tap(serverRow('Tokyo').hitTestable());
    await tester.pump();
    await tester.pump();
    expect(session.connectCalls.map((n) => n.name), ['Berlin']);
    final tokyoTile = tester.widget<ServerSelectionTile>(serverRow('Tokyo'));
    final berlinTile = tester.widget<ServerSelectionTile>(serverRow('Berlin'));
    expect(tokyoTile.selected, isTrue);
    expect(berlinTile.selected, isFalse);
    expect(find.text('Connecting…'), findsOneWidget);
    expect(find.text('Protected'), findsNothing);

    // Попытка Berlin завершилась успехом — Tokyo подключается без разрыва.
    session.complete();
    await _settleReal(tester);
    await tester.pumpAndSettle();
    expect(session.switchCalls.map((n) => n.name), ['Tokyo']);
    expect(session.connectCalls.length, 1);
    expect(session.disconnectCalls, 0);
    expect(session.currentState, vpn.ConnectionState.connected);
    expect(session.currentNode?.name, 'Tokyo');
    expect(
      tester.widget<ServerSelectionTile>(serverRow('Tokyo')).active,
      isTrue,
    );
    expect(find.text('Protected'), findsOneWidget);

    await tester.runAsync(session.disconnect);
    await tester.pumpAndSettle();
  });

  testWidgets('ошибка текущей попытки запускает выбранный сервер заново',
      (tester) async {
    final session = _ManualSession();
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: minimalSubscription(
        nodes: [
          _node('berlin', 'Berlin', 'DE', 'berlin.example'),
          _node('tokyo', 'Tokyo', 'JP', 'tokyo.example'),
        ],
      ),
      service: session,
    );

    await tester.tap(serverRow('Berlin').hitTestable());
    await tester.pump();
    await tester.pump();
    await tester.tap(serverRow('Tokyo').hitTestable());
    await tester.pump();
    await tester.pump();
    expect(session.connectCalls.map((n) => n.name), ['Berlin']);

    session.fail();
    await _settleReal(tester);
    expect(session.connectCalls.map((n) => n.name), ['Berlin', 'Tokyo']);
    expect(session.switchCalls, isEmpty);
    expect(session.currentState, vpn.ConnectionState.connecting);
    expect(session.currentNode?.name, 'Tokyo');

    session.complete();
    await _settleReal(tester);
    await tester.pumpAndSettle();
    expect(session.currentState, vpn.ConnectionState.connected);
    expect(session.currentNode?.name, 'Tokyo');
    expect(find.text('Protected'), findsOneWidget);
    expect(
      tester.widget<ServerSelectionTile>(serverRow('Tokyo')).active,
      isTrue,
    );

    await tester.runAsync(session.disconnect);
    await tester.pumpAndSettle();
  });

  testWidgets('последний выбранный сервер побеждает прежние очереди',
      (tester) async {
    final session = _ManualSession();
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: minimalSubscription(
        nodes: [
          _node('berlin', 'Berlin', 'DE', 'berlin.example'),
          _node('tokyo', 'Tokyo', 'JP', 'tokyo.example'),
          _node('amsterdam', 'Amsterdam', 'NL', 'amsterdam.example'),
        ],
      ),
      service: session,
    );

    await tester.tap(serverRow('Berlin').hitTestable());
    await tester.pump();
    await tester.pump();
    final tokyo = find.widgetWithText(ServerSelectionTile, 'Tokyo');
    await tester.scrollUntilVisible(tokyo, 100, scrollable: verticalScrollable);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(tokyo.hitTestable());
    await tester.pump();
    await tester.pump();
    final amsterdam = find.widgetWithText(ServerSelectionTile, 'Amsterdam');
    await tester.scrollUntilVisible(
      amsterdam,
      100,
      scrollable: verticalScrollable,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(amsterdam.hitTestable());
    await tester.pump();
    await tester.pump();

    session.complete();
    await _settleReal(tester);
    await tester.pumpAndSettle();
    expect(session.switchCalls.map((n) => n.name), ['Amsterdam']);
    expect(session.connectCalls.map((n) => n.name), ['Berlin']);
    expect(session.currentNode?.name, 'Amsterdam');
    expect(
      tester
          .widget<ServerSelectionTile>(
            find.widgetWithText(ServerSelectionTile, 'Amsterdam'),
          )
          .active,
      isTrue,
    );

    await tester.runAsync(session.disconnect);
    await tester.pumpAndSettle();
  });

  testWidgets('явное отключение во время connecting отменяет отложенный выбор',
      (tester) async {
    final session = _ManualSession();
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: minimalSubscription(
        nodes: [
          _node('berlin', 'Berlin', 'DE', 'berlin.example'),
          _node('tokyo', 'Tokyo', 'JP', 'tokyo.example'),
        ],
      ),
      service: session,
    );

    await tester.tap(serverRow('Berlin').hitTestable());
    await tester.pump();
    await tester.pump();
    await tester.tap(serverRow('Tokyo').hitTestable());
    await tester.pump();
    await tester.pump();
    expect(session.connectCalls.map((n) => n.name), ['Berlin']);

    // Как плитка быстрых настроек: пользователь выключил VPN во время
    // подключения, поэтому отложенный сервер не должен включаться сам.
    await tester.runAsync(session.disconnect);
    await _settleReal(tester);
    expect(session.connectCalls.map((n) => n.name), ['Berlin']);
    expect(session.switchCalls, isEmpty);
    expect(session.currentState, vpn.ConnectionState.disconnected);
    expect(tester.takeException(), isNull);
  });

  testWidgets('выбор во время ожидания очереди операций не теряется',
      (tester) async {
    final session = _ManualSession();
    final gate = Completer<void>();
    session.connectGate = gate;
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: minimalSubscription(
        nodes: [
          _node('berlin', 'Berlin', 'DE', 'berlin.example'),
          _node('tokyo', 'Tokyo', 'JP', 'tokyo.example'),
        ],
      ),
      service: session,
    );

    await tester.tap(serverRow('Berlin').hitTestable());
    await tester.pump();
    await tester.pump();
    expect(session.connectCalls.map((n) => n.name), ['Berlin']);
    expect(session.currentState, vpn.ConnectionState.disconnected);

    // Первая попытка ещё ждёт очередь операций (состояние даже не успело
    // стать connecting) — выбор Tokyo всё равно должен сохраниться.
    await tester.tap(serverRow('Tokyo').hitTestable());
    await tester.pump();
    await tester.pump();
    expect(session.connectCalls.map((n) => n.name), ['Berlin']);

    gate.complete();
    await _settleReal(tester);
    expect(session.currentState, vpn.ConnectionState.connecting);
    expect(
      tester.widget<ServerSelectionTile>(serverRow('Tokyo')).selected,
      isTrue,
    );

    session.complete();
    await _settleReal(tester);
    await tester.pumpAndSettle();
    expect(session.switchCalls.map((n) => n.name), ['Tokyo']);
    expect(session.connectCalls.map((n) => n.name), ['Berlin']);
    expect(session.currentNode?.name, 'Tokyo');
    expect(
      tester.widget<ServerSelectionTile>(serverRow('Tokyo')).active,
      isTrue,
    );

    await tester.runAsync(session.disconnect);
    await tester.pumpAndSettle();
  });
}

/// Даёт реальному потоку событий (слушатель ConnectionController создан в
/// `runAsync`) доставить статус и выполнить отложенный переход очереди.
Future<void> _settleReal(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

/// Сессия, которой тест сам управляет завершением попытки подключения.
class _ManualSession extends VpnConnectionService {
  _ManualSession() : super(mode: VpnServiceMode.mock);

  final _states = StreamController<vpn.ConnectionState>.broadcast();
  final connectCalls = <ServerNode>[];
  final switchCalls = <ServerNode>[];
  int disconnectCalls = 0;
  vpn.ConnectionState _state = vpn.ConnectionState.disconnected;
  ServerNode? _node;

  /// Если задан — первая попытка подключения ждёт его завершения, имитируя
  /// занятую очередь операций туннеля.
  Completer<void>? connectGate;

  @override
  Stream<vpn.ConnectionState> get stateStream => _states.stream;

  @override
  Stream<String> get coreErrorStream => const Stream<String>.empty();

  @override
  vpn.ConnectionState get currentState => _state;

  @override
  ServerNode? get currentNode => _node;

  @override
  ServerNode? get currentRelayNode => null;

  @override
  ConnectionMetrics get currentMetrics => const ConnectionMetrics.empty();

  @override
  bool get isKillSwitchActive => false;

  @override
  bool get isSmartSession => false;

  @override
  String? get smartReason => null;

  @override
  Future<void> ensureInitialStateSynced() async {}

  void _emit(vpn.ConnectionState state) {
    _state = state;
    if (!_states.isClosed) _states.add(state);
  }

  void complete() => _emit(vpn.ConnectionState.connected);

  void fail() => _emit(vpn.ConnectionState.error);

  @override
  Future<void> connect(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) async {
    connectCalls.add(node);
    _node = node;
    final gate = connectGate;
    connectGate = null;
    if (gate != null) await gate.future;
    _emit(vpn.ConnectionState.connecting);
  }

  @override
  Future<bool> switchNode(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) async {
    switchCalls.add(node);
    _node = node;
    _emit(vpn.ConnectionState.connected);
    return true;
  }

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
    _node = null;
    _emit(vpn.ConnectionState.disconnected);
  }

  @override
  void clearError() {
    if (_state == vpn.ConnectionState.error) {
      _node = null;
      _emit(vpn.ConnectionState.disconnected);
    }
  }

  @override
  void dispose() {
    _states.close();
    super.dispose();
  }
}
