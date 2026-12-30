import 'dart:async';
import 'dart:convert';

import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/di/modules/tunnel_startup_recovery.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/tunnel_live_switcher.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:fetu/features/subscription/models/subscription_network_hints.dart';
import 'package:flutter/services.dart';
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

    test('отказ снять блокировку сохраняет прежний маршрут и статус', () async {
      final rejecting = _RejectKillSwitchChangeChannel()
        ..killSwitchEnabled = true;
      final service = VpnConnectionService(channel: rejecting);
      addTearDown(() {
        service.dispose();
        rejecting.dispose();
      });
      await service.ensureInitialStateSynced();
      await service.engageKillSwitch();
      expect(service.isKillSwitchActive, isTrue);

      await expectLater(
        service.setKillSwitchEnabled(false),
        throwsA(isA<VpnChannelException>()),
      );

      expect(rejecting.disconnectCalls, 0);
      expect(rejecting.killSwitchEnabled, isTrue);
      expect(service.isKillSwitchActive, isTrue);
      expect(service.currentState, ConnectionState.error);
    });

    test('отказ временно снять блокировку виден вызывающему', () async {
      final rejecting = _RejectKillSwitchChangeChannel()
        ..killSwitchEnabled = true;
      final service = VpnConnectionService(channel: rejecting);
      addTearDown(() {
        service.dispose();
        rejecting.dispose();
      });
      await service.ensureInitialStateSynced();
      await service.engageKillSwitch();

      await expectLater(
        service.suspendNativeKillSwitch(false),
        throwsA(isA<VpnChannelException>()),
      );
      expect(service.isKillSwitchActive, isTrue);
      expect(rejecting.disconnectCalls, 0);
    });

    test('неудачное удержание не отключает маршрут на поддерживаемой ОС',
        () async {
      final rejecting = _RejectKillSwitchHoldChannel();
      final service = VpnConnectionService(
        channel: rejecting,
        killSwitchEnabled: () => true,
      );
      final controller = ConnectionController(service);
      addTearDown(() {
        controller.dispose();
        service.dispose();
        rejecting.dispose();
      });
      await service.ensureInitialStateSynced();
      rejecting.simulateError('CORE_STOPPED');
      await Future<void>.delayed(Duration.zero);
      expect(service.currentState, ConnectionState.error);

      await service.handleChannelsExhausted();
      await Future<void>.delayed(Duration.zero);

      expect(rejecting.disconnectCalls, 0);
      expect(service.isKillSwitchActive, isFalse);
      expect(controller.errorCode, ConnectionError.killSwitchUnavailable);

      await service.setKillSwitchEnabled(false);
      expect(rejecting.disconnectCalls, 0);
    });

    test('сбой reload и отката требует подтверждения блокировки', () async {
      final rejecting = _RejectReloadAndHoldChannel();
      final service = VpnConnectionService(
        channel: rejecting,
        killSwitchEnabled: () => true,
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(() {
        service.dispose();
        rejecting.dispose();
      });
      await service.ensureInitialStateSynced();
      final connected = service.stateStream.firstWhere(
        (state) => state == ConnectionState.connected,
      );
      await service.connect(hy2, fallbackNodes: const [hy2, vless]);
      await connected.timeout(const Duration(seconds: 2));

      await expectLater(
        service.switchProtocol(ProtocolType.vlessReality),
        throwsA(isA<LiveSwitchFailure>()),
      );
      expect(rejecting.holdRequests, 1);
      expect(rejecting.disconnectCalls, 0);
      expect(service.isKillSwitchActive, isFalse);
      expect(service.currentState, ConnectionState.error);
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

    test('провал верификации откатывает конфиг ядра к прежнему каналу',
        () async {
      var verifyCalls = 0;
      var pass = true;
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async {
            verifyCalls++;
            return pass;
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

      // Новый канал ядро приняло, но трафик через него не пошёл.
      pass = false;
      await expectLater(
        service.switchProtocol(ProtocolType.vlessReality),
        throwsA(isA<StateError>()),
      );

      expect(verifyCalls, 2);
      expect(service.currentState, ConnectionState.error);
      expect(service.currentNode?.protocol, ProtocolType.hysteria2);
      expect(channel.reloadCalls, 2, reason: 'reload нового канала + откат');
      final config = jsonDecode(channel.currentConfig!) as Map<String, dynamic>;
      final outbound = (config['outbounds'] as List).cast<Map>().first;
      expect(outbound['type'], 'hysteria2');

      // После восстановления трафика следующий switch снова проходит.
      pass = true;
      await service.switchProtocol(ProtocolType.vlessReality);
      expect(verifyCalls, 3);
      expect(service.currentState, ConnectionState.connected);
      expect(service.currentNode?.protocol, ProtocolType.vlessReality);
    });

    test('тот же канал с тем же конфигом не запускает повторный зонд трафика',
        () async {
      var verifyCalls = 0;
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async {
            verifyCalls++;
            return true;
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

      await service.switchProtocol(
        ProtocolType.hysteria2,
        candidates: const [hy2, vless],
      );

      expect(channel.reloadCalls, 0);
      expect(verifyCalls, 1, reason: 'конфиг ядра не менялся');
      expect(service.currentState, ConnectionState.connected);
      expect(service.currentNode?.protocol, ProtocolType.hysteria2);
    });

    test(
        'если откат конфига после провала верификации не удался — держит Kill Switch',
        () async {
      final failingRollback = _FailSecondReloadChannel();
      addTearDown(failingRollback.dispose);
      var verifyCalls = 0;
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: failingRollback,
        killSwitchEnabled: () => true,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async {
            verifyCalls++;
            return verifyCalls == 1;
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

      await expectLater(
        service.switchProtocol(ProtocolType.vlessReality),
        throwsA(isA<StateError>()),
      );

      expect(failingRollback.reloadAttempts, 2);
      expect(service.currentState, ConnectionState.error);
      expect(service.isKillSwitchActive, isTrue);
      expect(service.currentNode?.protocol, ProtocolType.hysteria2);
    });

    test('switchNode не ждёт медленный networkHintResolver перед reloadConfig',
        () async {
      final hintGate = Completer<NetworkHintRule?>();
      var resolveCalls = 0;
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        networkHintResolver: () async {
          resolveCalls++;
          // Первый connect проходит сразу; отложенный hint после switchNode
          // удерживаем до disconnect, чтобы проверить защиту от гонки.
          if (resolveCalls == 2) return hintGate.future;
          return null;
        },
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async => true,
          attempts: 1,
          retryDelay: Duration.zero,
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(() {
        if (!hintGate.isCompleted) hintGate.complete(null);
        service.dispose();
      });

      await service.connect(hy2, fallbackNodes: const [hy2]);
      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(service.currentState, ConnectionState.connected);

      await service.switchNode(
        vless,
        fallbackNodes: const [vless],
      ).timeout(const Duration(seconds: 2));
      expect(channel.reloadCalls, 1);
      expect(service.currentNode?.protocol, ProtocolType.vlessReality);

      // Завершаем фоновую подсказку уже после отключения: она не должна
      // примениться к новой сессии (у `hy2` порт 443).
      await service.disconnect();
      hintGate.complete(const NetworkHintRule(recommendedPort: 8443));
      await Future<void>.delayed(Duration.zero);
      await service.connect(vless, fallbackNodes: const [vless]);
      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(service.canaryTcpPort, 443);
    });

    test('switchNode использует быструю двукратную проверку трафика и откат',
        () async {
      final timeouts = <Duration>[];
      var verifyCalls = 0;
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (timeout) async {
            verifyCalls++;
            timeouts.add(timeout);
            // Первый connect проходит, switch проваливает обе короткие попытки.
            return verifyCalls == 1;
          },
          timeout: const Duration(seconds: 4),
          attempts: 2,
          retryDelay: const Duration(milliseconds: 750),
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);

      await service.connect(hy2, fallbackNodes: const [hy2]);
      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(service.currentState, ConnectionState.connected);
      expect(verifyCalls, 1);
      expect(timeouts.first, const Duration(seconds: 4));

      await expectLater(
        service.switchNode(vless, fallbackNodes: const [vless]),
        throwsA(isA<StateError>()),
      );
      expect(verifyCalls, 3);
      expect(timeouts[1], DiagnosticsConstants.liveSwitchVerifyTimeout);
      expect(timeouts[2], DiagnosticsConstants.liveSwitchVerifyTimeout);
      expect(channel.reloadCalls, 2);
      expect(service.currentNode?.protocol, ProtocolType.hysteria2);
    });
  });
}

class _RejectKillSwitchChangeChannel extends MockVpnMethodChannel {
  @override
  Future<bool> setKillSwitch(bool enabled) async => false;
}

class _RejectKillSwitchHoldChannel extends MockVpnMethodChannel {
  @override
  Future<bool> enterKillSwitchHold() async => false;
}

class _RejectReloadAndHoldChannel extends _RejectKillSwitchHoldChannel {
  int holdRequests = 0;

  @override
  Future<bool> enterKillSwitchHold() {
    holdRequests++;
    return super.enterKillSwitchHold();
  }

  @override
  Future<void> reloadConfig(
    String configJson, {
    bool? killSwitchEnabled,
  }) async =>
      throw const VpnChannelException('reload failed', code: 'RELOAD_FAILED');
}

class _DirectNoKillSwitchChannel extends MockVpnMethodChannel {
  @override
  bool get supportsPostCrashKillSwitch => false;

  @override
  Future<bool> setKillSwitch(bool enabled) async => false;

  @override
  Future<bool> enterKillSwitchHold() async => false;
}

class _FailSecondReloadChannel extends MockVpnMethodChannel {
  int reloadAttempts = 0;

  @override
  Future<void> reloadConfig(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    reloadAttempts++;
    if (reloadAttempts == 2) {
      throw PlatformException(code: 'RELOAD_FAILED');
    }
    return super.reloadConfig(
      configJson,
      killSwitchEnabled: killSwitchEnabled,
    );
  }
}
