import 'dart:async';

import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../mocks/mock_vpn_method_channel.dart';

const _node = ServerNode(
  id: 'node-a',
  name: 'A',
  countryCode: 'DE',
  address: '127.0.0.1',
  protocol: ProtocolType.hysteria2,
  config: {'port': 443, 'password': 'hy2-password'},
);

const _otherNode = ServerNode(
  id: 'node-b',
  name: 'B',
  countryCode: 'FI',
  address: '127.0.0.2',
  protocol: ProtocolType.hysteria2,
  config: {'port': 443, 'password': 'hy2-password'},
);

const _vless = ServerNode(
  id: 'node-a',
  name: 'A-Reality',
  countryCode: 'DE',
  address: '127.0.0.1',
  protocol: ProtocolType.vlessReality,
  config: {
    'port': 443,
    'uuid': 'uuid-1',
    'reality': {'public_key': 'pub', 'short_id': '12'},
  },
);

class _ExternalStatusChannel extends MockVpnMethodChannel {
  final _statuses = StreamController<NativeVpnStatus>.broadcast();

  @override
  Stream<NativeVpnStatus> get statusStream => _statuses.stream;

  void emitStatus(NativeVpnStatus status) => _statuses.add(status);

  @override
  void dispose() {
    unawaited(_statuses.close());
    super.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('завершение зонда трафика после dispose не запускает замеры задержки',
      () async {
    final channel = MockVpnMethodChannel();
    addTearDown(channel.dispose);
    final verifyStarted = Completer<void>();
    final verifyGate = Completer<bool>();
    var latencyProbes = 0;
    final service = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
      connectivityVerifier: TunnelConnectivityVerifier(
        probe: (_) {
          if (!verifyStarted.isCompleted) verifyStarted.complete();
          return verifyGate.future;
        },
        attempts: 1,
        retryDelay: Duration.zero,
      ),
      latencyProbe: () async {
        latencyProbes++;
        return const Duration(milliseconds: 50);
      },
      latencyFirstDelay: const Duration(milliseconds: 10),
      latencyInterval: const Duration(hours: 1),
    );

    await service.connect(_node);
    await verifyStarted.future.timeout(const Duration(seconds: 1));
    service.dispose();

    verifyGate.complete(true);
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(latencyProbes, 0);
  });

  test(
      'внешнее отключение во время проверки восстановления не даёт статус error',
      () async {
    final channel = _ExternalStatusChannel();
    addTearDown(channel.dispose);
    final probeStarted = Completer<void>();
    final probeGate = Completer<bool>();
    var probeCalls = 0;
    final service = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
      connectivityVerifier: TunnelConnectivityVerifier(
        probe: (_) {
          probeCalls++;
          if (probeCalls == 1) return Future<bool>.value(false);
          if (!probeStarted.isCompleted) probeStarted.complete();
          return probeGate.future;
        },
        attempts: 1,
        retryDelay: Duration.zero,
      ),
      latencyFirstDelay: const Duration(hours: 1),
    );
    addTearDown(service.dispose);

    await service.connect(_node, fallbackNodes: const [_node, _vless]);
    channel.emitStatus(NativeVpnStatus.connected);
    await pumpEventQueue();
    expect(service.currentState, ConnectionState.error);

    final switching = service.switchProtocol(
      ProtocolType.vlessReality,
      candidates: const [_node, _vless],
    );
    await probeStarted.future.timeout(const Duration(seconds: 1));
    channel.emitStatus(NativeVpnStatus.disconnected);
    await pumpEventQueue();
    expect(service.currentState, ConnectionState.disconnected);

    probeGate.complete(true);
    await expectLater(switching, throwsStateError);
    await pumpEventQueue();
    expect(service.currentState, ConnectionState.disconnected);
  });

  test('dispose во время live-переключения не откатывает конфиг после очистки',
      () async {
    final channel = MockVpnMethodChannel();
    addTearDown(channel.dispose);
    final secondProbeStarted = Completer<void>();
    final secondProbeGate = Completer<bool>();
    var probeCalls = 0;
    final service = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
      connectivityVerifier: TunnelConnectivityVerifier(
        probe: (_) {
          probeCalls++;
          if (probeCalls == 1) return Future<bool>.value(true);
          if (!secondProbeStarted.isCompleted) secondProbeStarted.complete();
          return secondProbeGate.future;
        },
        attempts: 1,
        retryDelay: Duration.zero,
      ),
      latencyFirstDelay: const Duration(hours: 1),
    );

    await service.connect(_node);
    await pumpEventQueue();
    expect(service.currentState, ConnectionState.connected);

    final reloadsBefore = channel.reloadCalls;
    final switching = service.switchNode(_otherNode);
    await secondProbeStarted.future.timeout(const Duration(seconds: 1));
    expect(channel.reloadCalls, reloadsBefore + 1);

    service.dispose();
    secondProbeGate.complete(true);
    await switching;
    await pumpEventQueue();

    expect(channel.reloadCalls, reloadsBefore + 1);
    expect(service.currentNode?.id, _otherNode.id);
  });
}
