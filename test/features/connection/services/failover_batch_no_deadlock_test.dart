import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../mocks/mock_vpn_method_channel.dart';

void main() {
  const hy2 = ServerNode(
    id: 'node',
    name: 'Node',
    countryCode: 'NL',
    address: '198.51.100.10',
    protocol: ProtocolType.hysteria2,
    config: {'password': 'p', 'port': 443},
  );
  const vless = ServerNode(
    id: 'node',
    name: 'Node',
    countryCode: 'NL',
    address: '198.51.100.10',
    protocol: ProtocolType.vlessReality,
    config: {
      'port': 443,
      'uuid': '00000000-0000-0000-0000-000000000000',
      'reality': {'public_key': 'pub', 'short_id': '12'},
    },
  );

  test(
      'перебор кандидатов failover идёт через общую очередь без дедлока и с таймаутом',
      () async {
    final channel = MockVpnMethodChannel();
    addTearDown(channel.dispose);

    // Трафик проходит только на втором канале (vlessReality).
    var hy2AliveFlag = true;
    final service = VpnConnectionService(
      channel: channel,
      connectivityVerifier: TunnelConnectivityVerifier(
        probe: (_) async {
          final cfg = channel.currentConfig ?? '';
          return cfg.contains('vless') || hy2AliveFlag;
        },
        attempts: 1,
        retryDelay: Duration.zero,
      ),
      latencyFirstDelay: const Duration(hours: 1),
    );
    addTearDown(service.dispose);

    final failover = FailoverOrchestrator(
      healthMonitor: ProtocolHealthMonitor(healthProbe: (_) async => true),
    )..bindBatchRunner(service.runFailoverBatch);
    failover.bindSwitchHandler((p) => service.switchForFailover(p));
    failover
        .bindChannelSwitchHandler((k) => service.switchForFailover(null, k));
    addTearDown(failover.dispose);

    await service.connect(hy2, fallbackNodes: const [hy2, vless]);
    await pumpEventQueue(times: 10);
    expect(service.currentState, ConnectionState.connected);

    // Текущий UDP-канал мёртв: пробуем кандидатов. Проба vless проходит.
    hy2AliveFlag = false;
    await failover.start(
      hy2,
      ProtocolType.hysteria2,
      availableProtocols: const [
        ProtocolType.hysteria2,
        ProtocolType.vlessReality,
      ],
      availableCandidates: const [hy2, vless],
      startHealthTimer: false,
    );

    // Внешний бюджет 12 с ловит любой дедлок очереди.
    final recovered = await failover
        .recoverFromTrafficFailure()
        .timeout(const Duration(seconds: 12));
    expect(recovered, isTrue, reason: 'перебор не должен зависнуть на очереди');
    expect(service.currentState, ConnectionState.connected);
    expect(service.currentNode?.protocol, ProtocolType.vlessReality);
    expect(DiagnosticsConstants.failoverSwitchProbeTimeout.inSeconds, 3);
  });
}
