import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/exit_ip_probe.dart';
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/services/isolation_policy_resolver.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';
import '../../../mocks/mock_vpn_method_channel.dart';

class _RecordingSpyChannel extends MockVpnMethodChannel {
  final List<bool?> reloadKillSwitchArgs = <bool?>[];
  final List<bool> setKillSwitchArgs = <bool>[];
  String? throwCodeOnConnect;
  bool throwOnNextReload = false;

  @override
  Future<void> connect(
    String configJson, {
    bool? killSwitchEnabled,
    String coreName = VpnMethodChannel.defaultCoreName,
    List<String> includePackages = const <String>[],
    List<String> excludePackages = const <String>[],
  }) async {
    final code = throwCodeOnConnect;
    if (code != null) {
      throwCodeOnConnect = null;
      throw PlatformException(code: code, message: code);
    }
    await super.connect(
      configJson,
      killSwitchEnabled: killSwitchEnabled,
      coreName: coreName,
    );
  }

  @override
  Future<void> reloadConfig(
    String configJson, {
    bool? killSwitchEnabled,
    String coreName = VpnMethodChannel.defaultCoreName,
    List<String> includePackages = const <String>[],
    List<String> excludePackages = const <String>[],
  }) async {
    reloadKillSwitchArgs.add(killSwitchEnabled);
    if (throwOnNextReload) {
      throwOnNextReload = false;
      throw const VpnChannelException('reload_failed', code: 'RELOAD_FAILED');
    }
    await super.reloadConfig(
      configJson,
      killSwitchEnabled: killSwitchEnabled,
      coreName: coreName,
    );
  }

  @override
  Future<bool> setKillSwitch(bool enabled) {
    setKillSwitchArgs.add(enabled);
    return super.setKillSwitch(enabled);
  }
}

void main() {
  const hy2 = ServerNode(
    id: 'n1',
    name: 'DE-01',
    countryCode: 'DE',
    address: '198.51.100.10',
    protocol: ProtocolType.hysteria2,
    config: {'port': 443, 'password': 'pw'},
  );
  const vless = ServerNode(
    id: 'n1',
    name: 'DE-01',
    countryCode: 'DE',
    address: '198.51.100.10',
    protocol: ProtocolType.vlessReality,
    config: {
      'port': 443,
      'uuid': '00000000-0000-0000-0000-000000000000',
      'reality': {'public_key': 'pub', 'short_id': '12'},
    },
  );
  const secondNode = ServerNode(
    id: 'n2',
    name: 'NL-01',
    countryCode: 'NL',
    address: '198.51.100.20',
    protocol: ProtocolType.hysteria2,
    config: {'port': 443, 'password': 'pw'},
  );
  const brokenNode = ServerNode(
    id: 'bad',
    name: 'Broken',
    countryCode: 'NL',
    address: '198.51.100.30',
    protocol: ProtocolType.hysteria2,
    config: {'port': 443},
  );

  group('Strict Isolation Resilience & Edge Cases', () {
    late _RecordingSpyChannel channel;
    late SettingsController settings;
    late VpnConnectionService vpn;
    late ConnectionController connection;
    late FailoverOrchestrator failover;
    late StrictIsolationCoordinator coordinator;

    setUp(() async {
      channel = _RecordingSpyChannel();
      settings = SettingsController(
        service: SettingsService(storage: TestStorage()),
        onKillSwitchApplied: (v) => vpn.setKillSwitchEnabled(v),
        onStrictIsolationApplied: (s) => coordinator.applySettings(s),
      );
      await settings.initialize();
      vpn = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        routingSnapshotProvider: () => IsolationPolicyResolver.apply(
          const RoutingSnapshot(
            mode: RoutingMode.smart,
            bypassLocalNetwork: true,
            splitDnsEnabled: true,
          ),
          settings.strictIsolationSettings,
        ),
        killSwitchEnabled: () => settings.effectiveKillSwitchEnabled,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async => true,
          attempts: 1,
          retryDelay: Duration.zero,
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      connection = ConnectionController(vpn);
      failover = FailoverOrchestrator(
        healthMonitor: ProtocolHealthMonitor(
          healthProbe: (_) async => true,
          canaryProbe: (_, __) async => true,
        ),
      );
      coordinator = StrictIsolationCoordinator(
        settings: settings,
        vpnService: vpn,
        connection: connection,
        failover: failover,
        exitProbe: ExitIpProbe(
          traceFetcher: (_, __) async => 'ip=203.0.113.10\nloc=DE\n',
        ),
      )..start();
    });

    tearDown(() {
      coordinator.dispose();
      failover.dispose();
      connection.dispose();
      channel.dispose();
    });

    test(
        'не удерживает Kill Switch при VPN_PERMISSION_DENIED, ConfigGenerationException и не-hold ошибке',
        () async {
      await settings.setStrictIsolationEnabled(true);

      // 1. Отказ системного VPN-разрешения -> обычный отказ без Kill Switch hold.
      channel.throwCodeOnConnect = 'VPN_PERMISSION_DENIED';
      await expectLater(
        () => vpn.connect(hy2, fallbackNodes: const [hy2]),
        throwsA(isA<PlatformException>()),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vpn.isKillSwitchActive, isFalse);
      expect(channel.killSwitchEnabled, isFalse);

      // 2. Невалидный конфиг (ConfigGenerationException) -> без Kill Switch hold.
      await expectLater(
        () => vpn.connect(brokenNode, fallbackNodes: const [brokenNode]),
        throwsA(anything),
      );
      expect(vpn.isKillSwitchActive, isFalse);
      expect(channel.killSwitchEnabled, isFalse);

      // 3. В обычной (не-hold) ошибке повторное включение изоляции / KS не взводит WFP.
      await settings.setStrictIsolationEnabled(false);
      await settings.setStrictIsolationEnabled(true);
      await settings.setKillSwitch(true);
      expect(channel.setKillSwitchArgs.where((v) => v == true), isEmpty);
    });

    test(
        'передаёт killSwitchEnabled при live switchNode/switchProtocol и сохраняет якорь при сбое applySettings',
        () async {
      await settings.setStrictIsolationEnabled(true);
      await connection.connect(hy2, fallbackNodes: const [hy2, vless]);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(vpn.currentState, ConnectionState.connected);
      expect(coordinator.pinnedExit?.countryCode, 'DE');

      await vpn.switchProtocol(ProtocolType.vlessReality);
      await vpn.switchNode(secondNode, fallbackNodes: const [secondNode]);
      expect(
        channel.reloadKillSwitchArgs.every((arg) => arg == true),
        isTrue,
      );

      // Сбой applyStrictIsolation(false) не должен стирать текущий pin/таймер.
      channel.throwOnNextReload = true;
      await settings.setStrictIsolationEnabled(false);
      expect(settings.strictIsolationEnabled, isTrue);
      expect(coordinator.pinnedExit, isNotNull);
      expect(failover.strictSameExitOnly, isTrue);

      // Неконсистентный connect в error очищает старый _ipMismatch.
      await vpn.disconnect();
      await connection.connect(hy2, fallbackNodes: const [hy2]);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(connection.errorCode, isNot(ConnectionError.killSwitchActive));
    });
  });
}
