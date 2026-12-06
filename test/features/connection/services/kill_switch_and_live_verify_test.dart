import 'package:fetu/core/di/modules/tunnel_startup_recovery.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_error.dart';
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
    id: 'srv-ks',
    name: 'KillSwitch Node',
    countryCode: 'NL',
    address: '198.51.100.20',
    protocol: ProtocolType.hysteria2,
    config: {'password': 'pw', 'port': 443},
  );

  const vless = ServerNode(
    id: 'srv-ks',
    name: 'KillSwitch Node',
    countryCode: 'NL',
    address: '198.51.100.20',
    protocol: ProtocolType.vlessReality,
    config: {
      'port': 443,
      'uuid': '00000000-0000-0000-0000-000000000000',
      'reality': {'public_key': 'pub', 'short_id': '12'},
    },
  );

  group('Kill Switch lockdown & unlock', () {
    late MockVpnMethodChannel channel;

    setUp(() => channel = MockVpnMethodChannel());
    tearDown(() => channel.dispose());

    test('удерживает Kill Switch вместо abortDeadTunnel когда тумблер включён',
        () async {
      var ksEnabled = true;
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        killSwitchEnabled: () => ksEnabled,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async => false,
          attempts: 1,
          retryDelay: Duration.zero,
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      final controller = ConnectionController(service);
      addTearDown(controller.dispose);

      final failover = FailoverOrchestrator(
        healthMonitor: ProtocolHealthMonitor(healthProbe: (_) async => false),
      );
      addTearDown(failover.dispose);

      final recovery = TunnelStartupRecovery(
        service: service,
        failover: failover,
        killSwitchEnabled: () => ksEnabled,
      );

      await service.connect(hy2, fallbackNodes: const [hy2]);
      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(service.currentState, ConnectionState.error);

      await recovery.handleVerificationFailure();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(channel.disconnectCalls, 0);
      expect(channel.killSwitchEnabled, isTrue);
      expect(service.currentState, ConnectionState.error);
      expect(service.isKillSwitchActive, isTrue);
      expect(controller.errorCode, ConnectionError.killSwitchActive);

      // Снятие Kill Switch в настройках разблокирует сеть без ошибки.
      ksEnabled = false;
      await service.setKillSwitchEnabled(false);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(channel.killSwitchEnabled, isFalse);
      expect(channel.disconnectCalls, 1);
      expect(service.currentState, ConnectionState.disconnected);
      expect(service.isKillSwitchActive, isFalse);
      expect(controller.errorCode, isNull);
    });

    test('восстанавливает Kill Switch при рестарте и честно сдаёт Direct-канал',
        () async {
      // 1) При рестарте, если нативный канал в error c kill_switch_active — восстанавливаем удержание.
      final holdChannel = MockVpnMethodChannel()
        ..simulateError('kill_switch_active')
        ..killSwitchEnabled = true;
      addTearDown(holdChannel.dispose);
      final holdService = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: holdChannel,
        killSwitchEnabled: () => true,
        latencyFirstDelay: const Duration(hours: 1),
      );
      final holdController = ConnectionController(holdService);
      addTearDown(holdController.dispose);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(holdService.currentState, ConnectionState.error);
      expect(holdService.isKillSwitchActive, isTrue);
      expect(holdController.errorCode, ConnectionError.killSwitchActive);

      final directChannel = _DirectNoKillSwitchChannel();
      addTearDown(directChannel.dispose);
      const ks = true;
      final directService = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: directChannel,
        killSwitchEnabled: () => ks,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async => false,
          attempts: 1,
          retryDelay: Duration.zero,
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      final controller = ConnectionController(directService);
      addTearDown(controller.dispose);

      await directService.connect(hy2, fallbackNodes: const [hy2]);
      await Future<void>.delayed(const Duration(milliseconds: 160));
      await directService.engageKillSwitch();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Windows Direct не поддерживает post-crash Kill Switch: статус не врёт про удержание.
      expect(directChannel.disconnectCalls, 1);
      expect(controller.errorCode, ConnectionError.connectFailed);
      expect(directService.isKillSwitchActive, isFalse);
    });
  });

  group('Post-switch live connectivity verification', () {
    late MockVpnMethodChannel channel;

    setUp(() => channel = MockVpnMethodChannel());
    tearDown(() => channel.dispose());

    test('switchProtocol запускает верификацию трафика уже в connected',
        () async {
      var verifyCalls = 0;
      var passAfterSwitch = false;
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async {
            verifyCalls++;
            if (verifyCalls == 1) return true;
            return passAfterSwitch;
          },
          attempts: 1,
          retryDelay: Duration.zero,
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);

      await service.connect(hy2, fallbackNodes: const [hy2, vless]);
      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(service.currentState, ConnectionState.connected);
      expect(verifyCalls, 1);

      // После живого switchProtocol новый канал не пропускает 204 -> отказ!
      await expectLater(
        () => service.switchProtocol(ProtocolType.vlessReality),
        throwsA(isA<StateError>()),
      );
      expect(verifyCalls, 2);

      // Когда зонд 204 успешен — верификация проходит чисто.
      passAfterSwitch = true;
      await service.switchProtocol(ProtocolType.hysteria2);
      expect(verifyCalls, 3);
      expect(service.currentState, ConnectionState.connected);
    });
  });
}

class _DirectNoKillSwitchChannel extends MockVpnMethodChannel {
  @override
  bool get supportsPostCrashKillSwitch => false;

  @override
  Future<bool> setKillSwitch(bool enabled) async => false;

  @override
  Future<bool> enterKillSwitchHold() async => false;
}
