import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/network_change_watcher.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/servers/models/network_snapshot.dart';
import 'package:fetu/features/servers/services/network_probe_service.dart';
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
      label: 'Home Wi-Fi',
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
        label: 'LTE',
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

    test('переход на Cellular рекомендует безопасный TCP и MTU', () async {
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
        label: 'Cellular',
        suggestedMtu: 1360,
        timestamp: DateTime.now(),
      );

      connectivityController.add([ConnectivityResult.mobile]);
      await Future.delayed(const Duration(milliseconds: 80));

      expect(handedOverSnapshots, hasLength(1));
      expect(handedOverProtocols.first, ProtocolType.vlessReality);
      expect(handedOverMtus.first, 1360);

      watcher.dispose();
    });

    test('flap guard блокирует избыточные хэндоверы сверх лимита в минуту',
        () async {
      var callCount = 0;
      final probe = _MockProbeService(() {
        callCount++;
        return NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:net_$callCount',
          label: 'Wi-Fi $callCount',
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
  });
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
