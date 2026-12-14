import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/models/server_node.dart';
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
  test('смена правил маршрутизации меняет итоговый конфиг sing-box', () {
    var routing = const RoutingSnapshot();
    final composer = TunnelConfigComposer(
      routingSnapshotProvider: () => routing,
    );

    composer.sync();
    final config = composer.generate(_node);
    expect(composer.isUnchanged(config), isFalse);
    composer.markApplied(config);
    expect(composer.isUnchanged(config), isTrue);

    routing = const RoutingSnapshot(
      userRules: [
        SplitRule(
          id: 'dom',
          type: RuleType.domainSuffix,
          pattern: 'example.com',
          action: RuleAction.direct,
        ),
      ],
    );
    composer.sync();
    final nextConfig = composer.generate(_node);
    expect(nextConfig, isNot(config));
    expect(composer.isUnchanged(nextConfig), isFalse);

    composer.markApplied(nextConfig);
    expect(composer.isUnchanged(nextConfig), isTrue);

    composer.resetApplied();
    expect(composer.isUnchanged(nextConfig), isFalse);
  });

  test(
      'при активном RoutingSnapshot выключенный .srs из ruleSetsProvider игнорируется',
      () {
    final composer = TunnelConfigComposer(
      routingSnapshotProvider: () => const RoutingSnapshot(),
      ruleSetsProvider: () => const [
        LocalRuleSetRef(
          tag: 'disabled-pack',
          path: '/tmp/disabled.srs',
          action: RuleAction.direct,
        ),
      ],
    );

    composer.sync();
    final config = composer.generate(_node);
    expect(config, isNot(contains('disabled-pack')));
  });
}
