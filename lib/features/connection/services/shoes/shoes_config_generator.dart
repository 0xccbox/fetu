/// Генератор конфигурации shoes (YAML) для поддерживаемых протоколов.
///
/// Конфиг — список записей shoes: DNS-резолверы, TUN-запись и клиентская
/// группа (цепочка узлов). Передаётся в ядро строкой через память
/// (`load_config_str`) — инвариант №5 выполняется автоматически.
///
/// Неподдерживаемые ядром протоколы (AmneziaWG, Mieru, WireGuard) и
/// транспорты отбрасываются [ConfigGenerationException] — тот же тип, что у
/// sing-box, поэтому failover и `canGenerate` работают без изменений.
library;

import '../../../split_tunnel/models/routing_snapshot.dart';
import '../../../split_tunnel/models/split_rule.dart';
import '../../models/local_rule_set_ref.dart';
import '../../models/server_node.dart';
import '../singbox_config_generator.dart';
import 'shoes_routing_builder.dart';
import 'shoes_transport_builder.dart';
import 'shoes_yaml.dart';

/// Генератор YAML-конфигурации shoes.
abstract final class ShoesConfigGenerator {
  /// Токен в YAML, который нативный слой заменяет на fd TUN-устройства.
  static String get deviceFdToken => ShoesNames.deviceFdToken;

  /// Проверяет, может ли генератор построить конфиг для узла [node].
  static bool canGenerate(
    ServerNode node, {
    ServerNode? relayNode,
  }) {
    try {
      generate(node, relayNode: relayNode);
      return true;
    } on ConfigGenerationException {
      return false;
    }
  }

  /// Генерирует YAML-конфигурацию shoes для [node].
  ///
  /// [relayNode] — входной узел каскада (первое звено цепочки).
  /// [tunMtu] — MTU TUN; по умолчанию shoes для Android — 9000.
  ///
  /// Бросает [ConfigGenerationException], если ядро не умеет такой узел.
  static String generate(
    ServerNode node, {
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
    RoutingSnapshot? routing,
    ServerNode? relayNode,
    int? tunMtu,
  }) {
    if (relayNode != null &&
        (node.protocol == ProtocolType.hysteria2 ||
            node.protocol == ProtocolType.tuic)) {
      throw ConfigGenerationException(
        'Shoes supports ${node.protocol.name} only as the first hop',
        protocol: node.protocol,
      );
    }
    final dns = ShoesRoutingBuilder.buildDns(routing: routing);
    final chain = <Map<String, dynamic>>[
      if (relayNode != null) ShoesTransportBuilder.build(relayNode),
      ShoesTransportBuilder.build(node),
    ];
    final config = <Map<String, dynamic>>[
      ShoesRoutingBuilder.buildTun(
        dns: dns.config,
        tunMtu: tunMtu,
        routing: routing,
        splitRules: splitRules,
        ruleSets: ruleSets,
      ),
      {
        'client_group': ShoesNames.tunnelGroup,
        'client_chains': [
          {
            'chain': chain,
          },
        ],
      },
      if (dns.bootstrapGroup case final bootstrap?) bootstrap,
    ];
    return ShoesYaml.encode(config);
  }
}
