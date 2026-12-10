import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fetu/core/di/modules/captive_portal_coordinator.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/network_change_watcher.dart';
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/models/protocol_health.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/servers/models/network_snapshot.dart';
import 'package:fetu/features/servers/services/network_probe_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const node = ServerNode(
    id: 'n1',
    name: 'DE-1',
    countryCode: 'DE',
    address: '198.51.100.30',
    protocol: ProtocolType.hysteria2,
    config: {'password': 'p', 'port': 443},
  );

  group('NetworkChangeWatcher & FailoverOrchestrator (лифт/метро)', () {
    test('паузит мониторинг при потере сети и сбрасывает сбои при возврате',
        () async {
      final connectivityCtrl =
          StreamController<List<ConnectivityResult>>.broadcast();
      addTearDown(connectivityCtrl.close);

      var currentResults = [ConnectivityResult.wifi];
      final probeService = NetworkProbeService(
        connectivityChecker: () async => currentResults,
        interfacesProvider: () async => const [],
        portalProbe: (_, __) async => 204,
      );

      final monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(milliseconds: 25),
        healthProbe: (_) async => false,
      );
      final switched = <ProtocolType>[];
      final failover = FailoverOrchestrator(
        healthMonitor: monitor,
        onSwitchProtocol: (p) async => switched.add(p),
      );
      addTearDown(failover.dispose);

      await failover.start(
        node,
        ProtocolType.hysteria2,
        availableProtocols: const [
          ProtocolType.hysteria2,
          ProtocolType.vlessReality,
        ],
      );

      final watcher = NetworkChangeWatcher(
        connectivityStream: connectivityCtrl.stream,
        probeService: probeService,
        debounceDuration: const Duration(milliseconds: 20),
        onNetworkLost: failover.onNetworkLost,
        onNetworkRestored: failover.onNetworkRestored,
      )..updateTunnelState(
          isConnected: true,
          currentProtocol: ProtocolType.hysteria2,
          availableProtocols: const [
            ProtocolType.hysteria2,
            ProtocolType.vlessReality,
          ],
        );
      watcher.start();
      addTearDown(watcher.stop);

      // Сначала сжигаем HY2 вручную и проверяем, что при потере сети
      // монитор встаёт на паузу и игнорирует core_warn события.
      currentResults = const [ConnectivityResult.none];
      connectivityCtrl.add(const [ConnectivityResult.none]);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(monitor.isPaused, isTrue);
      failover.reportCoreError('core_warn:handshake_timeout');
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(switched, isEmpty);

      // Сеть вернулась: мониторинг возобновлён, пауза снята.
      currentResults = const [ConnectivityResult.wifi];
      connectivityCtrl.add(const [ConnectivityResult.wifi]);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(monitor.isPaused, isFalse);
    });

    test('использует bypassTcpProbe и реагирует на core_warn', () async {
      var bypassCalled = false;
      final monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(seconds: 30),
        healthProbe: (_) async => false,
        bypassTcpProbe: (_, __, ___) async {
          bypassCalled = true;
          return true;
        },
      );
      addTearDown(monitor.dispose);

      expect(
        monitor.parseErrorFromLog('core_warn:handshake_timeout'),
        ProtocolHealth.blocked,
      );
      expect(
        monitor.parseErrorFromLog('core_warn:tls_error'),
        ProtocolHealth.blocked,
      );
      expect(
        monitor.parseErrorFromLog('core_warn:network_unreachable'),
        ProtocolHealth.failed,
      );
      expect(
        monitor.parseErrorFromLog('ordinary debug msg'),
        ProtocolHealth.unknown,
      );

      final statuses = <ProtocolHealth>[];
      final sub = monitor.healthStream.listen(statuses.add);
      addTearDown(sub.cancel);

      monitor.startMonitoring(node, canaryTcpPort: 443);
      expect(await monitor.checkCanaryTcp(node, tcpPort: 443), isTrue);
      expect(bypassCalled, isTrue);

      // Единичное предупреждение не рвёт здоровый туннель (только degraded).
      monitor.reportLogError('core_warn:handshake_timeout');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(statuses, equals([ProtocolHealth.degraded]));

      // Второе подряд в 15-сек окне уже фиксирует реальную блокировку.
      monitor.reportLogError('core_warn:handshake_timeout');
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(
        statuses,
        containsAll([ProtocolHealth.degraded, ProtocolHealth.blocked]),
      );
    });
  });

  group('CaptivePortalCoordinator & NetworkChangeWatcher', () {
    test('авто-пауза при выключенном Kill Switch и возврат после логина',
        () async {
      var portalActive = true;
      final probeService = NetworkProbeService(
        connectivityChecker: () async => const [ConnectivityResult.wifi],
        interfacesProvider: () async => const [],
        portalProbe: (_, __) async => portalActive ? 302 : 204,
      );

      final service = VpnConnectionService(
        mode: VpnServiceMode.mock,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async => true,
          attempts: 1,
          retryDelay: Duration.zero,
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);

      await service.connect(node);
      expect(service.currentState, ConnectionState.connected);

      final ksChanges = <bool>[];
      final coordinator = CaptivePortalCoordinator(
        probeService: probeService,
        vpnService: service,
        killSwitchEnabled: () => false,
        autoPauseEnabled: () => true,
        setKillSwitchEnabled: (v) async => ksChanges.add(v),
        recheckInterval: const Duration(milliseconds: 30),
      );
      addTearDown(coordinator.dispose);

      await coordinator.onCaptiveDetected(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:hotel',
          ssid: 'Hotel_WiFi',
          isCaptivePortal: true,
          timestamp: DateTime.now(),
        ),
      );

      expect(coordinator.isPortalDetected, isTrue);
      expect(coordinator.isPausedForLogin, isTrue);
      expect(coordinator.requiresExplicitConsent, isFalse);
      expect(coordinator.bypassDomains, contains('captive.apple.com'));
      expect(service.currentState, ConnectionState.disconnected);
      expect(ksChanges, isEmpty);

      // Пользователь вошёл на портале -> координатор сам восстанавливает VPN.
      portalActive = false;
      for (var i = 0;
          i < 40 && service.currentState != ConnectionState.connected;
          i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }

      expect(coordinator.isPausedForLogin, isFalse);
      expect(coordinator.isPortalDetected, isFalse);
      expect(service.currentState, ConnectionState.connected);
    });

    test('системная блокировка оставляет VPN при входе в Wi-Fi', () async {
      final service = VpnConnectionService(mode: VpnServiceMode.mock);
      addTearDown(service.dispose);
      await service.connect(node);
      var lockdown = true;
      var settingsOpened = 0;
      final coordinator = CaptivePortalCoordinator(
        probeService: NetworkProbeService(),
        vpnService: service,
        killSwitchEnabled: () => false,
        autoPauseEnabled: () => true,
        setKillSwitchEnabled: (_) async {},
        systemLockdownEnabled: () async => lockdown,
        openSystemVpnSettings: () async {
          settingsOpened++;
          return true;
        },
      );
      addTearDown(coordinator.dispose);

      await coordinator.onCaptiveDetected(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:portal',
          isCaptivePortal: true,
          timestamp: DateTime.now(),
        ),
      );
      expect(coordinator.systemLockdownBlocksLogin, isTrue);
      expect(coordinator.isPausedForLogin, isFalse);
      expect(service.currentState, ConnectionState.connected);
      expect(settingsOpened, 0);

      await coordinator.pauseVpnForLogin();
      expect(settingsOpened, 1);
      expect(service.currentState, ConnectionState.connected);

      lockdown = false;
      await coordinator.pauseVpnForLogin();
      expect(coordinator.systemLockdownBlocksLogin, isFalse);
      expect(coordinator.isPausedForLogin, isTrue);
      expect(service.currentState, ConnectionState.disconnected);
    });

    test('с Kill Switch требует явного согласия и возвращает Kill Switch',
        () async {
      final probeService = NetworkProbeService(
        connectivityChecker: () async => const [ConnectivityResult.wifi],
        interfacesProvider: () async => const [],
        portalProbe: (_, __) async => 302,
      );
      final service = VpnConnectionService(
        mode: VpnServiceMode.mock,
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);
      await service.connect(node);

      var ks = true;
      final coordinator = CaptivePortalCoordinator(
        probeService: probeService,
        vpnService: service,
        killSwitchEnabled: () => ks,
        autoPauseEnabled: () => true,
        setKillSwitchEnabled: (v) async => ks = v,
        recheckInterval: const Duration(seconds: 30),
      );
      addTearDown(coordinator.dispose);

      await coordinator.onCaptiveDetected(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:cafe',
          isCaptivePortal: true,
          timestamp: DateTime.now(),
        ),
      );

      // Авто-пауза не сработала молча; ожидает явного действия.
      expect(coordinator.requiresExplicitConsent, isTrue);
      expect(coordinator.isPausedForLogin, isFalse);
      expect(service.currentState, ConnectionState.connected);
      expect(ks, isTrue);

      await coordinator.pauseVpnForLogin();
      expect(ks, isFalse);
      expect(coordinator.isPausedForLogin, isTrue);
      expect(service.currentState, ConnectionState.disconnected);

      await coordinator.resumeVpnNow();
      expect(ks, isTrue);
      expect(service.currentState, ConnectionState.connected);

      // Закрытие баннера при активной паузе с Kill Switch тоже возвращает защиту.
      await coordinator.pauseVpnForLogin();
      expect(ks, isFalse);
      coordinator.dismiss();
      expect(ks, isTrue);
    });
  });
}
