import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/models/tunnel_core.dart';
import 'package:fetu/features/connection/services/tunnel_config_composer.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:flutter_test/flutter_test.dart';

const _node = ServerNode(
  id: 'a',
  name: 'A',
  countryCode: 'NL',
  address: 'edge.example.com',
  protocol: ProtocolType.anytls,
  config: {'port': 443, 'password': 'pw'},
);

void main() {
  test('смена правил «по приложениям» не считается неизменным конфигом', () {
    var routing = const RoutingSnapshot();
    final composer = TunnelConfigComposer(
      routingSnapshotProvider: () => routing,
      core: TunnelCore.shoes,
    );

    composer.sync();
    final config = composer.generate(_node);
    expect(composer.isUnchanged(config), isFalse);
    composer.markApplied(config);
    expect(composer.isUnchanged(config), isTrue);

    // YAML от app-правил не зависит (их применяет ОС), но фильтры меняются:
    // live-reload обязан увидеть разницу и передать новые списки в ядро.
    routing = const RoutingSnapshot(
      userRules: [
        SplitRule(
          id: 'app',
          type: RuleType.app,
          pattern: 'com.example.app',
          action: RuleAction.direct,
        ),
      ],
    );
    composer.sync();
    expect(composer.generate(_node), config);
    expect(composer.isUnchanged(config), isFalse);

    composer.markApplied(config);
    expect(composer.isUnchanged(config), isTrue);

    composer.resetApplied();
    expect(composer.isUnchanged(config), isFalse);
  });
}
