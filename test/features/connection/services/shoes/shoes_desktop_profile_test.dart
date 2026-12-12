import 'dart:convert';

import 'package:fetu/features/connection/models/config_generation_exception.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/models/tunnel_core.dart';
import 'package:fetu/features/connection/services/shoes/shoes_config_generator.dart';
import 'package:fetu/features/connection/services/shoes/shoes_transport_builder.dart';
import 'package:fetu/features/connection/services/tunnel_config_router.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const _exit = ServerNode(
  id: 'exit',
  name: 'Exit',
  countryCode: 'NL',
  address: 'exit.example.test',
  protocol: ProtocolType.anytls,
  config: {'port': 443, 'password': 'fixture-password'},
);

const _relay = ServerNode(
  id: 'relay',
  name: 'Relay',
  countryCode: 'NL',
  address: 'relay.example.test',
  protocol: ProtocolType.anytls,
  config: {'port': 8443, 'password': 'fixture-relay-password'},
);

const _direct = SplitRule(
  id: 'direct',
  type: RuleType.domain,
  pattern: 'direct.example.test',
  action: RuleAction.direct,
);

Map<String, dynamic> _profile({RoutingSnapshot? routing}) => jsonDecode(
      TunnelConfigRouter.generate(
        _exit,
        core: TunnelCore.shoes,
        routing: routing,
        relayNode: _relay,
      ),
    ) as Map<String, dynamic>;

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  for (final platform in [TargetPlatform.windows, TargetPlatform.linux]) {
    test('$platform sends chain, DNS and flags in the service JSON profile',
        () {
      debugDefaultTargetPlatformOverride = platform;
      final profile = _profile(
        routing: RoutingSnapshot(
          bypassDomains: const ['subscription.example.test'],
          userRules: [_direct.copyWith(enabled: false)],
          primaryDns: const DnsEndpoint(
            rawAddress: 'https://dns.example.test/dns-query',
            bootstrapIp: '192.0.2.53',
          ),
          fallbackDns: const DnsEndpoint(
            rawAddress: 'tls://backup.example.test',
            bootstrapIp: '192.0.2.54',
          ),
          ipv6Enabled: true,
          blockStun: false,
          blockStunPorts: true,
        ),
      );
      expect(profile, {
        'chain': [
          ShoesTransportBuilder.build(_relay),
          ShoesTransportBuilder.build(_exit),
        ],
        'primaryDns': {
          'url': 'https://dns.example.test/dns-query',
          'bootstrapIp': '192.0.2.53',
        },
        'backupDns': {
          'url': 'tls://backup.example.test',
          'bootstrapIp': '192.0.2.54',
        },
        'ipv6Enabled': true,
        'strictIsolation': false,
        'blockStun': false,
        'blockStunPorts': true,
      });
      expect(
        TunnelConfigRouter.appFilters(core: TunnelCore.shoes).isEmpty,
        isTrue,
      );
    });
  }

  test('desktop uses the independent default backup and omits duplicates', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final profile = _profile();
    expect(profile['primaryDns'], {
      'url': DnsEndpoint.defaultPrimary.rawAddress,
      'bootstrapIp': DnsEndpoint.defaultPrimary.bootstrapIp,
    });
    expect(profile['backupDns'], {
      'url': DnsEndpoint.defaultFallback.rawAddress,
      'bootstrapIp': DnsEndpoint.defaultFallback.bootstrapIp,
    });
    final quad9Primary = _profile(
      routing: const RoutingSnapshot(primaryDns: DnsEndpoint.defaultFallback),
    );
    expect(quad9Primary['backupDns'], profile['primaryDns']);
    final strict = _profile(
      routing: const RoutingSnapshot(
        strictIsolation: true,
        primaryDns: DnsEndpoint.defaultPrimary,
        fallbackDns: DnsEndpoint.defaultPrimary,
      ),
    );
    expect(strict['strictIsolation'], isTrue);
    expect(strict.containsKey('backupDns'), isFalse);
  });

  test('desktop rejects unsupported and malformed DNS settings', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    for (final address in [
      'h3://dns.example.test/dns-query',
      'quic://dns.example.test',
      '192.0.2.53',
      'tls://',
      'tls://dns.example.test/dns-query',
      'https://dns.example.test/dns-query#fragment',
      'https://dns.example.test/dns-query',
      'tls://dns.example.test',
    ]) {
      final endpoint = DnsEndpoint(rawAddress: address);
      expect(
        () => _profile(routing: RoutingSnapshot(primaryDns: endpoint)),
        throwsA(isA<DnsConfigGenerationException>()),
        reason: address,
      );
      expect(
        () => _profile(routing: RoutingSnapshot(fallbackDns: endpoint)),
        throwsA(isA<DnsConfigGenerationException>()),
        reason: address,
      );
    }
  });

  test('desktop rejects routing the service cannot apply', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    const localSet =
        LocalRuleSetRef(tag: 'blocked', path: '/rules/blocked.srs');
    for (final routing in const [
      RoutingSnapshot(mode: RoutingMode.selective),
      RoutingSnapshot(mode: RoutingMode.smart),
      RoutingSnapshot(userRules: [_direct]),
      RoutingSnapshot(packRules: [_direct]),
      RoutingSnapshot(captiveBypassDomains: ['login.example.test']),
      RoutingSnapshot(ruleSets: [localSet]),
    ]) {
      expect(
        () => _profile(routing: routing),
        throwsA(isA<ConfigGenerationException>()),
      );
    }
    expect(
      () => TunnelConfigRouter.generate(
        _exit,
        core: TunnelCore.shoes,
        splitRules: [
          _direct.copyWith(type: RuleType.app, pattern: 'example.app'),
        ],
      ),
      throwsA(isA<ConfigGenerationException>()),
    );
    expect(
      () => TunnelConfigRouter.generate(
        _exit,
        core: TunnelCore.shoes,
        ruleSets: const [localSet],
      ),
      throwsA(isA<ConfigGenerationException>()),
    );
  });

  test('Android still receives the original YAML and Android app filters', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final routing = RoutingSnapshot(
      userRules: [
        _direct.copyWith(type: RuleType.app, pattern: 'com.example.test'),
      ],
    );
    final yaml = TunnelConfigRouter.generate(
      _exit,
      core: TunnelCore.shoes,
      routing: routing,
      relayNode: _relay,
      tunMtu: 1400,
    );
    expect(
      yaml,
      ShoesConfigGenerator.generate(
        _exit,
        routing: routing,
        relayNode: _relay,
        tunMtu: 1400,
      ),
    );
    expect(yaml, startsWith('- device_fd: __FETU_DEVICE_FD__'));
    expect(yaml, contains('mtu: 1400'));
    expect(
      TunnelConfigRouter.appFilters(core: TunnelCore.shoes, routing: routing)
          .excludePackages,
      ['com.example.test'],
    );
  });
}
