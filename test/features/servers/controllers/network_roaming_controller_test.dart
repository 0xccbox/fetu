import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/subscription/models/subscription_network_hints.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  group('NetworkRoamingController — настройки и персистентность', () {
    late TestStorage storage;
    late NetworkProfileMemory memory;
    late NetworkRoamingController controller;

    setUp(() {
      storage = TestStorage();
      memory = NetworkProfileMemory(
        storage: storage,
        fingerprintProvider: () async => 'wifi:home_123',
      );
      controller = NetworkRoamingController(
        memory: memory,
        storage: storage,
      );
    });

    tearDown(() {
      controller.dispose();
    });

    test('initialize загружает снимок сети и дефолтные тумблеры', () async {
      await controller.initialize();

      expect(controller.isSmartRoamingEnabled, isTrue);
      expect(controller.forceCellularStealth, isTrue);
      expect(controller.isLoading, isFalse);
    });

    test('переключение тумблеров сохраняется в хранилище', () async {
      await controller.initialize();
      await controller.setSmartRoamingEnabled(false);
      await controller.setForceCellularStealth(false);

      expect(controller.isSmartRoamingEnabled, isFalse);
      expect(controller.forceCellularStealth, isFalse);

      final restored =
          NetworkRoamingController(memory: memory, storage: storage);
      await restored.initialize();

      expect(restored.isSmartRoamingEnabled, isFalse);
      expect(restored.forceCellularStealth, isFalse);
      restored.dispose();
    });

    test('доверенная сеть: пометка сохраняется в профиле', () async {
      await controller.initialize();
      await controller.updateSnapshot(
        NetworkSnapshot(
          kind: NetworkKind.wifi,
          fingerprint: 'wifi:home_123',
          label: 'Home Wi-Fi',
          timestamp: DateTime.now(),
        ),
      );

      expect(controller.isCurrentNetworkTrusted, isFalse);
      await controller.setTrusted('wifi:home_123', true);

      expect(controller.isCurrentNetworkTrusted, isTrue);
    });
  });

  group('SubscriptionNetworkHints — правила и сопоставление', () {
    test('подбирает подсказку для сотовой сети по типу интерфейса', () {
      const hints = SubscriptionNetworkHints(
        rules: [
          NetworkHintRule(
            networkKind: NetworkKind.cellular,
            mtu: 1360,
          ),
          NetworkHintRule(
            networkKind: NetworkKind.wifi,
            mtu: 1500,
          ),
        ],
      );

      final cellSnapshot = NetworkSnapshot(
        kind: NetworkKind.cellular,
        fingerprint: 'cell:test',
        label: 'Cellular',
        timestamp: DateTime.now(),
      );

      final match = hints.findBestHint(cellSnapshot);
      expect(match, isNotNull);
      expect(match!.mtu, 1360);
    });

    test('сопоставляет подсказку по оператору (carrier pattern)', () {
      const hints = SubscriptionNetworkHints(
        rules: [
          NetworkHintRule(
            carrierPattern: 'turkcell',
            mtu: 1380,
          ),
        ],
      );

      final snapshot = NetworkSnapshot(
        kind: NetworkKind.cellular,
        fingerprint: 'cell:286_01',
        label: 'Mobile',
        carrier: 'Turkcell TR',
        timestamp: DateTime.now(),
      );

      final match = hints.findBestHint(snapshot);
      expect(match, isNotNull);
      expect(match!.mtu, 1380);
    });
  });
}
