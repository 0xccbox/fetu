import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';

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
