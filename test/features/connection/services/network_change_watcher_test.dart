import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fetu/core/platform/physical_network_change.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/network_change_watcher.dart';
import 'package:fetu/features/servers/services/network_probe_service.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NetworkChangeWatcher — дебаунс, flap guard и хэндовер', () {
    late StreamController<List<ConnectivityResult>> connectivityController;
    late List<NetworkSnapshot> handedOverSnapshots;
    late List<ProtocolType?> handedOverProtocols;
    late List<int?> handedOverMtus;
    NetworkSnapshot mockProbeResult = NetworkSnapshot(
      kind: NetworkKind.wifi,
      fingerprint: 'wifi:home',
      ssid: 'Home Wi-Fi',
      timestamp: DateTime.now(),
    );

    setUp(() {
      connectivityController =
          StreamController<List<ConnectivityResult>>.broadcast();
      handedOverSnapshots = [];
      handedOverProtocols = [];
      handedOverMtus = [];
    });

    tearDown(() {
      connectivityController.close();
    });

    test('дебаунс объединяет частые всплески сети в один вызов', () async {
      final probe = _MockProbeService(() => mockProbeResult);
      final watcher = NetworkChangeWatcher(
        connectivityStream: connectivityController.stream,
        probeService: probe,
        debounceDuration: const Duration(milliseconds: 60),
        onHandover: (snapshot, {targetProtocol, suggestedMtu}) async {
          handedOverSnapshots.add(snapshot);
        },
      )..start();

      watcher.updateTunnelState(
        isConnected: true,
        currentProtocol: ProtocolType.hysteria2,
      );

      // Имитируем мигание интерфейса при выходе из дома
      connectivityController.add([ConnectivityResult.none]);
      await Future.delayed(const Duration(milliseconds: 20));
      connectivityController.add([ConnectivityResult.mobile]);
      await Future.delayed(const Duration(milliseconds: 20));

      mockProbeResult = NetworkSnapshot(
        kind: NetworkKind.cellular,
        fingerprint: 'cell:lte',
        suggestedMtu: 1360,
        timestamp: DateTime.now(),
      );
      connectivityController.add([ConnectivityResult.mobile]);

      // Ждём завершения дебаунса
      await Future.delayed(const Duration(milliseconds: 120));

      expect(handedOverSnapshots, hasLength(1));
      expect(handedOverSnapshots.first.kind, NetworkKind.cellular);
      expect(handedOverSnapshots.first.fingerprint, 'cell:lte');

      watcher.dispose();
    });

    test('переход на Cellular сохраняет живой протокол и рекомендует MTU сети',
        () async {
      final probe = _MockProbeService(() => mockProbeResult);
      final watcher = NetworkChangeWatcher(
        connectivityStream: connectivityController.stream,
        probeService: probe,
        debounceDuration: const Duration(milliseconds: 40),
        onHandover: (snapshot, {targetProtocol, suggestedMtu}) async {
          handedOverSnapshots.add(snapshot);
          handedOverProtocols.add(targetProtocol);
          handedOverMtus.add(suggestedMtu);
        },
      )..start();

      watcher.updateTunnelState(
        isConnected: true,
        currentProtocol: ProtocolType.hysteria2,
        availableProtocols: [ProtocolType.hysteria2, ProtocolType.vlessReality],
      );

      mockProbeResult = NetworkSnapshot(
        kind: NetworkKind.cellular,
        fingerprint: 'cell:mobile',
        suggestedMtu: 1360,
        timestamp: DateTime.now(),
      );

      connectivityController.add([ConnectivityResult.mobile]);
      await Future.delayed(const Duration(milliseconds: 80));

      expect(handedOverSnapshots, hasLength(1));
      expect(handedOverProtocols.first, isNull);
      expect(handedOverMtus.first, 1360);

      watcher.dispose();
    });

    test('сотовая auto-TCP переключает QUIC-only TrustTunnel на TCP-канал',
        () async {
      final probe = _ScriptedProbeService(({required checkCaptive}) async {
        if (!checkCaptive) {
          return NetworkSnapshot(
            kind: NetworkKind.wifi,
            fingerprint: 'wifi:base',
            timestamp: DateTime.now(),
          );
        }
        return NetworkSnapshot(
          kind: NetworkKind.cellular,
          fingerprint: 'cell:lte',
          suggestedMtu: 1360,
          timestamp: DateTime.now(),
        );
      });
      final handed = <ProtocolType?>[];
      final watcher = NetworkChangeWatcher(
        connectivityStream: connectivityController.stream,
        probeService: probe,
        debounceDuration: const Duration(milliseconds: 20),
        enableCellularAutoTcp: true,
        onHandover: (snapshot, {targetProtocol, suggestedMtu}) async {
          handed.add(targetProtocol);
        },
      )..start();
      addTearDown(watcher.dispose);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final quic = _channelNode(
        ProtocolType.trusttunnel,
        const {'port': 443, 'quic': true},
      );
      final masque = _channelNode(
        ProtocolType.masque,
        const {'port': 443, 'profile': 'standard', 'vhttp': 'h3'},
      );
      final vless = _channelNode(
        ProtocolType.vlessReality,
        const {'port': 443},
      );
      watcher.updateTunnelState(
        isConnected: true,
        currentProtocol: ProtocolType.trusttunnel,
        currentNode: quic,
        availableProtocols: const [
          ProtocolType.trusttunnel,
          ProtocolType.masque,
          ProtocolType.vlessReality,
        ],
        availableCandidates: [quic, masque, vless],
      );
      connectivityController.add(const [ConnectivityResult.mobile]);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(handed, [ProtocolType.vlessReality]);
    });

    test('хэндовер через NetworkProfileMemory не считает QUIC-only профиль TCP',
        () async {
      final probe = _ScriptedProbeService(({required checkCaptive}) async {
        if (!checkCaptive) {
          return NetworkSnapshot(
            kind: NetworkKind.wifi,
            fingerprint: 'wifi:base',
            timestamp: DateTime.now(),
          );
        }
        return NetworkSnapshot(
          kind: NetworkKind.cellular,
          fingerprint: 'cell:lte',
          timestamp: DateTime.now(),
        );
      });
      final memory = NetworkProfileMemory(
        fingerprintProvider: () async => 'cell:lte',
      );
      final handed = <ProtocolType?>[];
      final watcher = NetworkChangeWatcher(
        connectivityStream: connectivityController.stream,
        probeService: probe,
        networkMemory: memory,
        debounceDuration: const Duration(milliseconds: 20),
        onHandover: (snapshot, {targetProtocol, suggestedMtu}) async {
          handed.add(targetProtocol);
        },
      )..start();
      addTearDown(watcher.dispose);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final quic = _channelNode(
        ProtocolType.trusttunnel,
        const {'port': 443, 'quic': true},
      );
      final masque = _channelNode(
        ProtocolType.masque,
        const {'port': 443, 'profile': 'standard', 'vhttp': 'h3'},
      );
      final vless = _channelNode(
        ProtocolType.vlessReality,
        const {'port': 443},
      );
      watcher.updateTunnelState(
        isConnected: true,
        currentProtocol: ProtocolType.trusttunnel,
        currentNode: quic,
        availableProtocols: const [
          ProtocolType.trusttunnel,
          ProtocolType.masque,
          ProtocolType.vlessReality,
        ],
        availableCandidates: [quic, masque, vless],
      );
      connectivityController.add(const [ConnectivityResult.mobile]);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(handed, [ProtocolType.vlessReality]);
    });

    test('нативные физические события игнорируют шум VPN в connectivity_plus',
        () async {
      final physicalCtrl = StreamController<PhysicalNetworkChange>.broadcast();
      addTearDown(physicalCtrl.close);
      var lostCount = 0;
      var restoredCount = 0;
      final handedOver = <NetworkSnapshot>[];

      final probe = _MockProbeService(
        () => NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:home',
          timestamp: DateTime.now(),
        ),
      );
      final watcher = NetworkChangeWatcher(
        connectivityStream: connectivityController.stream,
        physicalNetworkStream: physicalCtrl.stream,
        probeService: probe,
        debounceDuration: const Duration(milliseconds: 40),
        onNetworkLost: () => lostCount++,
        onNetworkRestored: () => restoredCount++,
        onHandover: (snapshot, {targetProtocol, suggestedMtu}) async {
          handedOver.add(snapshot);
        },
      )..start();
      addTearDown(watcher.dispose);
      watcher.updateTunnelState(isConnected: true);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      physicalCtrl.add(
        const PhysicalNetworkChange(
          action: PhysicalNetworkAction.changed,
          kind: 'wifi',
          networkKey: 'net_1',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      handedOver.clear();
      physicalCtrl.add(
        const PhysicalNetworkChange(
          action: PhysicalNetworkAction.lost,
          kind: 'none',
          networkKey: '',
        ),
      );
      connectivityController.add([ConnectivityResult.none]);
      connectivityController.add(
        [ConnectivityResult.wifi, ConnectivityResult.vpn],
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(lostCount, 1, reason: 'потеря физической сети сообщена один раз');

      physicalCtrl.add(
        const PhysicalNetworkChange(
          action: PhysicalNetworkAction.restored,
          kind: 'wifi',
          networkKey: 'net_1',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 1100));

      expect(restoredCount, 1);
      expect(lostCount, 1);
      expect(handedOver, isEmpty);

      // Повторное событие "changed" с тем же networkKey не вызывает лишний reload.
      physicalCtrl.add(
        const PhysicalNetworkChange(
          action: PhysicalNetworkAction.changed,
          kind: 'wifi',
          networkKey: 'net_1',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(handedOver, isEmpty);
    });

    test(
        'нативное событие Wi-Fi → LTE передаёт MTU и тип сети без зондов через VPN',
        () async {
      final physicalCtrl = StreamController<PhysicalNetworkChange>.broadcast();
      addTearDown(physicalCtrl.close);
      var probeCalls = 0;
      final probe = _MockProbeService(() {
        probeCalls++;
        return NetworkSnapshot(
          kind: NetworkKind.other,
          fingerprint: 'net:other',
          timestamp: DateTime.now(),
        );
      });
      NetworkSnapshot? last;
      ProtocolType? lastTarget = ProtocolType.hysteria2;
      final watcher = NetworkChangeWatcher(
        connectivityStream: connectivityController.stream,
        physicalNetworkStream: physicalCtrl.stream,
        probeService: probe,
        debounceDuration: const Duration(milliseconds: 40),
        onHandover: (snapshot, {targetProtocol, suggestedMtu}) async {
          last = snapshot;
          lastTarget = targetProtocol;
        },
      )..start();
      addTearDown(watcher.dispose);
      watcher.updateTunnelState(
        isConnected: true,
        currentProtocol: ProtocolType.hysteria2,
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final baselineProbes = probeCalls;

      physicalCtrl.add(
        const PhysicalNetworkChange(
          action: PhysicalNetworkAction.changed,
          kind: 'wifi',
          networkKey: 'net_wifi',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
      physicalCtrl.add(
        const PhysicalNetworkChange(
          action: PhysicalNetworkAction.changed,
          kind: 'cellular',
          networkKey: 'net_lte',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(last, isNotNull);
      expect(last!.kind, NetworkKind.cellular);
      expect(last!.suggestedMtu, 1360);
      expect(lastTarget, isNull);
      expect(
        probeCalls,
        baselineProbes,
        reason: 'при живом физическом источнике сеть берётся из события моста',
      );
    });

    test('flap guard блокирует избыточные хэндоверы сверх лимита в минуту',
        () async {
      var callCount = 0;
      final probe = _MockProbeService(() {
        callCount++;
        return NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:net_$callCount',
          ssid: 'Wi-Fi $callCount',
          timestamp: DateTime.now(),
        );
      });

      final watcher = NetworkChangeWatcher(
        connectivityStream: connectivityController.stream,
        probeService: probe,
        debounceDuration: const Duration(milliseconds: 20),
        maxHandoverPerMinute: 2,
        onHandover: (snapshot, {targetProtocol, suggestedMtu}) async {
          handedOverSnapshots.add(snapshot);
        },
      )..start();

      watcher.updateTunnelState(isConnected: true);

      // Генерируем 4 смены сети
      for (var i = 0; i < 4; i++) {
        connectivityController.add([ConnectivityResult.wifi]);
        await Future.delayed(const Duration(milliseconds: 35));
      }

      // Разрешено максимум 2 хэндовера
      expect(handedOverSnapshots.length, lessThanOrEqualTo(2));

      watcher.dispose();
    });

    test(
        'устаревший зонд флаппинга не перетирает свежий снимок и не шлёт лишний хэндовер',
        () async {
      final slow = Completer<NetworkSnapshot>();
      final fast = Completer<NetworkSnapshot>();
      var probeCalls = 0;
      final probe = _ScriptedProbeService(({required checkCaptive}) {
        if (!checkCaptive) {
          return Future.value(
            NetworkSnapshot(
              kind: NetworkKind.wifi,
              fingerprint: 'wifi:baseline',
              timestamp: DateTime.now(),
            ),
          );
        }
        probeCalls++;
        return probeCalls == 1 ? slow.future : fast.future;
      });
      final watcher = NetworkChangeWatcher(
        connectivityStream: connectivityController.stream,
        probeService: probe,
        debounceDuration: const Duration(milliseconds: 20),
        onHandover: (snapshot, {targetProtocol, suggestedMtu}) async {
          handedOverSnapshots.add(snapshot);
        },
      )..start();
      addTearDown(() {
        watcher.dispose();
      });
      await Future<void>.delayed(const Duration(milliseconds: 5));
      watcher.updateTunnelState(
        isConnected: true,
        currentProtocol: ProtocolType.hysteria2,
        availableProtocols: const [ProtocolType.hysteria2],
      );

      // Первое событие запускает долгий зонд Wi-Fi.
      connectivityController.add(const [ConnectivityResult.wifi]);
      for (var i = 0; i < 200 && probeCalls < 1; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(probeCalls, 1);

      // Сеть успела смениться на сотовую: старый зонд должен быть отброшен.
      connectivityController.add(const [ConnectivityResult.mobile]);
      for (var i = 0; i < 200 && probeCalls < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(probeCalls, 2);
      fast.complete(
        NetworkSnapshot(
          kind: NetworkKind.cellular,
          fingerprint: 'cell:lte',
          suggestedMtu: 1360,
          timestamp: DateTime.now(),
        ),
      );
      for (var i = 0; i < 200 && handedOverSnapshots.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(handedOverSnapshots.map((s) => s.fingerprint), ['cell:lte']);

      slow.complete(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:old',
          timestamp: DateTime.now(),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(handedOverSnapshots.map((s) => s.fingerprint), ['cell:lte']);
      expect(watcher.lastSnapshot?.fingerprint, 'cell:lte');
    });

    test(
        'ошибка зонда или хэндовера не роняет наблюдатель и не блокирует следующий',
        () async {
      var probeCalls = 0;
      var handoverCalls = 0;
      final probe = _ScriptedProbeService(({required checkCaptive}) async {
        if (!checkCaptive) {
          return NetworkSnapshot(
            kind: NetworkKind.wifi,
            fingerprint: 'wifi:base',
            timestamp: DateTime.now(),
          );
        }
        probeCalls++;
        if (probeCalls == 1) throw StateError('probe failed');
        return NetworkSnapshot(
          kind: NetworkKind.cellular,
          fingerprint: 'cell:recovered',
          suggestedMtu: 1360,
          timestamp: DateTime.now(),
        );
      });
      final watcher = NetworkChangeWatcher(
        connectivityStream: connectivityController.stream,
        probeService: probe,
        debounceDuration: const Duration(milliseconds: 20),
        onHandover: (snapshot, {targetProtocol, suggestedMtu}) async {
          handoverCalls++;
          if (handoverCalls == 1) throw StateError('handover failed');
        },
      )..start();
      addTearDown(() {
        watcher.dispose();
      });
      await Future<void>.delayed(const Duration(milliseconds: 5));
      watcher.updateTunnelState(
        isConnected: true,
        currentProtocol: ProtocolType.hysteria2,
      );

      connectivityController.add(const [ConnectivityResult.mobile]);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(probeCalls, 1);
      expect(handoverCalls, 0);

      // Следующее событие с другим отпечатком снова доходит до хэндовера.
      connectivityController.add(const [ConnectivityResult.mobile]);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(probeCalls, 2);
      expect(handoverCalls, 1);
      expect(watcher.lastSnapshot?.fingerprint, 'cell:recovered');
    });

    test('чистый сигнал vpn без физического NIC не вызывает хэндовер на ПК',
        () async {
      var probeCalls = 0;
      var handoverCalls = 0;
      final probe = _MockProbeService(() {
        probeCalls++;
        return NetworkSnapshot(
          kind: NetworkKind.other,
          fingerprint: 'net:other',
          suggestedMtu: 1420,
          timestamp: DateTime.now(),
        );
      });
      final watcher = NetworkChangeWatcher(
        connectivityStream: connectivityController.stream,
        probeService: probe,
        debounceDuration: const Duration(milliseconds: 20),
        onHandover: (snapshot, {targetProtocol, suggestedMtu}) async {
          handoverCalls++;
        },
      )..start();
      addTearDown(watcher.dispose);
      watcher.updateTunnelState(
        isConnected: true,
        currentProtocol: ProtocolType.vlessReality,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      probeCalls = 0;

      connectivityController.add(const [ConnectivityResult.vpn]);
      connectivityController.add(
        const [ConnectivityResult.vpn, ConnectivityResult.none],
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(probeCalls, 0);
      expect(handoverCalls, 0);
    });
  });
}

ServerNode _channelNode(ProtocolType protocol, Map<String, dynamic> config) =>
    ServerNode(
      id: protocol.name,
      name: protocol.name,
      countryCode: 'DE',
      address: 'vpn.example',
      protocol: protocol,
      config: config,
    );

class _ScriptedProbeService extends NetworkProbeService {
  _ScriptedProbeService(this._handler);

  final Future<NetworkSnapshot> Function({required bool checkCaptive}) _handler;

  @override
  Future<NetworkSnapshot> probeCurrentNetwork({
    bool checkCaptive = false,
    DateTime? now,
  }) =>
      _handler(checkCaptive: checkCaptive);
}

class _MockProbeService extends NetworkProbeService {
  _MockProbeService(this._provider);
  final NetworkSnapshot Function() _provider;

  @override
  Future<NetworkSnapshot> probeCurrentNetwork({
    bool checkCaptive = false,
    DateTime? now,
  }) async {
    return _provider();
  }
}
