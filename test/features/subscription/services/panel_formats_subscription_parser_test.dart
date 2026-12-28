import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:fetu/features/connection/models/node_channel.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/settings/services/ux_terminology_translator.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/node_domain_entry.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:fetu/features/subscription/services/routing_provider_resolver.dart';
import 'package:fetu/features/subscription/services/subscription_fetcher.dart';
import 'package:fetu/features/subscription/services/subscription_load_pipeline.dart';
import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  const uuid = '11111111-1111-1111-1111-111111111111';

  test(
      'sing-box JSON (S-UI / Remnawave): склеивает каналы и поддерживает Trojan',
      () async {
    final payload = jsonEncode({
      'outbounds': [
        {'type': 'selector', 'tag': 'auto', 'outbounds': []},
        {'type': 'direct', 'tag': 'direct'},
        {
          'type': 'trojan',
          'tag': '🇳🇱 Нидерланды [Trojan]',
          'server': 'nl.example.com',
          'server_port': 443,
          'password': 'secret',
        },
        {
          'type': 'hysteria2',
          'tag': '🇳🇱 Нидерланды [HY2]',
          'server': 'nl.example.com',
          'server_port': 8443,
          'server_ports': ['20000:20010'],
          'password': 'hy-pw',
          'up_mbps': 100,
          'down_mbps': 200,
          'obfs': {'type': 'salamander', 'password': 'sal'},
          'tls': {'enabled': true, 'server_name': 'nl.example.com'},
        },
        {
          'type': 'vless',
          'tag': '🇳🇱 Нидерланды [XHTTP]',
          'server': 'nl-cdn.example.com',
          'server_port': 443,
          'uuid': uuid,
          'transport': {
            'type': 'xhttp',
            'host': 'nl-cdn.example.com',
            'path': '/xhttp',
            'mode': 'packet-up',
            'x_padding_bytes': '120-240',
          },
          'tls': {
            'enabled': true,
            'server_name': 'nl-cdn.example.com',
            'utls': {'enabled': true, 'fingerprint': 'chrome'},
            'reality': {
              'enabled': true,
              'public_key': 'pubk',
              'short_id': 'ab',
            },
          },
        },
        {
          'type': 'anytls',
          'tag': '🇳🇱 Нидерланды [AnyTLS]',
          'server': 'nl.example.com',
          'server_port': 9443,
          'password': 'any-pw',
          'tls': {'enabled': true, 'server_name': 'nl.example.com'},
        },
      ],
      'endpoints': [
        {
          'type': 'wireguard',
          'tag': '🇩🇪 Германия AWG',
          'address': ['10.8.0.2/32'],
          'private_key': 'cHJpdmF0ZS1rZXktMDEyMzQ1Njc4OTAxMjM0NTY3ODkwMTI=',
          'jc': 4,
          'jmin': 40,
          'jmax': 80,
          'peers': [
            {
              'address': '198.51.100.55',
              'port': 51820,
              'public_key': 'cHVibGljLWtleS0wMTIzNDU2Nzg5MDEyMzQ1Njc4OTAxMjM=',
            },
          ],
        },
      ],
    });

    final sub = await SubscriptionParser.parse(payload);
    // Каналы на разных адресах (прямой и CDN) — разные серверы, по имени не клеим.
    expect(sub.nodes, hasLength(3));

    final nl = sub.nodes.firstWhere(
      (n) => n.country == 'NL' && n.ownsAddress('nl.example.com'),
    );
    expect(nl.name, '🇳🇱 Нидерланды');
    expect(
      nl.channels.map((c) => c.key).toList(),
      ['hysteria2', 'anytls', 'trojan'],
    );

    final cdn =
        sub.nodes.firstWhere((n) => n.ownsAddress('nl-cdn.example.com'));
    final xhttpServer = cdn.toServerNode(channelKey: 'vlessReality:xhttp');
    expect(xhttpServer.address, 'nl-cdn.example.com');
    final generated = jsonDecode(
      SingBoxConfigGenerator.generate(xhttpServer),
    ) as Map<String, dynamic>;
    final proxy = (generated['outbounds'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .firstWhere((o) => o['tag'] == 'proxy');
    expect(proxy['server'], 'nl-cdn.example.com');
    expect((proxy['transport'] as Map<String, dynamic>)['type'], 'xhttp');
    final de = sub.nodes.firstWhere((n) => n.country == 'DE');
    expect(de.channels.single.protocol, ProtocolType.amneziaWg);
  });

  test(
      'Xray JSON (3x-ui / Remnawave): массив и объект с remarks, Reality/VMess и Trojan',
      () async {
    final xrayArray = jsonEncode([
      {
        'remarks': '🇩🇪 Германия • Reality',
        'outbounds': [
          {
            'protocol': 'vless',
            'settings': {
              'vnext': [
                {
                  'address': 'de.panel.example',
                  'port': 443,
                  'users': [
                    {'id': uuid, 'flow': 'xtls-rprx-vision'},
                  ],
                },
              ],
            },
            'streamSettings': {
              'network': 'tcp',
              'security': 'reality',
              'realitySettings': {
                'serverName': 'max.ru',
                'fingerprint': 'chrome',
                'publicKey': 'real-pbk',
                'shortId': '12ab',
              },
            },
          },
          {'protocol': 'freedom', 'tag': 'direct'},
        ],
      },
      {
        'remarks': '🇩🇪 Германия • XHTTP',
        'outbounds': [
          {
            'protocol': 'vless',
            'settings': {
              'vnext': [
                {
                  'address': 'cdn.panel.example',
                  'port': 443,
                  'users': [
                    {'id': uuid},
                  ],
                },
              ],
            },
            'streamSettings': {
              'network': 'splithttp',
              'security': 'tls',
              'tlsSettings': {'serverName': 'cdn.panel.example'},
              'xhttpSettings': {'path': '/xh', 'mode': 'auto'},
            },
          },
        ],
      },
      {
        'remarks': 'Ignore Trojan',
        'outbounds': [
          {
            'protocol': 'trojan',
            'settings': {
              'servers': [
                {'address': 'tr.example', 'port': 443, 'password': 'x'},
              ],
            },
          },
        ],
      },
    ]);

    final sub = await SubscriptionParser.parse(xrayArray);
    // Разные адреса (прямой и CDN) — разные серверы.
    expect(sub.nodes, hasLength(3));
    final direct =
        sub.nodes.firstWhere((n) => n.ownsAddress('de.panel.example'));
    final cdn = sub.nodes.firstWhere((n) => n.ownsAddress('cdn.panel.example'));
    expect(direct.channels.map((c) => c.key).toList(), ['vlessReality:tcp']);
    expect(cdn.channels.map((c) => c.key).toList(), ['vless:xhttp']);
    expect(
      direct.toServerNode(channelKey: 'vlessReality:tcp').address,
      'de.panel.example',
    );
    expect(
      cdn.toServerNode(channelKey: 'vless:xhttp').address,
      'cdn.panel.example',
    );
    final trojan = sub.nodes.firstWhere(
      (n) => n.channels.any((c) => c.protocol == ProtocolType.trojan),
    );
    expect(
      trojan.toServerNode(channelKey: 'trojan').config['password'],
      'x',
    );
  });
  test('Clash/Mihomo YAML: block и flow синтаксис, base64 и Trojan', () async {
    const clashYaml = '''
port: 7890
proxies:
  - name: "🇫🇮 Финляндия #1"
    type: hysteria2
    server: 192.0.2.50
    port: 8443
    password: "pw-1"
    sni: fi.example.com
    obfs: salamander
    obfs-password: sal-1
    alpn:
      - h3
  - name: "🇫🇮 Финляндия #2"
    type: vless
    server: 192.0.2.50
    port: 443
    uuid: $uuid
    network: xhttp
    tls: true
    servername: fi.example.com
    client-fingerprint: chrome
    reality-opts:
      public-key: fi-pbk
      short-id: 01
    xhttp-opts:
      path: /x
      mode: packet-up
  - {name: "🇱🇻 Латвия AnyTLS", type: anytls, server: lv.example.com, port: 443, password: "p2", sni: lv.example.com}
  - {name: "Skip Trojan", type: trojan, server: 1.2.3.4, port: 443, password: "p"}

proxy-groups:
  - name: auto
''';

    for (final input in [
      clashYaml,
      base64Encode(utf8.encode(clashYaml)),
    ]) {
      final sub = await SubscriptionParser.parse(input);
      expect(sub.nodes, hasLength(3));
      final fi = sub.nodes.firstWhere((n) => n.country == 'FI');
      expect(fi.name, '🇫🇮 Финляндия');
      expect(
        fi.channels.map((c) => c.key).toList(),
        ['hysteria2', 'vlessReality:xhttp'],
      );
      final lv = sub.nodes.firstWhere((n) => n.country == 'LV');
      expect(lv.channels.single.protocol, ProtocolType.anytls);
      final trojan = sub.nodes.firstWhere(
        (n) => n.channels.any((c) => c.protocol == ProtocolType.trojan),
      );
      expect(
        trojan.toServerNode(channelKey: 'trojan').config['password'],
        'p',
      );
    }
  });

  test('панельная подписка только из trojan разбирается как узел', () async {
    const yaml = '''
proxies:
  - name: Only Trojan
    type: trojan
    server: example.com
    port: 443
    password: secret
''';
    final sub = await SubscriptionParser.parse(yaml);
    final node = sub.nodes.single;
    expect(node.channels.single.protocol, ProtocolType.trojan);
    expect(
      node.toServerNode(channelKey: 'trojan').config['password'],
      'secret',
    );
  });

  test(
      'profile-title заполняет имя подписки, а NodeProtocol.address переживает JSON',
      () async {
    const uriBody = 'hy2://pw@a.example.com:443#DE%20Node\n'
        'vless://$uuid@cdn.example.com:443?type=xhttp&security=tls#DE%20Node%20XHTTP';
    final fetcher = SubscriptionHttpFetcher(
      sleep: (_) async {},
      httpGet: (url, _) async => Response<String>(
        requestOptions: RequestOptions(path: url),
        statusCode: 200,
        data: uriBody,
        headers: Headers.fromMap({
          'profile-title': [
            'base64:${base64Encode(utf8.encode('My Panel VPN'))}',
          ],
        }),
      ),
    );
    final fetched = await fetcher.fetch('https://panel.example/sub/token12345');
    final parsed = await SubscriptionLoadPipeline.parse(
      fetched,
      url: 'https://panel.example/sub/token12345',
    );
    expect(parsed.subscription.name, 'My Panel VPN');

    final roundTripped = SubscriptionNode.fromJson(
      parsed.subscription.nodes
          .firstWhere((n) => n.ownsAddress('cdn.example.com'))
          .toJson(),
    );
    expect(
      roundTripped.toServerNode(channelKey: 'vless:xhttp').address,
      'cdn.example.com',
    );
  });

  test('RoutingProviderResolver находит провайдера по адресу вторичного канала',
      () async {
    final storage = TestStorage();
    final a = SubscriptionController(
      storage: storage,
      fetcher: (_) async => jsonEncode({
        'version': 2,
        'name': 'Primary',
        'nodes': [
          {
            'id': 'node-a',
            'name': 'Primary',
            'country': 'DE',
            'domains': [
              {
                'address': 'a.example.com',
                'type': 'domain',
                'status': 'active',
              },
            ],
            'protocols': [
              {
                'type': 'hysteria2',
                'port': 443,
                'priority': 1,
                'password': 'p',
              },
            ],
          },
        ],
      }),
    );
    final b = SubscriptionController(
      storage: storage,
      storageKey: 'extra.sub',
      fetcher: (_) async => jsonEncode({
        'version': 2,
        'name': 'Extra',
        'nodes': [
          const SubscriptionNode(
            id: 'same-id',
            name: 'Germany',
            country: 'DE',
            domains: [NodeDomainEntry(address: 'de.example.com', priority: 1)],
            protocols: [
              NodeProtocol(
                type: 'hysteria2',
                port: 443,
                priority: 1,
                credentials: {'password': 'p1'},
              ),
              NodeProtocol(
                type: 'vless',
                port: 443,
                priority: 2,
                address: 'cdn.example.com',
                credentials: {'uuid': uuid, 'transport': 'xhttp'},
              ),
            ],
          ).toJson(),
        ],
      }),
    );
    await a.addFromUrl('https://a.example/sub');
    await b.addFromUrl('https://b.example/sub');

    final resolver = RoutingProviderResolver(providers: () => [a, b]);
    final cdnNode = b.subscription!.nodes.single.toServerNode(
      channelKey: 'vless:xhttp',
    );
    expect(cdnNode.address, 'cdn.example.com');
    expect(resolver.ownerOfNode(cdnNode), same(b));
  });

  test('UxTerminologyTranslator.channelLabel отдаёт точное имя канала', () {
    const channel = NodeChannel(
      protocol: ProtocolType.vlessReality,
      key: 'vlessReality:xhttp',
      label: 'Reality XHTTP',
      transport: 'xhttp',
    );
    expect(UxTerminologyTranslator.channelLabel(channel), 'Reality XHTTP');
  });

  test(
      'sing-box JSON без profile-title и YAML с profile-title восстанавливаются после перезапуска',
      () async {
    final storage = TestStorage();
    final singBoxRaw = jsonEncode({
      'version': 1,
      'outbounds': [
        {
          'type': 'hysteria2',
          'tag': '🇸🇪 Sweden',
          'server': 'se.example.com',
          'server_port': 443,
          'password': 123456,
        },
      ],
    });
    final first = SubscriptionController(
      storage: storage,
      fetcher: (_) async => singBoxRaw,
    );
    await first.addFromUrl('https://panel.example/sb');
    expect(first.subscription?.nodes, hasLength(1));

    final restoredSb = SubscriptionController(storage: storage);
    await restoredSb.initialize();
    expect(restoredSb.errorCode, isNull);
    expect(restoredSb.subscription?.nodes, hasLength(1));
    expect(restoredSb.subscription!.nodes.single.country, 'SE');

    final yamlStorage = TestStorage();
    const clashYaml = '''
proxies:
  - name: "🇳🇱 NL" # trailing comment
    type: vless
    server: nl.example.com
    port: 443
    uuid: $uuid
    network: tcp
    tls: true
    servername: nl.example.com
    reality-opts:
      public-key: pbk-1
      short-id: 01
''';
    final httpFetcher = SubscriptionHttpFetcher(
      sleep: (_) async {},
      httpGet: (url, _) async => Response<String>(
        requestOptions: RequestOptions(path: url),
        statusCode: 200,
        data: clashYaml,
        headers: Headers.fromMap({
          'profile-title': ['Remnawave Panel'],
          'subscription-userinfo': ['upload=100; download=200; total=1000'],
        }),
      ),
    );
    final second = SubscriptionController(
      storage: yamlStorage,
      httpFetcher: httpFetcher,
    );
    await second.addFromUrl('https://panel.example/clash');
    expect(second.subscription?.name, 'Remnawave Panel');

    final restoredYaml = SubscriptionController(storage: yamlStorage);
    await restoredYaml.initialize();
    expect(restoredYaml.subscription?.name, 'Remnawave Panel');
    expect(
      restoredYaml.subscription?.cabinet?.dashboard?.metrics.single.used,
      300,
    );
    final vless = restoredYaml.subscription!.nodes.single.protocols.single;
    expect(vless.reality['short_id'], '01');
  });

  test(
      'Clash YAML: числовые пароли, комментарий в flow, CIDR/AWG, shadow-tls и TUIC без пароля',
      () async {
    const yaml = '''
proxies:
  - {name: "Flow Node", type: anytls, server: any.example.com, port: 443, password: 998877} # ok
  - name: AWG Node #1
    type: wireguard
    server: 198.51.100.77
    port: 51820
    private-key: cHJpdmF0ZS1rZXktMDEyMzQ1Njc4OTAxMjM0NTY3ODkwMTI=
    public-key: cHVibGljLWtleS0wMTIzNDU2Nzg5MDEyMzQ1Njc4OTAxMjM=
    ip: 10.0.0.2
    ipv6: fd00::2
    amnezia-wg-option:
      jc: 3
      jmin: 20
      jmax: 50
      s1: 16
      s2: 16
      s3: 16
      s4: 16
      header-protection-key: BwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwc=
  - name: ShadowTLS Node
    type: ss
    server: st.example.com
    port: 443
    cipher: 2022-blake3-aes-128-gcm
    password: ss-pw
    plugin: shadow-tls
    plugin-opts:
      host: max.ru
      password: st-pw
      version: 3
  - name: Broken TUIC
    type: tuic
    server: tuic.example.com
    port: 443
    uuid: $uuid
''';
    final sub = await SubscriptionParser.parse(yaml);
    expect(sub.nodes, hasLength(3));

    final flow = sub.nodes.firstWhere((n) => n.name == 'Flow Node');
    expect(flow.toServerNode().config['password'], '998877');

    final awg = sub.nodes.firstWhere((n) => n.name == 'AWG Node #1');
    final awgServer = awg.toServerNode();
    expect(awgServer.protocol, ProtocolType.amneziaWg);
    final awgJson = jsonDecode(
      SingBoxConfigGenerator.generate(awgServer),
    ) as Map<String, dynamic>;
    final endpoint =
        (awgJson['endpoints'] as List<dynamic>).single as Map<String, dynamic>;
    expect(endpoint['address'], ['10.0.0.2/32', 'fd00::2/128']);
    expect(endpoint['jc'], 3);

    final st = sub.nodes.firstWhere((n) => n.name == 'ShadowTLS Node');
    expect(st.channels.single.protocol, ProtocolType.shadowTls);
  });

  test('отклоняет стороннюю подписку с числом узлов выше лимита', () async {
    final many = [
      for (var i = 0; i < 205; i++)
        {
          'type': 'anytls',
          'tag': 'Node $i',
          'server': 'n$i.example.com',
          'server_port': 443,
          'password': 'p$i',
        },
    ];
    await expectLater(
      SubscriptionParser.parse(jsonEncode({'outbounds': many})),
      throwsA(isA<SubscriptionParseException>()),
    );
  });

  test('Reality: password не подменяет publicKey (B2)', () async {
    final raw = jsonEncode([
      {
        'remarks': 'No public key',
        'outbounds': [
          {
            'protocol': 'vless',
            'settings': {
              'vnext': [
                {
                  'address': 'nopbk.example',
                  'port': 443,
                  'users': [
                    {'id': uuid, 'flow': 'xtls-rprx-vision'},
                  ],
                },
              ],
            },
            'streamSettings': {
              'security': 'reality',
              'realitySettings': {
                'serverName': 'max.ru',
                'password': 'must-not-be-used-as-key',
              },
            },
          },
        ],
      },
    ]);
    await expectLater(
      SubscriptionParser.parse(raw),
      throwsA(isA<SubscriptionParseException>()),
    );
  });

  test('TLS: при отсутствии tlsSettings не берёт поля Reality (B3)', () async {
    final raw = jsonEncode([
      {
        'remarks': 'TLS only',
        'outbounds': [
          {
            'protocol': 'vless',
            'settings': {
              'vnext': [
                {
                  'address': 'tls-only.example',
                  'port': 443,
                  'users': [
                    {'id': uuid},
                  ],
                },
              ],
            },
            'streamSettings': {
              'security': 'tls',
              'realitySettings': {
                'serverName': 'reality-only.example',
                'allowInsecure': true,
              },
            },
          },
        ],
      },
    ]);
    final sub = await SubscriptionParser.parse(raw);
    final config = sub.nodes.single.toServerNode().config;
    expect(config['tls_sni'], isNull);
    expect(config['tls_insecure'], isNot(true));
  });
}
