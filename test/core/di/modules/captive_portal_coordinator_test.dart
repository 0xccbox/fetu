import 'dart:async';

import 'package:fetu/core/di/modules/captive_portal_coordinator.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/servers/services/network_probe_service.dart';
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

class _GatedDisconnectChannel extends MockVpnMethodChannel {
  final disconnectStarted = Completer<void>();
  final disconnectGate = Completer<void>();

  @override
  Future<void> disconnect() async {
    if (!disconnectStarted.isCompleted) disconnectStarted.complete();
    await disconnectGate.future;
    return super.disconnect();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('dispose во время паузы не включает монитор портала после освобождения',
      () async {
    final channel = _GatedDisconnectChannel();
    addTearDown(channel.dispose);
    final service = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
      latencyFirstDelay: const Duration(hours: 1),
    );
    addTearDown(service.dispose);
    await service.connect(_node);
    await pumpEventQueue();
    expect(service.currentState, ConnectionState.connected);

    final portalStates = <bool>[];
    final coordinator = CaptivePortalCoordinator(
      probeService: NetworkProbeService(),
      vpnService: service,
      killSwitchEnabled: () => false,
      autoPauseEnabled: () => true,
      setKillSwitchEnabled: (_) async {},
      onPortalMonitorStateChanged: portalStates.add,
      recheckInterval: const Duration(milliseconds: 20),
    );

    final pausing = coordinator.pauseVpnForLogin();
    await channel.disconnectStarted.future.timeout(const Duration(seconds: 1));
    coordinator.dispose();
    channel.disconnectGate.complete();
    await pausing;
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(portalStates, isEmpty);
    expect(coordinator.isPausedForLogin, isFalse);
    expect(service.currentState, ConnectionState.disconnected);
  });
}
