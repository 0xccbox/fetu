import 'package:fetu/features/connection/models/connection_scenario.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ConnectionScenario', () {
    test('встроенные пресеты покрывают три режима маршрута', () {
      expect(ConnectionScenario.builtIns, hasLength(3));
      expect(
        ConnectionScenario.builtIns.every((s) => !s.isCustom),
        isTrue,
      );
      expect(ConnectionScenario.home.routingMode, RoutingMode.smart);
      expect(ConnectionScenario.home.strictIsolation, isFalse);
      expect(ConnectionScenario.maximum.routingMode, RoutingMode.global);
      expect(ConnectionScenario.maximum.strictIsolation, isTrue);
      expect(ConnectionScenario.selective.routingMode, RoutingMode.selective);
      expect(ConnectionScenario.selective.strictIsolation, isFalse);
    });

    test('свой сценарий сериализуется и восстанавливается без потерь', () {
      const scenario = ConnectionScenario(
        id: 'custom:42',
        preset: ScenarioPreset.custom,
        customName: 'Работа',
        routingMode: RoutingMode.selective,
        strictIsolation: true,
        smartSelection: false,
        providerKey: 'primary',
        nodeId: 'de-1',
        nodeLabel: '🇩🇪 Frankfurt',
        channelKey: 'vlessReality:xhttp',
      );

      final restored = ConnectionScenario.tryFromJson(scenario.toJson());

      expect(restored, scenario);
      expect(restored?.hasPinnedNode, isTrue);
      expect(restored?.isCustom, isTrue);
    });

    test('сценарий с умным выбором не считается закреплённым сервером', () {
      const scenario = ConnectionScenario(
        id: 'custom:43',
        preset: ScenarioPreset.custom,
        customName: 'Умный',
        routingMode: RoutingMode.smart,
        strictIsolation: false,
        smartSelection: true,
        providerKey: 'primary',
      );

      final restored = ConnectionScenario.tryFromJson(scenario.toJson());

      expect(restored, scenario);
      expect(restored?.hasPinnedNode, isFalse);
    });

    test('битые и неполные записи отклоняются', () {
      expect(ConnectionScenario.tryFromJson(null), isNull);
      expect(ConnectionScenario.tryFromJson('oops'), isNull);
      expect(ConnectionScenario.tryFromJson({'id': 'x'}), isNull);
      expect(
        ConnectionScenario.tryFromJson({
          'id': 'x',
          'preset': 'custom',
          'routingMode': 'smart',
        }),
        isNull,
        reason: 'у своего сценария должно быть название',
      );
      expect(
        ConnectionScenario.tryFromJson({
          'id': 'x',
          'preset': 'custom',
          'name': 'Дом',
          'routingMode': 'unknown',
        }),
        isNull,
      );
      expect(
        ConnectionScenario.tryFromJson({
          'id': 'x',
          'preset': 'custom',
          'name': 'x' * (ConnectionScenario.maxNameLength + 1),
          'routingMode': 'smart',
        }),
        isNull,
      );
    });
  });
}
