import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/subscription/models/node_domain_entry.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const uuid = '11111111-1111-1111-1111-111111111111';

  const multiHostNode = SubscriptionNode(
    id: 'nl-1',
    name: '🇳🇱 Netherlands',
    country: 'NL',
    domains: [NodeDomainEntry(address: 'nl-direct.example', priority: 1)],
    protocols: [
      NodeProtocol(
        type: 'hysteria2',
        port: 8443,
        priority: 1,
        credentials: {'password': 'hy-pw'},
      ),
      NodeProtocol(
        type: 'vless',
        port: 443,
        priority: 2,
        address: 'nl-cdn.example',
        credentials: {'uuid': uuid, 'transport': 'xhttp'},
        reality: {'public_key': 'pubk'},
      ),
    ],
  );

  test(
      'PingService зондирует адрес вторичного TCP-канала (CDN) в measureNode и measureProtocols',
      () async {
    final probed = <String>[];
    final ping = PingService(
      tcpProbe: (host, port, _) async {
        probed.add('$host:$port');
        if (host == 'nl-cdn.example' && port == 443) {
          return const Duration(milliseconds: 35);
        }
        return null;
      },
    );

    final sample = await ping.measureNode(multiHostNode);
    expect(sample.isReachable, isTrue);
    expect(sample.latencyMs, 35);
    expect(probed, contains('nl-cdn.example:443'));
    expect(probed, isNot(contains('nl-direct.example:443')));

    final byProto = await ping.measureProtocols(multiHostNode);
    expect(byProto[ProtocolType.vlessReality], 35);
  });

  test(
      'FailoverOrchestrator проверяет canary на хосте TCP-канала и обновляет текущий хост после переключения',
      () async {
    final canaryHosts = <String>[];
    final bypassHosts = <String>[];
    bool? bypassResult = true;
    final monitor = ProtocolHealthMonitor(
      checkInterval: const Duration(hours: 1),
      canaryProbe: (node, port) async {
        canaryHosts.add('${node.address}:$port');
        return true;
      },
      bypassTcpProbe: (node, port, _) async {
        bypassHosts.add('${node.address}:$port');
        return bypassResult;
      },
    );
    final orchestrator = FailoverOrchestrator(
      healthMonitor: monitor,
      onSwitchProtocol: (_) async {},
    );
    orchestrator.bindChannelSwitchHandler((_) async {});

    final candidates = multiHostNode.toProtocolCandidates();
    await orchestrator.start(
      candidates.first,
      ProtocolType.hysteria2,
      availableCandidates: candidates,
      canaryTcpPort: 443,
      startHealthTimer: false,
    );

    // Для активного UDP-узла байпас-зонд и canary-проверка бьют в nl-cdn.example:443.
    await monitor.checkNodeBypassTcp(candidates.first);
    expect(bypassHosts, ['nl-cdn.example:443']);

    await orchestrator.handleNetworkChange(forceTcp: true);
    expect(orchestrator.currentChannelKey, 'vlessReality:xhttp');

    // После переключения канальный байпас бьёт в переключённый узел nl-cdn.example.
    await monitor.checkNodeBypassTcp(candidates.last);
    expect(bypassHosts, ['nl-cdn.example:443', 'nl-cdn.example:443']);

    bypassResult = null;
    final ok = await monitor.checkCanaryTcp(candidates.first, tcpPort: 443);
    expect(ok, isTrue);
    expect(canaryHosts, ['nl-cdn.example:443']);

    await orchestrator.disposeAsyncForTest();
  });

  test(
      'ConnectionController сохраняет currentNodeOrigin после switchChannel на адрес вторичного канала',
      () async {
    final service = VpnConnectionService(mode: VpnServiceMode.mock);
    final controller = ConnectionController(service);
    addTearDown(controller.dispose);

    final candidates = multiHostNode.toProtocolCandidates();
    await controller.connect(
      candidates.first,
      fallbackNodes: candidates.sublist(1),
      origin: multiHostNode,
      isSmart: true,
      smartReason: 'best',
    );
    expect(controller.currentNode?.address, 'nl-direct.example');
    expect(controller.currentNodeOrigin, same(multiHostNode));

    await service.switchChannel('vlessReality:xhttp');
    expect(service.currentNode?.effectiveChannelKey, 'vlessReality:xhttp');
    expect(service.currentNode?.address, 'nl-cdn.example');
    expect(controller.currentNodeOrigin, same(multiHostNode));
    expect(controller.isCurrentNodeSmart, isTrue);
    expect(controller.currentSmartReason, 'best');

    await service.disconnect();
  });
}

extension on FailoverOrchestrator {
  Future<void> disposeAsyncForTest() async {
    await stop();
    dispose();
  }
}
