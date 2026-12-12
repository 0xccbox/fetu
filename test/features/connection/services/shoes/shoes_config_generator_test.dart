import 'package:fetu/features/connection/models/config_generation_exception.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/models/tunnel_core.dart';
import 'package:fetu/features/connection/services/shoes/shoes_config_generator.dart';
import 'package:fetu/features/connection/services/tunnel_config_router.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:flutter_test/flutter_test.dart';

/// Сгенерированные конфиги сверены настоящим `shoes check` v0.3.8
/// (все варианты ниже — «Configuration valid»).

const _uuid = '11111111-1111-4111-8111-111111111111';

ServerNode _node(
  String id,
  ProtocolType p,
  String host,
  Map<String, dynamic> c,
) =>
    ServerNode(
      id: id,
      name: id,
      countryCode: 'NL',
      address: host,
      protocol: p,
      config: c,
    );

/// Часть YAML после клиентской группы — цепочка узлов без TUN/DNS.
String _chain(String yaml) =>
    yaml.substring(yaml.indexOf('- client_group: tunnel'));

void main() {
  group('ShoesConfigGenerator snapshots', () {
    test('Hysteria2: salamander, hopping, SNI in quic_settings', () {
      final yaml = ShoesConfigGenerator.generate(
        _node('h', ProtocolType.hysteria2, 'hy2.example.com', {
          'port': 443,
          'password': 'pw',
          'tls_sni': 'hy2.example.com',
          'obfs': {'type': 'salamander', 'password': 'obfs'},
          'server_ports': '443,20000-30000',
          'hop_interval': 30,
        }),
        tunMtu: 1360,
      );
      expect(
        yaml,
        '- device_fd: __FETU_DEVICE_FD__\n'
        '  mtu: 1360\n'
        '  tcp_enabled: true\n'
        '  udp_enabled: true\n'
        '  icmp_enabled: true\n'
        '  dns_hijack: true\n'
        '  dns:\n'
        '    servers:\n'
        '      - url: "https://1.1.1.1/dns-query"\n'
        '        server_name: cloudflare-dns.com\n'
        '        client_chain:\n'
        '          - tunnel\n'
        '        ip_strategy: ipv4_only\n'
        '        timeout_secs: 5\n'
        '      - url: "https://9.9.9.9/dns-query"\n'
        '        server_name: dns.quad9.net\n'
        '        client_chain:\n'
        '          - tunnel\n'
        '        ip_strategy: ipv4_only\n'
        '        timeout_secs: 5\n'
        '  rules:\n'
        '    - conditions:\n'
        '        all:\n'
        '          - network: udp\n'
        '          - protocol:\n'
        '              - stun\n'
        '              - dtls\n'
        '      action: block\n'
        '    - conditions:\n'
        '        ip_cidr:\n'
        '          - 224.0.0.0/4\n'
        '          - "ff00::/8"\n'
        '      action: block\n'
        '    - conditions:\n'
        '        ip_cidr:\n'
        '          - "::/0"\n'
        '      action: block\n'
        '    - conditions:\n'
        '        any_destination: true\n'
        '      action: allow\n'
        '      client_chain:\n'
        '        - tunnel\n'
        '- client_group: tunnel\n'
        '  client_chains:\n'
        '    - chain:\n'
        '        - address: "hy2.example.com:443"\n'
        '          quic_settings:\n'
        '            sni_hostname: hy2.example.com\n'
        '          protocol:\n'
        '            type: hysteria2\n'
        '            password: pw\n'
        '            obfs:\n'
        '              type: salamander\n'
        '              password: obfs\n'
        '            hopping:\n'
        '              ports: "443,20000-30000"\n'
        '              interval_secs: 30\n'
        '            udp_enabled: true\n',
      );
    });

    test('Reality + Vision: vision is on the Reality wrapper, not VLESS', () {
      final chain = _chain(
        ShoesConfigGenerator.generate(
          _node('r', ProtocolType.vlessReality, '1.2.3.4', {
            'port': 443,
            'uuid': _uuid,
            'flow': 'xtls-rprx-vision',
            'tls_sni': 'www.microsoft.com',
            'utls_fingerprint': 'chrome',
            'tls_fragment': true,
            'reality': {
              'public_key': 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
              'short_id': 'abcd',
            },
          }),
        ),
      );
      expect(
        chain,
        '- client_group: tunnel\n'
        '  client_chains:\n'
        '    - chain:\n'
        '        - address: "1.2.3.4:443"\n'
        '          protocol:\n'
        '            type: reality\n'
        '            public_key: AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\n'
        '            short_id: abcd\n'
        '            sni_hostname: www.microsoft.com\n'
        '            vision: true\n'
        '            protocol:\n'
        '              type: vless\n'
        '              user_id: $_uuid\n'
        '              udp_enabled: true\n',
      );
    });

    test('VLESS over TLS + XHTTP (packet-up, h2)', () {
      final chain = _chain(
        ShoesConfigGenerator.generate(
          _node('x', ProtocolType.vless, 'cdn.example.com', {
            'port': 8443,
            'uuid': _uuid,
            'transport': 'xhttp',
            'path': '/tunnel',
            'host': 'cdn.example.com',
          }),
        ),
      );
      expect(
        chain,
        '- client_group: tunnel\n'
        '  client_chains:\n'
        '    - chain:\n'
        '        - address: "cdn.example.com:8443"\n'
        '          protocol:\n'
        '            type: tls\n'
        '            sni_hostname: cdn.example.com\n'
        '            protocol:\n'
        '              type: xhttp\n'
        '              path: "/tunnel"\n'
        '              host: cdn.example.com\n'
        '              mode: packet-up\n'
        '              http_version: h2\n'
        '              protocol:\n'
        '                type: vless\n'
        '                user_id: $_uuid\n'
        '                udp_enabled: true\n',
      );
    });

    test('VLESS over TLS + WebSocket', () {
      final chain = _chain(
        ShoesConfigGenerator.generate(
          _node('w', ProtocolType.vless, 'ws.example.com', {
            'port': 443,
            'uuid': _uuid,
            'transport': 'ws',
            'path': '/ws',
            'tls_insecure': true,
            'alpn': ['http/1.1'],
          }),
        ),
      );
      expect(
        chain,
        '- client_group: tunnel\n'
        '  client_chains:\n'
        '    - chain:\n'
        '        - address: "ws.example.com:443"\n'
        '          protocol:\n'
        '            type: tls\n'
        '            sni_hostname: ws.example.com\n'
        '            verify: false\n'
        '            alpn_protocols:\n'
        '              - http/1.1\n'
        '            protocol:\n'
        '              type: ws\n'
        '              matching_path: "/ws"\n'
        '              protocol:\n'
        '                type: vless\n'
        '                user_id: $_uuid\n'
        '                udp_enabled: true\n',
      );
    });

    test('AnyTLS over TLS with idle session options', () {
      final chain = _chain(
        ShoesConfigGenerator.generate(
          _node('a', ProtocolType.anytls, 'edge.example.com', {
            'port': 443,
            'password': 'pw',
            'tls_sni': 'edge.example.com',
            'idle_session_check_interval': 30,
            'idle_session_timeout': 60,
            'min_idle_session': 2,
          }),
        ),
      );
      expect(
        chain,
        '- client_group: tunnel\n'
        '  client_chains:\n'
        '    - chain:\n'
        '        - address: "edge.example.com:443"\n'
        '          protocol:\n'
        '            type: tls\n'
        '            sni_hostname: edge.example.com\n'
        '            protocol:\n'
        '              type: anytls\n'
        '              password: pw\n'
        '              udp_enabled: true\n'
        '              idle_session_check_interval_secs: 30\n'
        '              idle_session_timeout_secs: 60\n'
        '              min_idle_session: 2\n',
      );
    });

    test('TUIC v5 over QUIC with ALPN', () {
      final chain = _chain(
        ShoesConfigGenerator.generate(
          _node('t', ProtocolType.tuic, 'tuic.example.com', {
            'port': 443,
            'uuid': _uuid,
            'password': 'pw',
            'udp_relay_mode': 'quic',
            'alpn': ['h3'],
          }),
        ),
      );
      expect(
        chain,
        '- client_group: tunnel\n'
        '  client_chains:\n'
        '    - chain:\n'
        '        - address: "tuic.example.com:443"\n'
        '          quic_settings:\n'
        '            sni_hostname: tuic.example.com\n'
        '            alpn_protocols:\n'
        '              - h3\n'
        '          protocol:\n'
        '            type: tuic\n'
        '            uuid: $_uuid\n'
        '            password: pw\n'
        '            udp_relay_mode: quic\n'
        '            udp_enabled: true\n',
      );
    });

    test('Shadowsocks 2022 and NaiveProxy over TLS', () {
      final ss = _chain(
        ShoesConfigGenerator.generate(
          _node('s', ProtocolType.shadowsocks, 'ss.example.com', {
            'server_port': 8388,
            'method': '2022-blake3-aes-128-gcm',
            'password': 'EREREREREREREREREREREQ==:MzMzMzMzMzMzMzMzMzMzMw==',
          }),
        ),
      );
      expect(
        ss,
        '- client_group: tunnel\n'
        '  client_chains:\n'
        '    - chain:\n'
        '        - address: "ss.example.com:8388"\n'
        '          protocol:\n'
        '            type: shadowsocks\n'
        '            cipher: 2022-blake3-aes-128-gcm\n'
        '            password: "EREREREREREREREREREREQ==:MzMzMzMzMzMzMzMzMzMzMw=="\n'
        '            udp_enabled: true\n',
      );
      final naive = _chain(
        ShoesConfigGenerator.generate(
          _node('n', ProtocolType.naive, 'naive.example.com', {
            'port': 443,
            'username': 'user',
            'password': 'pass',
          }),
        ),
      );
      expect(naive, contains('type: naiveproxy\n'));
      expect(naive, contains('username: user\n'));
      expect(naive, contains('padding: true\n'));
    });

    test('cascade: relay hop first, exit hop second', () {
      final chain = _chain(
        ShoesConfigGenerator.generate(
          _node('exit', ProtocolType.anytls, 'exit.example.com', {
            'port': 443,
            'password': 'pw',
          }),
          relayNode: _node('relay', ProtocolType.tuic, 'relay.example.com', {
            'port': 443,
            'uuid': _uuid,
            'password': 'rpw',
          }),
        ),
      );
      expect(chain, contains('- address: "relay.example.com:443"'));
      expect(
        chain.indexOf('relay.example.com'),
        lessThan(chain.indexOf('exit.example.com')),
      );
      expect(chain, contains('type: tuic\n'));
      expect(chain, contains('type: anytls\n'));
    });

    test('ShadowTLS v3 wraps Shadowsocks', () {
      final chain = _chain(
        ShoesConfigGenerator.generate(
          _node('st', ProtocolType.shadowTls, 'st.example.com', {
            'port': 443,
            'method': 'aes-256-gcm',
            'password': 'spw',
            'shadowtls_password': 'tls',
            'shadowtls_version': 3,
          }),
        ),
      );
      expect(chain, contains('type: shadowtls\n'));
      expect(chain, contains('password: tls\n'));
      expect(chain, contains('type: shadowsocks\n'));
      expect(chain, contains('cipher: aes-256-gcm\n'));
    });
  });

  group('ShoesConfigGenerator routing', () {
    const node = ServerNode(
      id: 'a',
      name: 'A',
      countryCode: 'NL',
      address: 'edge.example.com',
      protocol: ProtocolType.anytls,
      config: {'port': 443, 'password': 'pw'},
    );
    const rules = [
      SplitRule(
        id: '1',
        type: RuleType.domainSuffix,
        pattern: 'vk.com',
        action: RuleAction.direct,
      ),
      SplitRule(
        id: '2',
        type: RuleType.domain,
        pattern: 'ads.example.com',
        action: RuleAction.block,
      ),
      SplitRule(
        id: '3',
        type: RuleType.ipCidr,
        pattern: '10.5.0.0/16, 10.6.0.0/16',
        action: RuleAction.proxy,
      ),
      SplitRule(
        id: '4',
        type: RuleType.app,
        pattern: 'com.example.app',
        action: RuleAction.direct,
        enabled: false,
      ),
      SplitRule(
        id: '5',
        type: RuleType.geoip,
        pattern: 'ru,cn',
        action: RuleAction.direct,
      ),
      SplitRule(
        id: '6',
        type: RuleType.geoip,
        pattern: 'private',
        action: RuleAction.block,
      ),
      SplitRule(
        id: '7',
        type: RuleType.domainRegex,
        pattern: r'^ads\d*\.',
        action: RuleAction.block,
      ),
    ];
    const srs = [
      LocalRuleSetRef(
        tag: 'geoip-ru',
        path: '/cache/geoip-ru.srs',
        action: RuleAction.direct,
      ),
      LocalRuleSetRef(
        tag: 'block-ads',
        path: '/cache/ads.srs',
        action: RuleAction.block,
      ),
    ];

    test('global mode: user rules, .srs with absolute path, default → tunnel',
        () {
      final yaml = ShoesConfigGenerator.generate(
        node,
        routing: const RoutingSnapshot(userRules: rules, ruleSets: srs),
      );
      expect(
        yaml,
        contains(
          'domain_suffix:\n          - vk.com\n      action: allow\n      client_chain:\n        - direct',
        ),
      );
      expect(
        yaml,
        contains(
          'domain:\n          - ads.example.com\n      action: block',
        ),
      );
      expect(
        yaml,
        contains(
          'ip_cidr:\n          - 10.5.0.0/16\n          - 10.6.0.0/16\n      action: allow\n      client_chain:\n        - tunnel',
        ),
      );
      expect(
        yaml,
        contains(
          'domain_regex:\n          - "^ads\\\\d*\\\\."\n      action: block',
        ),
      );
      // Disabled app rules do not change routing.
      expect(yaml, isNot(contains('com.example.app')));
      // legacy GeoIP country codes are not supported by shoes → skipped
      expect(yaml, isNot(contains('- ru\n')));
      // .srs: absolute path, first-match order preserved
      expect(
        yaml,
        contains(
          'path: "/cache/geoip-ru.srs"\n      action: allow\n      client_chain:\n        - direct',
        ),
      );
      expect(yaml, contains('path: "/cache/ads.srs"\n      action: block'));
      expect(
        yaml.lastIndexOf(
          'any_destination: true\n      action: allow\n      client_chain:\n        - tunnel',
        ),
        greaterThan(yaml.indexOf('client_chain:')),
      );
    });

    test('app rules move to Android package filters, block is rejected', () {
      const appDirect = SplitRule(
        id: 'app-1',
        type: RuleType.app,
        pattern: 'com.example.app',
        action: RuleAction.direct,
      );
      const appProxy = SplitRule(
        id: 'app-2',
        type: RuleType.app,
        pattern: 'org.example.two, org.example.three',
        action: RuleAction.proxy,
      );
      // YAML больше не содержит правил приложений — их применяет ОС
      // (VpnService.Builder), поэтому генерация проходит без исключения.
      expect(
        () =>
            ShoesConfigGenerator.generate(node, splitRules: const [appDirect]),
        returnsNormally,
      );
      // global: direct-приложения исключаются из TUN, proxy — по умолчанию.
      final global = TunnelConfigRouter.appFilters(
        core: TunnelCore.shoes,
        splitRules: const [appDirect, appProxy],
      );
      expect(global.excludePackages, ['com.example.app']);
      expect(global.includePackages, isEmpty);
      // selective: proxy-приложения — единственные внутри TUN, direct — по умолчанию.
      final selective = TunnelConfigRouter.appFilters(
        core: TunnelCore.shoes,
        routing: const RoutingSnapshot(mode: RoutingMode.selective),
        splitRules: const [appDirect, appProxy],
      );
      expect(
        selective.includePackages,
        containsAll(['org.example.two', 'org.example.three']),
      );
      expect(selective.excludePackages, isEmpty);
      // Блокировку одного приложения ОС не выражает — честный отказ.
      expect(
        () => TunnelConfigRouter.appFilters(
          core: TunnelCore.shoes,
          splitRules: const [
            SplitRule(
              id: 'app-3',
              type: RuleType.app,
              pattern: 'com.example.blocked',
              action: RuleAction.block,
            ),
          ],
        ),
        throwsA(isA<ConfigGenerationException>()),
      );
      // Мусорные шаблоны не превращаются в пакеты.
      final junk = TunnelConfigRouter.appFilters(
        core: TunnelCore.shoes,
        splitRules: const [
          SplitRule(
            id: 'app-4',
            type: RuleType.app,
            pattern: 'not a package',
            action: RuleAction.direct,
          ),
        ],
      );
      expect(junk, isEmpty);
      // Строгая изоляция: дополнительные app-правила игнорируются
      // (изоляция важнее исключения приложения из TUN), личные — активны.
      expect(
        TunnelConfigRouter.appFilters(
          core: TunnelCore.shoes,
          routing: const RoutingSnapshot(strictIsolation: true),
          splitRules: const [appDirect],
        ),
        isEmpty,
      );
      expect(
        TunnelConfigRouter.appFilters(
          core: TunnelCore.shoes,
          routing: const RoutingSnapshot(
            strictIsolation: true,
            userRules: [appDirect],
          ),
        ).excludePackages,
        ['com.example.app'],
      );
      // У sing-box правила приложений применяет ядро — фильтры не нужны.
      expect(
        TunnelConfigRouter.appFilters(
          core: TunnelCore.singBox,
          splitRules: const [appDirect],
        ),
        isEmpty,
      );
    });

    test(
        'strict isolation: IPv6 blocked only when IPv6 is off, private nets blocked',
        () {
      final yaml = ShoesConfigGenerator.generate(
        node,
        routing:
            const RoutingSnapshot(strictIsolation: true, blockStunPorts: true),
      );
      expect(
        yaml,
        contains('ip_cidr:\n          - "::/0"\n      action: block'),
      );
      expect(
        yaml,
        contains(
          'destination_port:\n              - 3478\n              - 5349',
        ),
      );
      expect(
        yaml,
        contains('destination_port_range:\n              - "19302:19305"'),
      );
      expect(
        yaml,
        contains(
          'ip_cidr:\n          - 10.0.0.0/8\n          - 172.16.0.0/12',
        ),
      );
      // block rule for private nets (not direct)
      expect(yaml, contains('- "fc00::/7"\n      action: block'));
      final withIpv6 = ShoesConfigGenerator.generate(
        node,
        routing:
            const RoutingSnapshot(strictIsolation: true, ipv6Enabled: true),
      );
      expect(withIpv6, isNot(contains('- "::/0"')));
      expect(withIpv6, contains('ip_strategy: ipv4_then_ipv6'));
    });

    test(
        'smart mode: local network goes direct, selective mode: default direct',
        () {
      final smart = ShoesConfigGenerator.generate(
        node,
        routing: const RoutingSnapshot(
          mode: RoutingMode.smart,
          bypassLocalNetwork: true,
        ),
      );
      expect(
        smart,
        contains(
          '- "fc00::/7"\n      action: allow\n      client_chain:\n        - direct',
        ),
      );
      expect(
        smart,
        contains(
          'any_destination: true\n      action: allow\n      client_chain:\n        - tunnel\n- client_group',
        ),
      );
      final selective = ShoesConfigGenerator.generate(
        node,
        routing: const RoutingSnapshot(
          mode: RoutingMode.selective,
          bypassDomains: ['provider.example.com'],
        ),
      );
      expect(
        selective,
        contains(
          'domain_suffix:\n          - provider.example.com\n      action: allow\n      client_chain:\n        - direct',
        ),
      );
      expect(
        selective,
        contains(
          'any_destination: true\n      action: allow\n      client_chain:\n        - direct\n- client_group',
        ),
      );
    });

    test('DNS: encrypted only, through tunnel, user resolver wins', () {
      final yaml = ShoesConfigGenerator.generate(
        node,
        routing: const RoutingSnapshot(
          primaryDns: DnsEndpoint(
            rawAddress: 'https://dns.quad9.net/dns-query',
            bootstrapIp: '9.9.9.9',
          ),
        ),
      );
      expect(
        yaml,
        contains(
          'url: "https://9.9.9.9/dns-query"\n        server_name: dns.quad9.net\n        client_chain:\n          - tunnel',
        ),
      );
      // Cloudflare becomes the fallback when Quad9 is primary (as in sing-box).
      expect('url:'.allMatches(yaml).length, 2);
    });

    test('DNS: h3 is accepted with its path, like https', () {
      final yaml = ShoesConfigGenerator.generate(
        node,
        routing: const RoutingSnapshot(
          primaryDns: DnsEndpoint(
            rawAddress: 'h3://dns.example.org/custom-query',
            bootstrapIp: '192.0.2.53',
          ),
        ),
      );
      expect(
        yaml,
        contains('url: "h3://192.0.2.53/custom-query"'),
      );
      expect(yaml, contains('server_name: dns.example.org'));
    });

    test('DNS: unsupported schemes are rejected, not silently substituted', () {
      for (final scheme in ['udp', 'tcp', 'quic']) {
        expect(
          () => ShoesConfigGenerator.generate(
            node,
            routing: RoutingSnapshot(
              primaryDns: DnsEndpoint(rawAddress: '$scheme://192.0.2.53'),
            ),
          ),
          throwsA(isA<DnsConfigGenerationException>()),
          reason: scheme,
        );
      }
      // Голый IP — это udp, ядро shoes его не принимает.
      expect(
        () => ShoesConfigGenerator.generate(
          node,
          routing: const RoutingSnapshot(
            primaryDns: DnsEndpoint(rawAddress: '192.0.2.53'),
          ),
        ),
        throwsA(isA<DnsConfigGenerationException>()),
      );
      // Неподдерживаемый резерв тоже отклоняется, а не подменяется.
      expect(
        () => ShoesConfigGenerator.generate(
          node,
          routing: const RoutingSnapshot(
            fallbackDns: DnsEndpoint(rawAddress: 'udp://192.0.2.54'),
          ),
        ),
        throwsA(isA<DnsConfigGenerationException>()),
      );
    });

    test('DNS: IPv6 literals preserve brackets, path, port and SNI', () {
      final yaml = ShoesConfigGenerator.generate(
        node,
        routing: const RoutingSnapshot(
          ipv6Enabled: true,
          primaryDns: DnsEndpoint(
            rawAddress: 'https://dns.example.org:8443/custom-query',
            bootstrapIp: '2001:db8::53',
          ),
          fallbackDns: DnsEndpoint(rawAddress: 'tls://[2001:db8::54]:8853'),
        ),
      );
      expect(yaml, contains('url: "https://[2001:db8::53]:8443/custom-query"'));
      expect(yaml, contains('server_name: dns.example.org'));
      expect(yaml, contains('url: "tls://[2001:db8::54]:8853/"'));
      expect(yaml, isNot(contains('bootstrap_url:')));
    });

    test('DNS: a hostname without a bootstrap IP resolves inside the tunnel',
        () {
      final yaml = ShoesConfigGenerator.generate(
        node,
        routing: const RoutingSnapshot(
          primaryDns: DnsEndpoint(
            rawAddress: 'https://dns.example.org/custom-query',
          ),
        ),
      );
      expect(
        yaml,
        contains(
          'url: "https://dns.example.org/custom-query"\n'
          '        bootstrap_url: tunnel-dns-bootstrap\n'
          '        client_chain:\n'
          '          - tunnel',
        ),
      );
      expect(
        yaml,
        contains(
          '- dns_group: tunnel-dns-bootstrap\n'
          '  dns_servers:\n'
          '    - url: "https://1.1.1.1/dns-query"\n'
          '      server_name: cloudflare-dns.com\n'
          '      client_chain:\n'
          '        - tunnel',
        ),
      );
    });
  });

  group('ShoesConfigGenerator negative', () {
    test('Hysteria2 and TUIC are rejected as a second hop', () {
      final relay = _node('relay', ProtocolType.anytls, 'relay.example.org', {
        'port': 443,
        'password': 'fixture',
      });
      for (final protocol in [ProtocolType.hysteria2, ProtocolType.tuic]) {
        final exit = _node('exit', protocol, 'exit.example.org', {
          'port': 443,
          'password': 'fixture',
          'uuid': _uuid,
        });
        expect(ShoesConfigGenerator.canGenerate(exit), isTrue);
        expect(
          ShoesConfigGenerator.canGenerate(exit, relayNode: relay),
          isFalse,
        );
        expect(
          () => ShoesConfigGenerator.generate(exit, relayNode: relay),
          throwsA(isA<ConfigGenerationException>()),
        );
      }
    });
    test('AmneziaWG, Mieru, WireGuard are rejected', () {
      for (final protocol in [
        ProtocolType.amneziaWg,
        ProtocolType.mieru,
        ProtocolType.wireguard,
      ]) {
        final node = _node('n', protocol, 'x.example.com', {'port': 51820});
        expect(
          () => ShoesConfigGenerator.generate(node),
          throwsA(isA<ConfigGenerationException>()),
          reason: protocol.name,
        );
        expect(ShoesConfigGenerator.canGenerate(node), isFalse);
      }
    });

    test('unsupported transports (grpc, http) are rejected', () {
      final node = _node('g', ProtocolType.vless, 'x.example.com', {
        'port': 443,
        'uuid': _uuid,
        'transport': 'grpc',
        'service_name': 'svc',
      });
      expect(
        () => ShoesConfigGenerator.generate(node),
        throwsA(isA<ConfigGenerationException>()),
      );
    });

    test('missing required fields are rejected', () {
      expect(
        () => ShoesConfigGenerator.generate(
          _node('h', ProtocolType.hysteria2, 'h.example.com', {'port': 443}),
        ),
        throwsA(isA<ConfigGenerationException>()),
      );
      expect(
        () => ShoesConfigGenerator.generate(
          _node(
            'a',
            ProtocolType.anytls,
            'a.example.com',
            {'port': 443, 'password': 'pw'},
          ),
        ),
        returnsNormally,
      );
      expect(
        () => ShoesConfigGenerator.generate(
          _node('v', ProtocolType.vless, 'v.example.com', {'port': 443}),
        ),
        throwsA(isA<ConfigGenerationException>()),
      );
      expect(
        () => ShoesConfigGenerator.generate(
          _node('r', ProtocolType.vlessReality, 'r.example.com', {
            'port': 443,
            'uuid': _uuid,
            'reality': {'short_id': 'ab'},
          }),
        ),
        throwsA(isA<ConfigGenerationException>()),
      );
    });

    test('ShadowTLS v1/v2 are rejected', () {
      final node = _node('s', ProtocolType.shadowTls, 's.example.com', {
        'port': 443,
        'method': 'aes-256-gcm',
        'password': 'p',
        'shadowtls_password': 'tls',
        'shadowtls_version': 2,
      });
      expect(
        () => ShoesConfigGenerator.generate(node),
        throwsA(isA<ConfigGenerationException>()),
      );
    });
  });

  group('TunnelConfigRouter routes shoes', () {
    test('shoes core emits YAML, sing-box core emits JSON', () {
      const node = ServerNode(
        id: 'a',
        name: 'A',
        countryCode: 'NL',
        address: 'edge.example.com',
        protocol: ProtocolType.anytls,
        config: {'port': 443, 'password': 'pw'},
      );
      expect(
        TunnelConfigRouter.generate(node, core: TunnelCore.shoes),
        startsWith('- device_fd: '),
      );
      expect(
        TunnelConfigRouter.generate(node, core: TunnelCore.singBox),
        startsWith('{'),
      );
      expect(
        TunnelConfigRouter.canGenerate(node, core: TunnelCore.shoes),
        isTrue,
      );
    });
  });
}
