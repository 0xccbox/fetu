import 'dart:async';

import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart'
    show NativeVpnStatus, VpnChannelException;
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/subscription/models/subscription_network_hints.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../mocks/mock_vpn_method_channel.dart';

/// Канал, у которого `connect` «зависает» до явной команды теста.
class _HangingChannel extends MockVpnMethodChannel {
  final Completer<void> release = Completer<void>();
  int connectCalls = 0;
  int hardDisconnects = 0;

  @override
  Future<void> connect(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    connectCalls++;
    await release.future;
  }

  @override
  Future<void> disconnect() async {
    hardDisconnects++;
  }
}

/// Регрессия: подключение не должно висеть бесконечно без выхода.
void main() {
  const hy2 = ServerNode(
    id: 'pool-lv',
    name: 'Latvia',
    countryCode: 'LV',
    address: '198.51.100.20',
    protocol: ProtocolType.hysteria2,
    config: {'password': 'pw', 'port': 443},
  );

  late _HangingChannel channel;
  setUp(() => channel = _HangingChannel());
  tearDown(() {
    if (!channel.release.isCompleted) channel.release.complete();
    channel.dispose();
  });

  VpnConnectionService buildService({
    Duration watchdog = const Duration(milliseconds: 300),
  }) {
    final service = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
      connectWatchdogTimeout: watchdog,
      latencyFirstDelay: const Duration(hours: 1),
    );
    addTearDown(service.dispose);
    return service;
  }

  group('сторож зависшего подключения', () {
    test('через предел времени показывает ошибку и гасит нативное ядро',
        () async {
      final service = buildService();
      final codes = <String>[];
      service.coreErrorStream.listen(codes.add);

      unawaited(service.connect(hy2).catchError((Object _) {}));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(service.currentState, ConnectionState.connecting);

      await Future<void>.delayed(const Duration(milliseconds: 500));

      expect(service.currentState, ConnectionState.error);
      expect(channel.hardDisconnects, greaterThanOrEqualTo(1));
      expect(codes, contains(DiagnosticsConstants.connectTimeoutError));
    });

    test('поздно завершившийся старт не оживляет туннель после сторожа',
        () async {
      final service = buildService();
      unawaited(service.connect(hy2).catchError((Object _) {}));
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(service.currentState, ConnectionState.error);
      final disconnectsBefore = channel.hardDisconnects;

      channel.release.complete();
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(service.currentState, ConnectionState.error);
      expect(
        channel.hardDisconnects,
        greaterThan(disconnectsBefore),
        reason: 'поднявшийся позже туннель должен быть погашен',
      );
    });

    test('контроллер после сторожа даёт «Повторить» и не держит флаг запуска',
        () async {
      final service = buildService();
      final controller = ConnectionController(service);
      addTearDown(controller.dispose);

      unawaited(controller.connectFromSelection(() => hy2));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(controller.isStartingConnection, isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 600));

      expect(controller.state, ConnectionState.error);
      expect(controller.errorCode, ConnectionError.connectFailed);
      expect(controller.isStartingConnection, isFalse);
      expect(controller.canRetryLastConnection, isTrue);

      channel.release.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
  });

  group('отмена подключения', () {
    test('мгновенно возвращает «Отключено» без ошибки и гасит ядро', () async {
      final service = buildService(watchdog: const Duration(seconds: 30));
      final controller = ConnectionController(service);
      addTearDown(controller.dispose);

      unawaited(controller.connectFromSelection(() => hy2));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(controller.state, ConnectionState.connecting);

      await controller.cancelConnecting();

      expect(controller.state, ConnectionState.disconnected);
      expect(controller.errorCode, isNull);
      expect(controller.isStartingConnection, isFalse);
      expect(controller.isPreparing, isFalse);
      expect(controller.cancelGeneration, 1);
      expect(channel.hardDisconnects, 1);

      channel.release.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    test('позднее завершение старта после отмены не включает VPN', () async {
      final service = buildService(watchdog: const Duration(seconds: 30));
      final controller = ConnectionController(service);
      addTearDown(controller.dispose);

      unawaited(controller.connectFromSelection(() => hy2));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await controller.cancelConnecting();

      channel.release.complete();
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(controller.state, ConnectionState.disconnected);
      expect(controller.errorCode, isNull);
      expect(channel.hardDisconnects, greaterThanOrEqualTo(2));
    });

    test('попытка, стоявшая в очереди, после отмены не стартует', () async {
      final service = buildService(watchdog: const Duration(seconds: 30));

      unawaited(service.connect(hy2).catchError((Object _) {}));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      unawaited(service.connect(hy2).catchError((Object _) {}));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      await service.cancelConnecting();
      channel.release.complete();
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(channel.connectCalls, 1, reason: 'вторая попытка отменена');
      expect(service.currentState, ConnectionState.disconnected);
    });

    test('без активной попытки отмена ничего не ломает', () async {
      final service = buildService();

      final cancelled = await service.cancelConnecting();

      expect(cancelled, isFalse);
      expect(service.currentState, ConnectionState.disconnected);
    });
  });

  group('ограничение скрытых ожиданий до старта', () {
    test('зависшая предпроверка сети не блокирует подключение', () async {
      final fast = MockVpnMethodChannel();
      addTearDown(fast.dispose);
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: fast,
        connectPreflightTimeout: const Duration(milliseconds: 100),
        networkHintResolver: () => Completer<NetworkHintRule?>().future,
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);

      await service.connect(hy2).timeout(const Duration(seconds: 5));

      expect(service.currentState, isNot(ConnectionState.disconnected));
    });

    test('зонд трафика, который не отвечает, даёт ошибку, а не вечный экран',
        () async {
      final fast = MockVpnMethodChannel();
      addTearDown(fast.dispose);
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: fast,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) => Completer<bool>().future,
          timeout: const Duration(milliseconds: 100),
          attempts: 1,
          retryDelay: Duration.zero,
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);

      await service.connect(hy2);
      await Future<void>.delayed(const Duration(milliseconds: 2600));

      expect(service.currentState, ConnectionState.error);
    });
  });
  group('сторож не вмешивается в чужие операции (регрессии ревью)', () {
    test('идущее восстановление после провала трафика сторож не рвёт',
        () async {
      final fast = MockVpnMethodChannel();
      addTearDown(fast.dispose);
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: fast,
        connectWatchdogTimeout: const Duration(milliseconds: 300),
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async => false,
          attempts: 1,
          retryDelay: Duration.zero,
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);
      final codes = <String>[];
      service.coreErrorStream.listen(codes.add);

      await service.connect(hy2);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(service.currentState, ConnectionState.error);

      // Перебор каналов идёт заметно дольше предела сторожа — так бывает по
      // замыслу (20 с на `reloadConfig` и проба на каждый канал).
      final batch = service.runFailoverBatch(() async {
        await Future<void>.delayed(const Duration(milliseconds: 1000));
        return false;
      });
      await Future<void>.delayed(const Duration(milliseconds: 700));

      expect(service.currentState, ConnectionState.connecting);
      expect(codes, isNot(contains(DiagnosticsConstants.connectTimeoutError)));
      await batch;
    });

    test('поздний нативный connected после отмены не включает VPN', () async {
      final service = buildService(watchdog: const Duration(seconds: 30));
      final states = <ConnectionState>[];
      service.stateStream.listen(states.add);

      unawaited(service.connect(hy2).catchError((Object _) {}));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await service.cancelConnecting();
      expect(service.currentState, ConnectionState.disconnected);

      channel.emitNativeStatus(NativeVpnStatus.connected);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(service.currentState, ConnectionState.disconnected);
      expect(states, isNot(contains(ConnectionState.connected)));
    });

    test('поздний нативный connected после сторожа не включает VPN', () async {
      final service = buildService();
      unawaited(service.connect(hy2).catchError((Object _) {}));
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(service.currentState, ConnectionState.error);

      channel.emitNativeStatus(NativeVpnStatus.connected);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(service.currentState, ConnectionState.error);
    });

    test('новый явный запуск после отмены снова принимает connected', () async {
      final fast = MockVpnMethodChannel();
      addTearDown(fast.dispose);
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: fast,
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);

      unawaited(service.connect(hy2).catchError((Object _) {}));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await service.cancelConnecting();
      await Future<void>.delayed(const Duration(milliseconds: 150));

      await service.connect(hy2);
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(service.currentState, ConnectionState.connected);
    });

    test('при включённом Kill Switch сторож удерживает блокировку', () async {
      channel.killSwitchEnabled = true;
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        killSwitchEnabled: () => true,
        connectWatchdogTimeout: const Duration(milliseconds: 300),
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);

      unawaited(service.connect(hy2).catchError((Object _) {}));
      await Future<void>.delayed(const Duration(milliseconds: 700));

      expect(service.currentState, ConnectionState.error);
      expect(service.isKillSwitchActive, isTrue);
      expect(
        channel.hardDisconnects,
        0,
        reason:
            'блокировка удерживается, трафик не отпускается голым отключением',
      );
    });

    test(
        'в фоне (системный диалог VPN) сторож ждёт, при возврате считает заново',
        () async {
      final service = buildService();
      unawaited(service.connect(hy2).catchError((Object _) {}));
      await Future<void>.delayed(const Duration(milliseconds: 100));

      service.setConnectWatchdogSuspended(true);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(service.currentState, ConnectionState.connecting);

      service.setConnectWatchdogSuspended(false);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(service.currentState, ConnectionState.connecting);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(service.currentState, ConnectionState.error);
    });

    test('отмена зависшего старта сразу освобождает очередь для нового запуска',
        () async {
      final firstGate = Completer<void>();
      var calls = 0;
      var disconnects = 0;
      final gated = _PerCallChannel(
        onConnect: () async {
          calls++;
          if (calls == 1) await firstGate.future;
        },
        onDisconnect: () async => disconnects++,
      );
      addTearDown(() {
        if (!firstGate.isCompleted) firstGate.complete();
        gated.dispose();
      });
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: gated,
        connectWatchdogTimeout: const Duration(seconds: 30),
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);

      unawaited(service.connect(hy2).catchError((Object _) {}));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await service.cancelConnecting();
      final disconnectsAfterCancel = disconnects;

      await service.connect(hy2).timeout(const Duration(seconds: 2));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(calls, 2);
      expect(service.currentState, ConnectionState.connected);

      // Позднее завершение первой попытки не должно рвать вторую сессию.
      firstGate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(service.currentState, ConnectionState.connected);
      expect(disconnects, disconnectsAfterCancel);
    });

    test('handleChannelsExhausted из connected реально закрывает мёртвый TUN',
        () async {
      final fast = MockVpnMethodChannel();
      addTearDown(fast.dispose);
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: fast,
        latencyFirstDelay: const Duration(hours: 1),
      );
      final controller = ConnectionController(service);
      addTearDown(() {
        controller.dispose();
        service.dispose();
      });
      await service.connect(hy2);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(service.currentState, ConnectionState.connected);

      await service.handleChannelsExhausted();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(service.currentState, ConnectionState.error);
      expect(controller.errorCode, ConnectionError.channelsExhausted);
      expect(fast.disconnectCalls, greaterThanOrEqualTo(1));
    });

    test('extraProbeBudget расширяет внешний бюджет медленной проверки',
        () async {
      final fast = MockVpnMethodChannel();
      addTearDown(fast.dispose);
      var attempts = 0;
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: fast,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async {
            attempts++;
            await Future<void>.delayed(const Duration(milliseconds: 2200));
            return true;
          },
          timeout: const Duration(milliseconds: 50),
          attempts: 1,
          retryDelay: Duration.zero,
          extraProbeBudget: const Duration(milliseconds: 1000),
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);

      await service.connect(hy2);
      await Future<void>.delayed(const Duration(milliseconds: 2500));

      expect(attempts, 1);
      expect(service.currentState, ConnectionState.connected);
    });

    test('отменённая попытка не запускает резервный релей поверх новой сессии',
        () async {
      final firstRelayGate = Completer<void>();
      var calls = 0;
      final channel = _PerCallChannel(
        onConnect: () async {
          calls++;
          if (calls == 1) {
            await firstRelayGate.future;
            throw const VpnChannelException('relay 1 failed', code: 'FAILED');
          }
        },
        onDisconnect: () async {},
      );
      addTearDown(() {
        if (!firstRelayGate.isCompleted) firstRelayGate.complete();
        channel.dispose();
      });
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        connectWatchdogTimeout: const Duration(seconds: 30),
        latencyFirstDelay: const Duration(hours: 1),
      );
      addTearDown(service.dispose);
      const relay1 = ServerNode(
        id: 'relay-1',
        name: 'R1',
        countryCode: 'FI',
        address: '198.51.100.31',
        protocol: ProtocolType.hysteria2,
        config: {'password': 'pw', 'port': 443},
      );
      const relay2 = ServerNode(
        id: 'relay-2',
        name: 'R2',
        countryCode: 'SE',
        address: '198.51.100.32',
        protocol: ProtocolType.hysteria2,
        config: {'password': 'pw', 'port': 443},
      );

      unawaited(
        service.connect(
          hy2,
          relayCandidates: const [relay1, relay2],
        ).catchError((Object _) {}),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await service.cancelConnecting();
      await service.connect(hy2).timeout(const Duration(seconds: 2));
      expect(calls, 2);

      // Поздний сбой relay 1 не должен запускать relay 2 поверх новой сессии.
      firstRelayGate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(calls, 2);
      expect(service.currentState, ConnectionState.connected);
    });
  });
}

class _PerCallChannel extends MockVpnMethodChannel {
  _PerCallChannel({
    required this.onConnect,
    required this.onDisconnect,
  });

  final Future<void> Function() onConnect;
  final Future<void> Function() onDisconnect;

  @override
  Future<void> connect(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    await onConnect();
    emitNativeStatus(NativeVpnStatus.connected);
  }

  @override
  Future<void> disconnect() async {
    await onDisconnect();
    emitNativeStatus(NativeVpnStatus.disconnected);
  }
}
