import 'dart:convert';

import 'package:fetu/features/connection/models/config_generation_exception.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/subscription/models/node_domain_entry.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const node = ServerNode(
    id: 'test-node',
    name: 'Test Node',
    countryCode: 'US',
    address: '1.2.3.4',
    protocol: ProtocolType.shadowsocks,
    config: {
      'server_port': 8388,
      'method': '2022-blake3-aes-256-gcm',
      'password': 'pw',
    },
  );

  Map<String, dynamic> decode(String config) =>
      jsonDecode(config) as Map<String, dynamic>;

  group('SingBoxConfigGenerator — базовые инварианты 1.12+', () {
    test('конфиг валиден и содержит все секции', () {
      final config = decode(SingBoxConfigGenerator.generate(node));

      expect(config.containsKey('log'), isTrue);
      expect(config.containsKey('dns'), isTrue);
      expect(config.containsKey('inbounds'), isTrue);
      expect(config.containsKey('outbounds'), isTrue);
      expect(config.containsKey('route'), isTrue);
      expect(
        config.containsKey('experimental'),
        isFalse,
        reason:
            'mobile libbox omits with_clash_api; desktop injects clash_api itself',
      );
    });

    test(
        'системные правила маршрутизации 1.12+ остаются первыми, final = proxy',
        () {
      final config = decode(SingBoxConfigGenerator.generate(node));
      final route = config['route'] as Map<String, dynamic>;
      final rules = route['rules'] as List<dynamic>;

      expect(
        rules,
        hasLength(3),
        reason: 'без split-правил — sniff, hijack-dns, reject multicast',
      );
      expect(rules[0], {'action': 'sniff'});
      expect(rules[1], {'protocol': 'dns', 'action': 'hijack-dns'});
      expect((rules[2] as Map<String, dynamic>)['action'], 'reject');
      expect(route['final'], 'proxy');
      expect(route['auto_detect_interface'], isTrue);
      expect(route['default_domain_resolver'], 'bootstrap-doh');
    });

    test(
        'DNS-инвариант 1.12+: только bootstrap-doh идёт напрямую, есть резервный remote-dns',
        () {
      final config = decode(SingBoxConfigGenerator.generate(node));
      final dns = config['dns'] as Map<String, dynamic>;
      final servers =
          (dns['servers'] as List<dynamic>).cast<Map<String, dynamic>>();
      final dnsRules =
          (dns['rules'] as List<dynamic>).cast<Map<String, dynamic>>();

      expect(dns['strategy'], 'ipv4_only');
      expect(dns['final'], 'remote-dns-fallback');
      expect(
        servers.any(
          (s) => s['detour'] == 'direct' && s['tag'] != 'bootstrap-doh',
        ),
        isFalse,
        reason: 'напрямую допустим только шифрованный bootstrap-резолвер',
      );
      final bootstrap = servers.firstWhere((s) => s['tag'] == 'bootstrap-doh');
      expect(bootstrap['type'], 'https');
      expect(bootstrap.containsKey('detour'), isFalse);
      expect(servers.any((s) => s['detour'] == 'direct'), isFalse);
      expect(
        servers.firstWhere((s) => s['tag'] == 'remote-dns')['detour'],
        'proxy',
      );
      expect(
        servers.firstWhere((s) => s['tag'] == 'remote-dns-fallback')['detour'],
        'proxy',
      );
      expect(
        dnsRules.any(
          (r) => r['action'] == 'evaluate' && r['server'] == 'remote-dns',
        ),
        isTrue,
      );
      expect(
        servers.firstWhere((s) => s['tag'] == 'bootstrap-dns')['type'],
        'local',
      );
    });
  });

  group('SingBoxConfigGenerator — Split Tunneling и .srs rule_set', () {
    test('split-правила встраиваются после системных, порядок сохранён', () {
      const splitRules = [
        SplitRule(
          id: '1',
          type: RuleType.domainSuffix,
          pattern: 'vk.com',
          action: RuleAction.direct,
        ),
        SplitRule(
          id: '2',
          type: RuleType.domain,
          pattern: 'example.com',
          action: RuleAction.block,
        ),
        SplitRule(
          id: '3',
          type: RuleType.geoip,
          pattern: 'ru, cn',
          action: RuleAction.direct,
        ),
      ];

      final config = decode(
        SingBoxConfigGenerator.generate(node, splitRules: splitRules),
      );
      final route = config['route'] as Map<String, dynamic>;
      final rules = route['rules'] as List<dynamic>;

      expect(rules, hasLength(5));
      expect(rules[0], {'action': 'sniff'});
      expect(rules[1], {'protocol': 'dns', 'action': 'hijack-dns'});
      expect((rules[2] as Map<String, dynamic>)['action'], 'reject');

      expect(rules[3], {
        'domain_suffix': ['vk.com'],
        'outbound': 'direct',
      });
      expect(rules[4], {
        'domain': ['example.com'],
        'action': 'reject',
      });
      expect(rules, isNot(contains(containsPair('geoip', anything))));
    });

    test('выключенные правила не попадают в конфигурацию', () {
      const splitRules = [
        SplitRule(
          id: '1',
          type: RuleType.domainSuffix,
          pattern: 'vk.com',
          action: RuleAction.direct,
          enabled: false,
        ),
      ];

      final config = decode(
        SingBoxConfigGenerator.generate(node, splitRules: splitRules),
      );
      final rules =
          (config['route'] as Map<String, dynamic>)['rules'] as List<dynamic>;

      expect(rules, hasLength(3));
    });

    test('локальные .srs rule_set встраиваются в route.rule_set и route.rules',
        () {
      const ruleSets = [
        LocalRuleSetRef(
          tag: 'geoip-ru',
          path: '/data/user/0/com.fetu.app/files/rulesets/geoip-ru.srs',
          action: RuleAction.direct,
        ),
      ];

      final config = decode(
        SingBoxConfigGenerator.generate(node, ruleSets: ruleSets),
      );
      final route = config['route'] as Map<String, dynamic>;
      final sets = route['rule_set'] as List<dynamic>;
      final rules = route['rules'] as List<dynamic>;

      expect(sets, [
        {
          'type': 'local',
          'tag': 'geoip-ru',
          'format': 'binary',
          'path': '/data/user/0/com.fetu.app/files/rulesets/geoip-ru.srs',
        },
      ]);
      expect(rules.last, {'rule_set': 'geoip-ru', 'outbound': 'direct'});
    });
  });

  group('SingBoxConfigGenerator — протоколы и каскад', () {
    test(
        'naive outbound генерирует нативный type: naive без запрещённых Cronet TLS-полей',
        () {
      const naiveNode = ServerNode(
        id: 'naive-1',
        name: 'Naive Node',
        countryCode: 'DE',
        address: '1.2.3.5',
        protocol: ProtocolType.naive,
        config: {
          'port': 8443,
          'username': 'user1',
          'password': 'pw',
          'tls_sni': 'cdn.example.com',
          'utls_fingerprint': 'chrome_155',
          'alpn': ['h2'],
          'tls_fragment': true,
          'tls_record_fragment': true,
          'tls_insecure': true,
          'quic': true,
          'quic_congestion_control': 'bbr',
          'insecure_concurrency': 2,
        },
      );

      final config = decode(SingBoxConfigGenerator.generate(naiveNode));
      final proxy = (config['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      final tls = proxy['tls'] as Map<String, dynamic>;

      expect(proxy['type'], 'naive');
      expect(proxy['server_port'], 8443);
      expect(proxy['username'], 'user1');
      expect(proxy['password'], 'pw');
      expect(proxy['quic'], isTrue);
      expect(proxy['quic_congestion_control'], 'bbr');
      expect(proxy['insecure_concurrency'], 2);
      expect(proxy['tag'], 'proxy');
      expect(tls, {
        'enabled': true,
        'server_name': 'cdn.example.com',
      });
    });

    test('mieru не поддерживается ядром sing-box-lx — генерация запрещена', () {
      const mieruNode = ServerNode(
        id: 'mieru-1',
        name: 'Mieru Node',
        countryCode: 'FI',
        address: '1.2.3.6',
        protocol: ProtocolType.mieru,
        config: {'port': 8964, 'username': 'user2', 'password': 'pw2'},
      );

      expect(
        () => SingBoxConfigGenerator.generate(mieruNode),
        throwsA(
          isA<ConfigGenerationException>().having(
            (e) => e.failure,
            'failure',
            ConfigGenerationFailure.unsupportedProtocol,
          ),
        ),
        reason: 'в sing-box-lx нет outbound mieru — канал пропускается',
      );
      expect(SingBoxConfigGenerator.canGenerate(mieruNode), isFalse);
    });

    test('canGenerate проверяет узел и релей без полной сборки конфига', () {
      expect(SingBoxConfigGenerator.canGenerate(node), isTrue);

      const broken = ServerNode(
        id: 'broken-ss',
        name: 'Broken',
        countryCode: 'US',
        address: '1.2.3.5',
        protocol: ProtocolType.shadowsocks,
        config: {'server_port': 8388},
      );
      expect(SingBoxConfigGenerator.canGenerate(broken), isFalse);

      // WireGuard/AmneziaWG нельзя использовать релеем-исходящим.
      const endpointRelay = ServerNode(
        id: 'wg-relay',
        name: 'WG',
        countryCode: 'US',
        address: '1.2.3.6',
        protocol: ProtocolType.wireguard,
        config: {},
      );
      expect(
        SingBoxConfigGenerator.canGenerate(node, relayNode: endpointRelay),
        isFalse,
      );
      expect(
        SingBoxConfigGenerator.canGenerate(node, relayNode: node),
        isTrue,
      );
    });

    test('TUN получает IPv4 и IPv6-адрес (no IPv6 leak)', () {
      final config = decode(SingBoxConfigGenerator.generate(node));
      final tun = (config['inbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;

      expect(tun['address'], ['172.19.0.1/30', 'fdfe:dcba:9876::1/126']);
      expect(tun['auto_route'], isTrue);
    });

    test('vlessReality с uTLS и TLS fragment (Vision, без транспорта)', () {
      const realityNode = ServerNode(
        id: 'reality-1',
        name: 'Reality Vision',
        countryCode: 'NL',
        address: '1.2.3.7',
        protocol: ProtocolType.vlessReality,
        config: {
          'port': 443,
          'uuid': 'uuid-x',
          'tls_fragment': true,
          'utls_fingerprint': 'chrome',
          'reality': {
            'public_key': 'PubKey',
            'short_id': '6ba8',
            'server_name': 'www.microsoft.com',
          },
          'tls_sni': 'www.microsoft.com',
        },
      );

      final config = decode(SingBoxConfigGenerator.generate(realityNode));
      final proxy = (config['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      final tls = proxy['tls'] as Map<String, dynamic>;

      expect(proxy['type'], 'vless');
      expect(proxy['flow'], 'xtls-rprx-vision');
      expect(proxy.containsKey('transport'), isFalse);
      expect(tls['fragment'], isTrue);
      expect(tls['utls'], {'enabled': true, 'fingerprint': 'chrome'});
      expect((tls['reality'] as Map<String, dynamic>)['enabled'], isTrue);
    });

    test('XHTTP/SplitHTTP + VLESS Reality + XMUX поддерживаются sing-box-lx',
        () {
      for (final transport in ['xhttp', 'splithttp', 'XHTTP']) {
        final xhttpNode = ServerNode(
          id: 'reality-xhttp',
          name: 'Reality XHTTP',
          countryCode: 'NL',
          address: '1.2.3.7',
          protocol: ProtocolType.vlessReality,
          config: {
            'port': 443,
            'uuid': 'uuid-x',
            'transport': transport,
            'mode': 'packet-up',
            'path': '/split',
            'host': 'cdn.example.com',
            'x_padding_bytes': '100-300',
            'no_grpc_header': true,
            'headers': const {'X-Test': '1'},
            'xmux': const {
              'max_concurrency': {'from': 16, 'to': 32},
              'max_connections': '2-4',
              'h_max_request_times': '600-900',
              'h_keep_alive_period': 30,
            },
            'tls_fragment': true,
            'fragment_fallback_delay': '400ms',
            'tls_record_fragment': true,
            'reality': const {
              'public_key': 'PubKey',
              'short_id': '6ba8',
              'key_share': 'hybrid',
              'client_version': '26.3.27',
            },
          },
        );

        final config = decode(SingBoxConfigGenerator.generate(xhttpNode));
        final proxy = (config['outbounds'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .first;
        final tr = proxy['transport'] as Map<String, dynamic>;
        final tls = proxy['tls'] as Map<String, dynamic>;
        final reality = tls['reality'] as Map<String, dynamic>;

        expect(proxy.containsKey('flow'), isFalse);
        expect(tr['type'], 'xhttp');
        expect(tr['mode'], 'packet-up');
        expect(tr['host'], 'cdn.example.com');
        expect(tr['path'], '/split');
        expect(tr['x_padding_bytes'], '100-300');
        expect(tr['no_grpc_header'], isTrue);
        expect(tr['headers'], {'X-Test': '1'});
        expect(tr['xmux'], {
          'max_concurrency': '16-32',
          'h_max_request_times': '600-900',
          'h_keep_alive_period': 30,
        });
        expect(tls['fragment'], isTrue);
        expect(tls['fragment_fallback_delay'], '400ms');
        expect(tls['record_fragment'], isTrue);
        expect(reality['key_share'], 'hybrid');
        expect(reality['client_version'], '26.3.27');
      }
    });

    test('VMess с XHTTP и Xray extra JSON работает через sing-box-lx', () {
      const vmessNode = ServerNode(
        id: 'vmess-xhttp',
        name: 'VMess XHTTP',
        countryCode: 'DE',
        address: '1.2.3.9',
        protocol: ProtocolType.vmess,
        config: {
          'port': 443,
          'uuid': 'u',
          'transport': 'xhttp',
          'mode': 'stream-one',
          'extra': {
            'xPaddingBytes': '200-400',
            'noGRPCHeader': true,
            'xmux': {'maxConnections': '3-3'},
          },
        },
      );

      final config = decode(SingBoxConfigGenerator.generate(vmessNode));
      final proxy = (config['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(proxy['transport'], {
        'type': 'xhttp',
        'mode': 'stream-one',
        'no_grpc_header': true,
        'x_padding_bytes': '200-400',
        'xmux': {'max_connections': '3-3'},
      });
    });

    test('XHTTP отбрасывает невалидные опциональные поля, не ломая конфиг', () {
      const node = ServerNode(
        id: 'xhttp-sanitize',
        name: 'XHTTP Sanitize',
        countryCode: 'DE',
        address: '1.2.3.10',
        protocol: ProtocolType.vless,
        config: {
          'port': 443,
          'uuid': 'uuid-x',
          'transport': 'xhttp',
          'mode': 'packet-up',
          'session_table': 'абвгд',
          'session_length': '32',
          'session_placement': 'body',
          'seq_placement': 'header',
          'seq_key': 'X-Seq',
          'uplink_data_placement': 'header',
          'uplink_http_method': 'get',
          'uplink_chunk_size': '20-10',
          'x_padding_bytes': '100-300',
          'x_padding_placement': 'path',
          'x_padding_method': 'rot13',
          'sc_max_each_post_bytes': 'abc',
          'sc_min_posts_interval_ms': '30',
          'headers': {
            'X-Test': '1',
            'Bad Header': 'x',
            'X-Newline': 'a\nb',
          },
          'xmux': {
            'max_concurrency': {'from': 16, 'to': 32},
            'max_connections': 'bad',
            'h_max_request_times': [600, 900],
            'h_keep_alive_period': '30',
          },
        },
      );

      final config = decode(SingBoxConfigGenerator.generate(node));
      final proxy = (config['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      final transport = proxy['transport'] as Map<String, dynamic>;

      expect(transport['type'], 'xhttp');
      expect(transport['mode'], 'packet-up');
      expect(transport.containsKey('session_table'), isFalse);
      expect(transport.containsKey('session_length'), isFalse);
      expect(transport.containsKey('session_placement'), isFalse);
      expect(transport['seq_placement'], 'header');
      expect(transport['seq_key'], 'X-Seq');
      expect(transport['uplink_data_placement'], 'header');
      expect(transport['uplink_http_method'], 'GET');
      expect(transport['uplink_chunk_size'], '10-20');
      expect(transport['x_padding_bytes'], '100-300');
      expect(transport.containsKey('x_padding_placement'), isFalse);
      expect(transport.containsKey('x_padding_method'), isFalse);
      expect(transport.containsKey('sc_max_each_post_bytes'), isFalse);
      expect(transport['sc_min_posts_interval_ms'], '30');
      expect(transport['headers'], {'X-Test': '1'});
      expect(transport['xmux'], {
        'max_concurrency': '16-32',
        'h_max_request_times': [600, 900],
        'h_keep_alive_period': 30,
      });

      const streamNode = ServerNode(
        id: 'xhttp-session',
        name: 'XHTTP Session',
        countryCode: 'DE',
        address: '1.2.3.11',
        protocol: ProtocolType.vless,
        config: {
          'port': 443,
          'uuid': 'uuid-x',
          'transport': 'xhttp',
          'mode': 'stream-one',
          'session_table': 'hex',
          'session_length': '16',
          'uplink_data_placement': 'header',
        },
      );
      final streamConfig = decode(SingBoxConfigGenerator.generate(streamNode));
      final streamProxy = (streamConfig['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      final streamTransport = streamProxy['transport'] as Map<String, dynamic>;
      expect(streamTransport['session_table'], 'hex');
      expect(streamTransport['session_length'], '16');
      expect(streamTransport.containsKey('uplink_data_placement'), isFalse);
    });

    test('wireguard и amneziaWg 2.0/3.x генерируют корректный endpoint', () {
      const wgNode = ServerNode(
        id: 'wg-1',
        name: 'WireGuard',
        countryCode: 'DE',
        address: '1.2.3.8',
        protocol: ProtocolType.wireguard,
        config: {
          'port': 51820,
          'private_key': 'priv',
          'peer_public_key': 'pub',
          'local_address': ['10.0.0.2/32'],
        },
      );

      final config = decode(SingBoxConfigGenerator.generate(wgNode));
      final endpoints =
          (config['endpoints'] as List<dynamic>).cast<Map<String, dynamic>>();

      expect(endpoints.single['type'], 'wireguard');
      expect(endpoints.single['tag'], 'proxy');

      const awgNode = ServerNode(
        id: 'awg-1',
        name: 'AmneziaWG',
        countryCode: 'DE',
        address: '1.2.3.9',
        protocol: ProtocolType.amneziaWg,
        config: {
          'port': 51820,
          'private_key': 'priv',
          'peer_public_key': 'pub',
          'jc': 4,
          'jmin': 40,
          'jmax': 70,
          's1': 15,
          's2': 20,
          's3': 16,
          's4': 24,
          'h1': 1024,
          'h2': '2000-3000',
          'i1': '<b 0x0102>',
          'header_protection_key':
              'AQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE=',
          'content_padding_addition': '10-40',
          'rekey_after_time': '90-150',
          'random_trailers': true,
          'disable_cookies': true,
          'persistent_keepalive_interval': '15-25',
        },
      );

      final awgConfig = decode(SingBoxConfigGenerator.generate(awgNode));
      final awgEndpoint = (awgConfig['endpoints'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .single;
      expect(awgEndpoint['type'], 'wireguard');
      expect(awgEndpoint['jc'], 4);
      expect(awgEndpoint['s3'], 16);
      expect(awgEndpoint['s4'], 24);
      expect(awgEndpoint['h1'], 1024);
      expect(awgEndpoint['h2'], '2000-3000');
      expect(awgEndpoint['i1'], '<b 0x0102>');
      expect(
        awgEndpoint['header_protection_key'],
        'AQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE=',
      );
      expect(awgEndpoint['content_padding_addition'], '10-40');
      expect(awgEndpoint['rekey_after_time'], '90-150');
      expect(awgEndpoint['random_trailers'], isTrue);
      expect(awgEndpoint['disable_cookies'], isTrue);
      final peer = (awgEndpoint['peers'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .single;
      expect(peer['persistent_keepalive_interval'], '15-25');

      const zeroHpkNode = ServerNode(
        id: 'awg-zero-hpk',
        name: 'AWG Zero HPK',
        countryCode: 'DE',
        address: '1.2.3.10',
        protocol: ProtocolType.amneziaWg,
        config: {
          'port': 51820,
          'private_key': 'priv',
          'peer_public_key': 'pub',
          'header_protection_key':
              'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
        },
      );
      final zeroHpkEndpoint = ((decode(
        SingBoxConfigGenerator.generate(zeroHpkNode),
      )['endpoints']) as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .single;
      expect(zeroHpkEndpoint.containsKey('header_protection_key'), isFalse);

      const badHpkPadding = ServerNode(
        id: 'awg-bad-hpk',
        name: 'AWG Short S1',
        countryCode: 'DE',
        address: '1.2.3.11',
        protocol: ProtocolType.amneziaWg,
        config: {
          'port': 51820,
          'private_key': 'priv',
          'peer_public_key': 'pub',
          's1': 8,
          's2': 15,
          's3': 16,
          's4': 20,
          'header_protection_key':
              'AQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE=',
        },
      );
      expect(
        () => SingBoxConfigGenerator.generate(badHpkPadding),
        throwsA(isA<ConfigGenerationException>()),
      );

      const conflictingMasque = ServerNode(
        id: 'awg-conflict',
        name: 'AWG Masque + i1',
        countryCode: 'DE',
        address: '1.2.3.12',
        protocol: ProtocolType.amneziaWg,
        config: {
          'port': 51820,
          'private_key': 'priv',
          'peer_public_key': 'pub',
          'i1': '<b 0x01>',
          'ip': 'quic',
          'id': 'cdn.example.com',
        },
      );
      expect(
        () => SingBoxConfigGenerator.generate(conflictingMasque),
        throwsA(isA<ConfigGenerationException>()),
      );
    });

    test('AWG-параметры lx.60: опасные размеры отклоняются, границы приняты',
        () {
      ServerNode awg(Map<String, dynamic> extra) => ServerNode(
            id: 'awg-bounds',
            name: 'AWG Bounds',
            countryCode: 'DE',
            address: '1.2.3.12',
            protocol: ProtocolType.amneziaWg,
            config: {
              'port': 51820,
              'private_key': 'priv',
              'peer_public_key': 'pub',
              ...extra,
            },
          );

      for (final bad in <Map<String, dynamic>>[
        {'jc': 65536},
        {'jc': 129, 'jmax': 65535},
        {'s1': 65380},
        {'s2': 65436},
        {'s3': 65536},
        {'s4': 65500},
        {'persistent_keepalive_interval': 65536},
        {'persistent_keepalive_interval': '25-70000'},
      ]) {
        final node = awg(bad);
        expect(
          () => SingBoxConfigGenerator.generate(node),
          throwsA(isA<ConfigGenerationException>()),
          reason: 'должно отклоняться: $bad',
        );
        expect(SingBoxConfigGenerator.canGenerate(node), isFalse);
      }

      final valid = decode(
        SingBoxConfigGenerator.generate(
          awg({
            'jc': 4,
            'jmin': 40,
            'jmax': 65535,
            's1': 65379,
            's2': 65435,
            's3': 65535,
            's4': 1660,
            'persistent_keepalive_interval': 65535,
          }),
        ),
      );
      final endpoint = (valid['endpoints'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .single;
      expect(endpoint['s1'], 65379);
      expect(endpoint['s2'], 65435);
      expect(endpoint['s3'], 65535);
      expect(endpoint['s4'], 1660);
      expect(
        ((endpoint['peers'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .single)['persistent_keepalive_interval'],
        65535,
      );

      final ignoredJmax = decode(
        SingBoxConfigGenerator.generate(
          awg({'jc': 0, 'jmax': 70000}),
        ),
      );
      final ignoredEndpoint = (ignoredJmax['endpoints'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .single;
      expect(ignoredEndpoint['jmax'], 70000);
    });

    test('каскадный relay добавляет outbound relay и detour у proxy', () {
      const relayNode = ServerNode(
        id: 'relay-1',
        name: 'Moscow Relay',
        countryCode: 'RU',
        address: '5.6.7.8',
        protocol: ProtocolType.hysteria2,
        config: {'port': 443, 'password': 'rpw'},
      );

      final config = decode(
        SingBoxConfigGenerator.generate(node, relayNode: relayNode),
      );
      final outbounds =
          (config['outbounds'] as List<dynamic>).cast<Map<String, dynamic>>();

      expect(outbounds.any((o) => o['tag'] == 'relay'), isTrue);
      expect(
        outbounds.firstWhere((o) => o['tag'] == 'proxy')['detour'],
        'relay',
      );
    });

    test('anytls outbound формируется корректно (TLS, ALPN, uTLS, session)',
        () {
      const anytlsNode = ServerNode(
        id: 'anytls-1',
        name: 'AnyTLS Node',
        countryCode: 'FI',
        address: 'any.example.com',
        protocol: ProtocolType.anytls,
        config: {
          'port': 443,
          'password': 'secret-password',
          'tls_sni': 'cdn.example.com',
          'alpn': ['h2', 'http/1.1'],
          'utls_fingerprint': 'firefox',
          'idle_session_check_interval': '30s',
          'idle_session_timeout': '45s',
          'min_idle_session': 2,
        },
      );

      final config = decode(SingBoxConfigGenerator.generate(anytlsNode));
      final proxy = (config['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;

      expect(proxy['type'], 'anytls');
      expect(proxy['server'], 'any.example.com');
      expect(proxy['server_port'], 443);
      expect(proxy['password'], 'secret-password');
      expect(proxy['idle_session_check_interval'], '30s');
      expect(proxy['idle_session_timeout'], '45s');
      expect(proxy['min_idle_session'], 2);
      expect(proxy['tls'], {
        'enabled': true,
        'insecure': false,
        'server_name': 'cdn.example.com',
        'alpn': ['h2', 'http/1.1'],
        'utls': {'enabled': true, 'fingerprint': 'firefox'},
      });

      const invalidAnyTls = ServerNode(
        id: 'anytls-bad',
        name: 'Bad AnyTLS',
        countryCode: 'FI',
        address: 'any.example.com',
        protocol: ProtocolType.anytls,
        config: {'port': 443, 'password': ''},
      );
      expect(
        () => SingBoxConfigGenerator.generate(invalidAnyTls),
        throwsA(isA<ConfigGenerationException>()),
      );
    });

    test('vlessReality с raw транспортом и без fp подставляет uTLS chrome', () {
      const realityRawNode = ServerNode(
        id: 'reality-raw',
        name: 'Reality Raw',
        countryCode: 'DE',
        address: '1.2.3.10',
        protocol: ProtocolType.vlessReality,
        config: {
          'port': 443,
          'uuid': 'uuid-raw',
          'transport': 'raw',
          'reality': {
            'public_key': 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
            'short_id': 'abcd',
          },
          'tls_sni': 'www.microsoft.com',
        },
      );

      final config = decode(SingBoxConfigGenerator.generate(realityRawNode));
      final proxy = (config['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      final tls = proxy['tls'] as Map<String, dynamic>;

      expect(proxy.containsKey('transport'), isFalse);
      expect(proxy['flow'], 'xtls-rprx-vision');
      expect(tls['utls'], {'enabled': true, 'fingerprint': 'chrome'});
    });

    test('hysteria2 нормализует server_ports и hop_interval', () {
      const hy2HopNode = ServerNode(
        id: 'hy2-hop',
        name: 'Hy2 Hop',
        countryCode: 'NL',
        address: '1.2.3.11',
        protocol: ProtocolType.hysteria2,
        config: {
          'port': 443,
          'password': 'pw',
          'server_ports': ['20000-50000', '8443'],
          'hop_interval': '30s',
          'tls_sni': 'example.com',
        },
      );

      final config = decode(SingBoxConfigGenerator.generate(hy2HopNode));
      final proxy = (config['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;

      expect(proxy['server_ports'], ['20000:50000', '8443:8443']);
      expect(proxy['hop_interval'], '30s');
    });

    test(
        'безопасно обрабатывает нестроковые значения, пустой obfs, out-of-range порты и список host',
        () {
      const hy2Edge = ServerNode(
        id: 'hy2-edge',
        name: 'Hy2 Edge',
        countryCode: 'NL',
        address: '1.2.3.12',
        protocol: ProtocolType.hysteria2,
        config: {
          'port': 443,
          'password': 'pw',
          'mport': ['20000-70000', '0:100', '500:100', '30000:30100'],
          'hop_interval': 25,
          'obfs': {'type': 'salamander', 'password': ''},
        },
      );

      final hy2Config = decode(SingBoxConfigGenerator.generate(hy2Edge));
      final hy2Proxy = (hy2Config['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(hy2Proxy.containsKey('obfs'), isFalse);
      expect(hy2Proxy['server_ports'], ['30000:30100']);
      expect(hy2Proxy['hop_interval'], '25s');

      const vlessHosts = ServerNode(
        id: 'vless-hosts',
        name: 'VLESS MultiHost',
        countryCode: 'DE',
        address: '1.2.3.13',
        protocol: ProtocolType.vlessReality,
        config: {
          'port': 443,
          'uuid': 'uuid-mh',
          'transport': 'h2',
          'host': ['a.example.com', 'b.example.com'],
          'utls_fingerprint': 123,
          'reality': {
            'public_key': 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
          },
        },
      );
      final vlessConfig = decode(SingBoxConfigGenerator.generate(vlessHosts));
      final vlessProxy = (vlessConfig['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(vlessProxy['transport'], {
        'type': 'http',
        'host': ['a.example.com', 'b.example.com'],
      });
      expect(
        (vlessProxy['tls'] as Map<String, dynamic>)['utls'],
        {'enabled': true, 'fingerprint': 'chrome'},
      );
    });

    test(
        'нормализует псевдонимы протоколов (hy2) и транспортов (none, websocket, split-http, http-upgrade, gun) при сборке конфига',
        () {
      const subNode = SubscriptionNode(
        id: 'alias-node',
        name: 'Alias Server',
        domains: [NodeDomainEntry(address: '198.51.100.5', priority: 1)],
        protocols: [
          NodeProtocol(
            type: 'hy2',
            port: 8443,
            credentials: {'password': 'pw'},
          ),
          NodeProtocol(
            type: 'vless',
            port: 443,
            credentials: {'uuid': 'u1', 'transport': 'none'},
            reality: {
              'public_key': 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
            },
          ),
          NodeProtocol(
            type: 'vless',
            port: 8444,
            credentials: {
              'uuid': 'u1',
              'transport': 'split-http',
              'mode': 'auto',
            },
          ),
          NodeProtocol(
            type: 'vmess',
            port: 80,
            credentials: {'uuid': 'u1', 'transport': 'websocket'},
          ),
          NodeProtocol(
            type: 'vless',
            port: 2053,
            credentials: {
              'uuid': 'u1',
              'transport': 'gun',
              'service_name': 'grpc-svc',
            },
          ),
        ],
      );

      final hy2Out = (decode(
        SingBoxConfigGenerator.generate(
          subNode.toServerNode(channelKey: 'hysteria2'),
        ),
      )['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(hy2Out['type'], 'hysteria2');
      expect(hy2Out['server_port'], 8443);

      final noneOut = (decode(
        SingBoxConfigGenerator.generate(
          subNode.toServerNode(channelKey: 'vlessReality:tcp'),
        ),
      )['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(noneOut.containsKey('transport'), isFalse);
      expect(noneOut['flow'], 'xtls-rprx-vision');

      final splitOut = (decode(
        SingBoxConfigGenerator.generate(
          subNode.toServerNode(channelKey: 'vless:xhttp'),
        ),
      )['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(splitOut['transport'], {'type': 'xhttp', 'mode': 'auto'});

      final wsOut = (decode(
        SingBoxConfigGenerator.generate(
          subNode.toServerNode(channelKey: 'vmess:ws'),
        ),
      )['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(wsOut['transport'], {'type': 'ws'});

      final grpcOut = (decode(
        SingBoxConfigGenerator.generate(
          subNode.toServerNode(channelKey: 'vless:grpc'),
        ),
      )['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(grpcOut['transport'], {
        'type': 'grpc',
        'service_name': 'grpc-svc',
      });
    });
  });
}
