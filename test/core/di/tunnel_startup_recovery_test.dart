import 'dart:async';

import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/di/modules/tunnel_startup_recovery.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/models/protocol_health.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../mocks/mock_vpn_method_channel.dart';

void main() {
  const hy2 = ServerNode(
    id: 'srv-1',
    name: 'Test Server',
    countryCode: 'DE',
    address: '10.1.0.1',
    protocol: ProtocolType.hysteria2,
    config: {'password': 'p', 'port': 443},
  );

  const vless = ServerNode(
    id: 'srv-1',
    name: 'Test Server',
    countryCode: 'DE',
    address: '10.1.0.1',
    protocol: ProtocolType.vlessReality,
    config: {
      'port': 443,
      'uuid': '00000000-0000-0000-0000-000000000000',
      'reality': {'public_key': 'test-key', 'short_id': '12'},
    },
  );

  group('TunnelConnectivityVerifier.raceProbes', () {
    test('возвращает true сразу после первого успешного зонда', () async {
      final stuck = Completer<bool>();
      final result = await TunnelConnectivityVerifier.raceProbes([
        () => stuck.future,
        () async => true,
      ]);

      expect(result, isTrue);
      stuck.complete(false);
    });

    test('возвращает false только если все зонды упали или вернули false',
        () async {
      final result = await TunnelConnectivityVerifier.raceProbes([
        () async => throw StateError('timeout'),
        () async => false,
      ]);

      expect(result, isFalse);
    });
  });

  group('ProtocolHealthMonitor.parseErrorFromLog', () {
    test('классифицирует traffic_verification_failed как failed', () {
      final monitor = ProtocolHealthMonitor();
      addTearDown(monitor.dispose);

      expect(
        monitor.parseErrorFromLog(
          DiagnosticsConstants.trafficVerificationFailedError,
        ),
        ProtocolHealth.failed,
      );
    });
  });

  group('TunnelStartupRecovery', () {
    late MockVpnMethodChannel channel;

    setUp(() => channel = MockVpnMethodChannel());
    tearDown(() => channel.dispose());

    test('переключает на живой резервный протокол без ложного disconnect',
        () async {
      var probeCalls = 0;
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async {
            probeCalls++;
            // Первый канал (Hysteria2) — трафик не идёт; второй (VLESS) — жив.
            return probeCalls > 1;
          },
          attempts: 1,
          retryDelay: Duration.zero,
        ),
      );
      final healthMonitor = ProtocolHealthMonitor(
        checkInterval: const Duration(hours: 1),
        healthProbe: (_) async => true,
        canaryProbe: (_, __) async => true,
      );
      final failover = FailoverOrchestrator(
        healthMonitor: healthMonitor,
        onSwitchProtocol: service.switchProtocol,
        onSwitchBackupRelay: service.switchToBackupRelay,
      );
      final recovery = TunnelStartupRecovery(
        service: service,
        failover: failover,
      );
      final done = Completer<void>();
      service.coreErrorStream.listen((error) async {
        if (error == DiagnosticsConstants.trafficVerificationFailedError) {
          await recovery.handleVerificationFailure();
          if (!done.isCompleted) done.complete();
        }
      });

      await service.connect(hy2, fallbackNodes: const [hy2, vless]);
      await done.future;

      expect(service.currentState, ConnectionState.connected);
      expect(service.currentNode?.protocol, ProtocolType.vlessReality);
      expect(channel.reloadCalls, 1);
      expect(channel.disconnectCalls, 0);

      await failover.stop();
      failover.dispose();
      service.dispose();
    });

    test('закрывает мёртвый TUN, если единственный протокол не дал трафик',
        () async {
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async => false,
          attempts: 1,
          retryDelay: Duration.zero,
        ),
      );
      final healthMonitor = ProtocolHealthMonitor(
        checkInterval: const Duration(hours: 1),
        healthProbe: (_) async => true,
        canaryProbe: (_, __) async => true,
      );
      final failover = FailoverOrchestrator(
        healthMonitor: healthMonitor,
        onSwitchProtocol: service.switchProtocol,
        onSwitchBackupRelay: service.switchToBackupRelay,
      );
      final recovery = TunnelStartupRecovery(
        service: service,
        failover: failover,
      );
      final done = Completer<void>();
      service.coreErrorStream.listen((error) async {
        if (error == DiagnosticsConstants.trafficVerificationFailedError) {
          await recovery.handleVerificationFailure();
          if (!done.isCompleted) done.complete();
        }
      });

      await service.connect(hy2);
      await done.future;

      expect(service.currentState, ConnectionState.error);
      expect(channel.disconnectCalls, 1);
      expect(failover.currentNode, isNull);

      failover.dispose();
      service.dispose();
    });

    test('не обрывает живой failover, пока он сам перебирает каналы', () async {
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async => true,
          attempts: 1,
          retryDelay: Duration.zero,
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);
      await service.connect(hy2, fallbackNodes: const [hy2, vless]);
      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(service.currentState, ConnectionState.connected);

      final gate = Completer<void>();
      final monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(hours: 1),
        healthProbe: (_) async => true,
        canaryProbe: (_, __) async => true,
      );
      final failover = FailoverOrchestrator(
        healthMonitor: monitor,
        onSwitchProtocol: (_) => gate.future,
      );
      addTearDown(failover.dispose);
      await failover.start(
        hy2,
        ProtocolType.hysteria2,
        availableProtocols: const [
          ProtocolType.hysteria2,
          ProtocolType.vlessReality,
        ],
        startHealthTimer: false,
      );
      final pending = failover.forceFailover();
      await Future<void>.delayed(Duration.zero);
      expect(failover.isFailoverInProgress, isTrue);

      channel.simulateError('CORE_STOPPED');
      await Future<void>.delayed(Duration.zero);
      expect(service.currentState, ConnectionState.error);

      final recovery = TunnelStartupRecovery(
        service: service,
        failover: failover,
      );
      await recovery.handleVerificationFailure();

      expect(
        failover.isFailoverInProgress,
        isTrue,
        reason: 'идущий failover не должен останавливаться',
      );
      expect(channel.disconnectCalls, 0);

      gate.complete();
      await pending;
      expect(failover.isFailoverInProgress, isFalse);
    });
  });
}
