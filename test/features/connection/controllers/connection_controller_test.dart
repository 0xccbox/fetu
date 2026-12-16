import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../mocks/mock_vpn_method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('origin сохраняется после failover-копии узла с тем же id и адресом',
      () async {
    final subscriptionNode = SubscriptionNode.fromJson(validNode(id: 'nl-1'));
    final original = subscriptionNode.toServerNode();
    final session = _OriginSession();
    final controller = ConnectionController(session);
    addTearDown(controller.dispose);

    await controller.connect(original, origin: subscriptionNode);
    expect(controller.currentNodeOrigin, same(subscriptionNode));

    session.replaceNode(
      original.copyWith(protocol: ProtocolType.anytls),
    );
    expect(controller.currentNodeOrigin, same(subscriptionNode));

    session.replaceNode(original.copyWith(id: 'other-node'));
    expect(controller.currentNodeOrigin, isNull);
  });

  test('ручное отключение передаётся настройкам при системной блокировке',
      () async {
    final channel = MockVpnMethodChannel();
    final service = VpnConnectionService(channel: channel);
    var handled = false;
    final controller = ConnectionController(
      service,
      handleLockedDisconnect: () async => handled = true,
    );
    addTearDown(() {
      controller.dispose();
      channel.dispose();
    });
    await controller
        .connect(SubscriptionNode.fromJson(validNode()).toServerNode());
    await controller.disconnectFromUser();

    expect(handled, isTrue);
    expect(controller.state, ConnectionState.connected);
  });

  test('switchNode не сообщает об успехе, если туннель исчез во время операции',
      () async {
    final node = SubscriptionNode.fromJson(validNode()).toServerNode();
    final session = _StateChangingSession();
    final controller = ConnectionController(session);
    addTearDown(controller.dispose);

    await controller.connect(node);
    final events = <ServerNode>[];
    controller.nodeChanges.listen(events.add);

    final switched = await controller.switchNode(node);

    expect(switched, isFalse);
    expect(events, isEmpty);
  });

  test(
      'clearError сбрасывает обычную ошибку в disconnected, но сохраняет Kill Switch',
      () async {
    final channel = MockVpnMethodChannel();
    final service = VpnConnectionService(channel: channel);
    final controller = ConnectionController(service);
    addTearDown(() {
      controller.dispose();
      channel.dispose();
    });

    channel.simulateError('CONNECT_FAILED');
    await Future<void>.delayed(Duration.zero);
    expect(controller.state, ConnectionState.error);
    expect(controller.errorCode, ConnectionError.connectFailed);

    controller.clearError();
    expect(controller.state, ConnectionState.disconnected);
    expect(controller.errorCode, isNull);

    channel.simulateError('kill_switch_active');
    await Future<void>.delayed(Duration.zero);
    expect(controller.state, ConnectionState.error);
    expect(controller.errorCode, ConnectionError.killSwitchActive);

    controller.clearError();
    expect(controller.state, ConnectionState.error);
    expect(controller.errorCode, ConnectionError.killSwitchActive);
  });

  testWidgets('таймер метрик идёт только при слушателе и активной сессии',
      (tester) async {
    final session = _StateChangingSession();
    final controller = ConnectionController(session);
    addTearDown(controller.dispose);
    await controller.connect(
      SubscriptionNode.fromJson(validNode()).toServerNode(),
    );
    expect(controller.state, ConnectionState.connected);
    expect(controller.isMetricsTickerRunning, isFalse);

    var notifications = 0;
    void listener() => notifications++;
    controller.addListener(listener);
    expect(controller.isMetricsTickerRunning, isTrue);

    await tester.pump(const Duration(milliseconds: 1100));
    expect(notifications, greaterThanOrEqualTo(1));

    controller.removeListener(listener);
    expect(controller.isMetricsTickerRunning, isFalse);

    final afterRemove = notifications;
    await tester.pump(const Duration(seconds: 2));
    expect(notifications, afterRemove);
  });

  test('switchNode подтверждает успех, если применился fallback-канал узла',
      () async {
    final base = SubscriptionNode.fromJson(validNode()).toServerNode();
    final primary = base.copyWith(
      protocol: ProtocolType.vlessReality,
      channelKey: 'vlessReality:xhttp',
    );
    final fallback = base.copyWith(
      protocol: ProtocolType.vlessReality,
      channelKey: 'vlessReality:tcp',
    );
    final session = _FallbackSwitchSession(fallback);
    final controller = ConnectionController(session);
    addTearDown(controller.dispose);

    await controller.connect(
      base.copyWith(id: 'prev', address: 'prev.example.com'),
    );
    final switched = await controller.switchNode(
      primary,
      fallbackNodes: [fallback],
    );

    expect(switched, isTrue);
    expect(controller.currentNode?.effectiveChannelKey, 'vlessReality:tcp');
  });
}

class _StateChangingSession extends VpnConnectionService {
  _StateChangingSession() : super(mode: VpnServiceMode.mock);

  ServerNode? _node;

  @override
  ServerNode? get currentNode => _node;

  @override
  ConnectionState get currentState =>
      _node == null ? ConnectionState.disconnected : ConnectionState.connected;

  @override
  Future<void> connect(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) async {
    _node = node;
  }

  @override
  Future<void> switchNode(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) async {
    _node = null;
  }
}

class _OriginSession extends VpnConnectionService {
  _OriginSession() : super(mode: VpnServiceMode.mock);

  ServerNode? _node;

  @override
  ServerNode? get currentNode => _node;

  @override
  ConnectionState get currentState =>
      _node == null ? ConnectionState.disconnected : ConnectionState.connected;

  @override
  Future<void> connect(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) async {
    _node = node;
  }

  void replaceNode(ServerNode node) => _node = node;
}

class _FallbackSwitchSession extends VpnConnectionService {
  _FallbackSwitchSession(this._applied) : super(mode: VpnServiceMode.mock);

  final ServerNode _applied;
  ServerNode? _node;

  @override
  ServerNode? get currentNode => _node;

  @override
  ConnectionState get currentState =>
      _node == null ? ConnectionState.disconnected : ConnectionState.connected;

  @override
  Future<void> connect(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) async {
    _node = node;
  }

  @override
  Future<void> switchNode(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) async {
    _node = _applied;
  }
}
