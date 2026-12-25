import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fetu/core/platform/physical_network_change.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/network_change_watcher.dart';
import 'package:fetu/features/failover/models/protocol_health.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const node = ServerNode(
    id: 'n-loop',
    name: 'Node',
    countryCode: 'US',
    address: '198.51.100.5',
    protocol: ProtocolType.hysteria2,
    config: {'password': 'p', 'port': 443},
  );

  test(
      'повторные события той же сети и мёртвые старые сокеты в окне устаканивания не дают карусели переключений',
      () async {
    final physicalCtrl = StreamController<PhysicalNetworkChange>.broadcast();
    final connectivityCtrl =
        StreamController<List<ConnectivityResult>>.broadcast();
    addTearDown(physicalCtrl.close);
    addTearDown(connectivityCtrl.close);

    // Первые ~0.2 с после возврата сети старые сокеты не отвечают, затем канал жив.
    var channelHealthyAfter = DateTime.now();
    final monitor = ProtocolHealthMonitor(
      checkInterval: const Duration(milliseconds: 40),
      healthProbe: (_) async => !DateTime.now().isBefore(channelHealthyAfter),
    );
    final failover = FailoverOrchestrator(
      healthMonitor: monitor,
      networkHandoverGrace: const Duration(milliseconds: 300),
    );
    addTearDown(failover.dispose);
    var switchCount = 0;
    failover.bindSwitchHandler((p) async {
      switchCount++;
    });
    failover.bindChannelSwitchHandler((key) async {
      switchCount++;
    });

    await failover.start(
      node,
      ProtocolType.hysteria2,
      availableProtocols: const [
        ProtocolType.hysteria2,
        ProtocolType.vlessReality,
      ],
    );

    var handoverCalls = 0;
    const realNetworkKey = 'net_wifi_1';
    final watcher = NetworkChangeWatcher(
      connectivityStream: connectivityCtrl.stream,
      physicalNetworkStream: physicalCtrl.stream,
      debounceDuration: const Duration(milliseconds: 30),
      onNetworkLost: failover.onNetworkLost,
      onNetworkRestored: failover.onNetworkRestored,
      onHandover: (snapshot, {targetProtocol, suggestedMtu}) async {
        handoverCalls++;
        failover.notifyPhysicalPathChanged();
      },
    )..updateTunnelState(
        isConnected: true,
        currentProtocol: ProtocolType.hysteria2,
      );
    watcher.start();
    addTearDown(watcher.dispose);
    physicalCtrl.add(
      const PhysicalNetworkChange(
        action: PhysicalNetworkAction.initial,
        kind: 'wifi',
        networkKey: 'net_wifi_1',
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // Цикл 1: потеря сети (авиарежим) и возврат на ту же Wi-Fi.
    physicalCtrl.add(
      const PhysicalNetworkChange(
        action: PhysicalNetworkAction.lost,
        kind: 'none',
        networkKey: '',
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 30));
    channelHealthyAfter = DateTime.now().add(const Duration(milliseconds: 220));
    physicalCtrl.add(
      const PhysicalNetworkChange(
        action: PhysicalNetworkAction.restored,
        kind: 'wifi',
        networkKey: realNetworkKey,
      ),
    );
    // Шум на той же сети (onCapabilitiesChanged): раньше это порождало reload.
    for (var i = 0; i < 4; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 80));
      physicalCtrl.add(
        const PhysicalNetworkChange(
          action: PhysicalNetworkAction.changed,
          kind: 'wifi',
          networkKey: realNetworkKey,
        ),
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 450));
    expect(
      switchCount,
      0,
      reason: 'карусели failover после выхода из авиарежима быть не должно',
    );
    expect(
      handoverCalls,
      0,
      reason: 'возврат на ту же сеть не должен перезагружать правила',
    );

    // Цикл 2: реальная смена Wi-Fi → LTE — хэндовер один, протокол не меняется.
    channelHealthyAfter = DateTime.now().add(const Duration(milliseconds: 200));
    physicalCtrl.add(
      const PhysicalNetworkChange(
        action: PhysicalNetworkAction.changed,
        kind: 'cellular',
        networkKey: 'net_lte_1',
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 350));
    expect(handoverCalls, 1);
    expect(
      switchCount,
      0,
      reason: 'Wi-Fi → LTE не должен сам менять рабочий протокол',
    );
    expect(ProtocolHealth.degraded.requiresFailover, isFalse);
  });
}
