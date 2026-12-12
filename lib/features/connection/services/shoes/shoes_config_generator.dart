/// Генератор конфигурации shoes для поддерживаемых протоколов.
///
/// Android получает YAML для нативной библиотеки, desktop — JSON для службы.
/// Оба формата передают настройки ядра строкой через память.
///
/// Неподдерживаемые ядром протоколы (AmneziaWG, Mieru, WireGuard) и
/// транспорты отбрасываются [ConfigGenerationException] — тот же тип, что у
/// sing-box, поэтому failover и `canGenerate` работают без изменений.
library;

import 'dart:convert';
import 'dart:io' show InternetAddress, InternetAddressType;

import '../../../settings/models/dns_settings.dart';
import '../../../split_tunnel/models/routing_mode.dart';
import '../../../split_tunnel/models/routing_snapshot.dart';
import '../../../split_tunnel/models/split_rule.dart';
import '../../models/config_generation_exception.dart';
import '../../models/local_rule_set_ref.dart';
import '../../models/server_node.dart';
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
    _validateChain(node, relayNode);
    final dns = ShoesRoutingBuilder.buildDns(routing: routing);
    final chain = _buildChain(node, relayNode);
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

  /// Генерирует профиль shoes для системной службы Windows и Linux.
  static String generateDesktop(
    ServerNode node, {
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
    RoutingSnapshot? routing,
    ServerNode? relayNode,
  }) {
    _validateChain(node, relayNode);
    _validateDesktopRouting(routing, splitRules, ruleSets);
    final primary = routing?.primaryDns ?? DnsEndpoint.defaultPrimary;
    final backup = routing?.fallbackDns ??
        (primary.rawAddress == DnsEndpoint.defaultFallback.rawAddress
            ? DnsEndpoint.defaultPrimary
            : DnsEndpoint.defaultFallback);
    final ipv6 = routing?.ipv6Enabled ?? false;
    return jsonEncode({
      'chain': _buildChain(node, relayNode),
      'primaryDns': _desktopDns(primary, ipv6),
      if (backup.rawAddress != primary.rawAddress)
        'backupDns': _desktopDns(backup, ipv6),
      'ipv6Enabled': ipv6,
      'strictIsolation': routing?.strictIsolation ?? false,
      'blockStun': routing?.blockStun ?? true,
      'blockStunPorts': routing?.blockStunPorts ?? false,
    });
  }

  static void _validateChain(ServerNode node, ServerNode? relayNode) {
    if (relayNode != null &&
        (node.protocol == ProtocolType.hysteria2 ||
            node.protocol == ProtocolType.tuic)) {
      throw ConfigGenerationException(
        'Shoes supports ${node.protocol.name} only as the first hop',
        protocol: node.protocol,
        failure: ConfigGenerationFailure.unsupportedProtocol,
      );
    }
  }

  static List<Map<String, dynamic>> _buildChain(
    ServerNode node,
    ServerNode? relayNode,
  ) =>
      [
        if (relayNode != null) ShoesTransportBuilder.build(relayNode),
        ShoesTransportBuilder.build(node),
      ];

  static void _validateDesktopRouting(
    RoutingSnapshot? routing,
    List<SplitRule> splitRules,
    List<LocalRuleSetRef> ruleSets,
  ) {
    if (routing != null && routing.mode != RoutingMode.global) {
      throw const ConfigGenerationException(
        'Shoes on desktop requires global routing.',
        failure: ConfigGenerationFailure.unsupportedRouting,
      );
    }
    if (splitRules.any((rule) => rule.enabled) ||
        (routing?.effectiveInlineRules.isNotEmpty ?? false)) {
      throw const ConfigGenerationException(
        'Shoes on desktop does not support split-tunnel rules.',
        failure: ConfigGenerationFailure.unsupportedRouting,
      );
    }
    if (ruleSets.isNotEmpty || (routing?.ruleSets.isNotEmpty ?? false)) {
      throw const ConfigGenerationException(
        'Shoes on desktop does not support active .srs rule sets.',
        failure: ConfigGenerationFailure.unsupportedRouting,
      );
    }
    if (routing?.captiveBypassDomains.isNotEmpty ?? false) {
      throw const ConfigGenerationException(
        'Shoes on desktop does not support captive portal bypass.',
        failure: ConfigGenerationFailure.unsupportedRouting,
      );
    }
  }

  static Map<String, String> _desktopDns(DnsEndpoint endpoint, bool ipv6) {
    final parsed = DnsEndpoint.tryParse(
      endpoint.rawAddress,
      bootstrapIp: endpoint.bootstrapIp,
    );
    final uri = parsed == null ? null : Uri.tryParse(parsed.rawAddress);
    final dialHost = parsed?.bootstrapIp ?? uri?.host;
    final dialIp = dialHost == null ? null : InternetAddress.tryParse(dialHost);
    if (parsed == null ||
        uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'tls') ||
        uri.authority.contains('@') ||
        uri.hasFragment ||
        (uri.scheme == 'tls' &&
            (uri.hasQuery || (uri.path.isNotEmpty && uri.path != '/'))) ||
        (endpoint.bootstrapIp != null && parsed.bootstrapIp == null) ||
        dialIp == null ||
        (!ipv6 && dialIp.type == InternetAddressType.IPv6)) {
      throw const DnsConfigGenerationException(
        'Shoes DNS on desktop requires https:// or tls:// and an IP address '
        'reachable with the selected IPv6 settings.',
      );
    }
    return {
      'url': parsed.rawAddress,
      if (parsed.bootstrapIp case final ip?) 'bootstrapIp': ip,
    };
  }
}
