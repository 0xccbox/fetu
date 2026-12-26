import 'dart:convert';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SubscriptionParser.parse', () {
    test('парсит валидную подписку (в фоне, в Isolate)', () async {
      final subscription = await SubscriptionParser.parse(
        asJson(minimalSubscription()),
      );

      expect(subscription.name, 'Test VPN');
      expect(subscription.nodes, hasLength(1));
    });

    test('parseDetailed возвращает метаданные тела за один проход', () async {
      final jsonV2 = await SubscriptionParser.parseDetailed(
        asJson(minimalSubscription()),
      );
      expect(jsonV2.subscription.name, 'Test VPN');
      expect(jsonV2.isThirdParty, isFalse);
      expect(jsonV2.bodyHeaders, isEmpty);

      final uriList = await SubscriptionParser.parseDetailed(
        '#profile-title: My VPN\n'
        'hysteria2://pass@example.com:8447#Node',
      );
      expect(uriList.isThirdParty, isTrue);
      expect(uriList.bodyHeaders['profile-title'], 'My VPN');
    });

    test('отклоняет пустую строку', () async {
      await expectLater(
        SubscriptionParser.parse('   '),
        throwsA(
          isA<SubscriptionParseException>().having(
            (e) => e.message,
            'message',
            contains('Пустая'),
          ),
        ),
      );
    });

    test('отклоняет некорректный JSON', () async {
      await expectLater(
        SubscriptionParser.parse('{broken json'),
        throwsA(
          isA<SubscriptionParseException>().having(
            (e) => e.message,
            'message',
            contains('JSON'),
          ),
        ),
      );
    });

    test('отклоняет не-объект JSON', () async {
      await expectLater(
        SubscriptionParser.parse('[1,2,3]'),
        throwsA(isA<SubscriptionParseException>()),
      );
    });

    test('некорректные типы полей JSON v2 дают SubscriptionParseException',
        () async {
      final raw = jsonEncode({
        'version': 2,
        'name': 42,
        'nodes': [],
      });
      await expectLater(
        SubscriptionParser.parse(raw),
        throwsA(
          isA<SubscriptionParseException>().having(
            (e) => e.message,
            'message',
            contains('структура'),
          ),
        ),
      );
    });

    test('отклоняет устаревшую версию', () async {
      await expectLater(
        SubscriptionParser.parse(
          asJson(minimalSubscription(version: 1)),
        ),
        throwsA(
          isA<SubscriptionParseException>().having(
            (e) => e.message,
            'message',
            contains('версия'),
          ),
        ),
      );
    });

    test('отклоняет истёкшую подписку', () async {
      await expectLater(
        SubscriptionParser.parse(
          asJson(minimalSubscription(expireAt: '2020-01-01T00:00:00Z')),
        ),
        throwsA(
          isA<SubscriptionParseException>().having(
            (e) => e.message,
            'message',
            contains('истекла'),
          ),
        ),
      );
    });

    test('отклоняет подписку без узлов', () async {
      await expectLater(
        SubscriptionParser.parse(
          asJson(minimalSubscription(nodes: [])),
        ),
        throwsA(
          isA<SubscriptionParseException>().having(
            (e) => e.message,
            'message',
            contains('серверов'),
          ),
        ),
      );
    });

    test('универсальность: принимает подписку только с UDP-узлами', () async {
      final subscription = await SubscriptionParser.parse(
        asJson(minimalSubscription(nodes: [udpOnlyNode()])),
      );

      expect(subscription.nodes, hasLength(1));
      expect(subscription.nodes.single.protocols.single.type, 'hysteria2');
    });

    test('универсальность: UDP-узел и смешанный узел остаются вместе',
        () async {
      final subscription = await SubscriptionParser.parse(
        asJson(minimalSubscription(nodes: [udpOnlyNode(), validNode()])),
      );

      expect(subscription.nodes, hasLength(2));
    });

    test('узел без единого протокола отбрасывается', () async {
      final subscription = await SubscriptionParser.parse(
        asJson(
          minimalSubscription(
            nodes: [
              {'id': 'empty', 'name': 'Empty', 'protocols': <Object>[]},
              validNode(),
            ],
          ),
        ),
      );

      expect(subscription.nodes, hasLength(1));
    });

    test('защита памяти: отклоняет слишком много узлов', () async {
      final nodes = List.generate(
        201,
        (i) => validNode(id: 'node-$i'),
      );

      await expectLater(
        SubscriptionParser.parse(asJson(minimalSubscription(nodes: nodes))),
        throwsA(isA<SubscriptionParseException>()),
      );
    });

    test('парсит Base64-подписку с hysteria2://, vless:// и ss://', () async {
      final rawLinks = [
        'hysteria2://pass-1@mosk.example.com:8447?alpn=h3&obfs=salamander&obfs-password=secret&sni=germ.example.com#%F0%9F%87%A9%F0%9F%87%AA%20Germany',
        'vless://11111111-1111-1111-1111-111111111111@nl.example.com:443?security=reality&pbk=PubKey&sid=abcd&sni=www.microsoft.com&flow=xtls-rprx-vision#%F0%9F%87%B3%F0%9F%87%B1%20NL',
        'ss://${base64Encode(utf8.encode('2022-blake3-aes-256-gcm:ss-pass'))}@jp.example.com:8388#%F0%9F%87%AF%F0%9F%87%B5%20Tokyo',
      ].join('\n');
      final encoded = base64Encode(utf8.encode(rawLinks));

      final sub = await SubscriptionParser.parse(encoded);

      expect(sub.nodes, hasLength(3));
      expect(sub.nodes[0].name, '🇩🇪 Germany');
      expect(sub.nodes[0].country, 'DE');
      expect(sub.nodes[0].primaryAddress, 'mosk.example.com');
      expect(sub.nodes[0].protocols.single.type, 'hysteria2');
      expect(sub.nodes[0].protocols.single.port, 8447);
      expect(sub.nodes[0].protocols.single.obfuscation['type'], 'salamander');
      expect(
        sub.nodes[1].protocols.single.reality['public_key'],
        'PubKey',
      );
      expect(sub.nodes[2].protocols.single.type, 'shadowsocks');
    });

    test('URI-парсер не падает на IPv6-хостах, неэкранированном % и VLESS TLS',
        () async {
      final rawLinks = [
        'hysteria2://pass%raw@1.2.3.4:8443#100%Ready',
        'vless://11111111-1111-1111-1111-111111111111@[2001:db8::1]:443?security=tls&sni=tls.example.com&insecure=1#IPv6',
      ].join('\n');

      final sub = await SubscriptionParser.parse(rawLinks);

      expect(sub.nodes, hasLength(2));
      expect(sub.nodes[0].protocols.single.credentials['password'], 'pass%raw');
      expect(sub.nodes[0].name, '100%Ready');
      expect(sub.nodes[1].primaryAddress, '2001:db8::1');
      final serverNode = sub.nodes[1].toServerNode();
      expect(serverNode.config['tls_sni'], 'tls.example.com');
      expect(serverNode.config['tls_insecure'], isTrue);
    });
  });

  group('features.heavy_check_urls', () {
    test('читает адреса тяжёлой пробы из features', () async {
      final raw = minimalSubscription();
      raw['features'] = {
        'heavy_check_urls': [
          'https://probe.example/heavy?bytes=32768',
          'https://probe2.example/heavy',
        ],
      };

      final sub = await SubscriptionParser.parse(asJson(raw));

      expect(
        sub.heavyCheckUrls.map((u) => u.toString()),
        [
          'https://probe.example/heavy?bytes=32768',
          'https://probe2.example/heavy',
        ],
      );
    });

    test('мусор и дубли отбрасываются, не-https схемы не берутся', () async {
      final raw = minimalSubscription();
      raw['features'] = {
        'heavy_check_urls': [
          'https://probe.example/heavy',
          'https://probe.example/heavy',
          'ftp://probe.example/heavy',
          'not a url',
          '',
          42,
        ],
      };

      final sub = await SubscriptionParser.parse(asJson(raw));

      expect(sub.heavyCheckUrls, hasLength(1));
      expect(sub.heavyCheckUrls.single.host, 'probe.example');
    });

    test('подписка без блока — пустой список (тяжёлая проба не выполняется)',
        () async {
      final sub = await SubscriptionParser.parse(asJson(minimalSubscription()));

      expect(sub.heavyCheckUrls, isEmpty);
    });

    test('адреса переживают отбраковку узлов без протоколов', () async {
      final raw = minimalSubscription(
        nodes: [
          {'id': 'empty', 'name': 'Empty', 'protocols': <Object>[]},
          validNode(),
        ],
      );
      raw['features'] = {
        'heavy_check_urls': ['https://probe.example/heavy'],
      };

      final sub = await SubscriptionParser.parse(asJson(raw));

      expect(sub.nodes, hasLength(1));
      expect(sub.heavyCheckUrls, hasLength(1));
    });

    test('отбрасывает узлы, у которых все протоколы неподдерживаемые',
        () async {
      final raw = minimalSubscription(
        nodes: [
          {
            'id': 'socks-only',
            'name': 'SOCKS only',
            'domains': [
              {'address': 'socks.example.com', 'priority': 1},
            ],
            'protocols': [
              {'type': 'socks', 'port': 1080, 'priority': 1},
            ],
          },
          validNode(),
        ],
      );

      final sub = await SubscriptionParser.parse(asJson(raw));
      expect(sub.nodes.map((n) => n.id), ['nl-1']);

      final onlyUnsupported = minimalSubscription(
        nodes: [
          {
            'id': 'socks-only',
            'name': 'SOCKS only',
            'domains': [
              {'address': 'socks.example.com', 'priority': 1},
            ],
            'protocols': [
              {'type': 'socks', 'port': 1080, 'priority': 1},
            ],
          },
        ],
      );
      await expectLater(
        SubscriptionParser.parse(asJson(onlyUnsupported)),
        throwsA(
          isA<SubscriptionParseException>().having(
            (e) => e.kind,
            'kind',
            SubscriptionParseErrorKind.noNodes,
          ),
        ),
      );
    });

    test(
        'mieru-only узел отбрасывается, а в смешанном узле mieru не попадает ни в каналы, ни в кандидаты',
        () async {
      final onlyMieru = minimalSubscription(
        nodes: [
          {
            'id': 'mieru-only',
            'name': 'Mieru only',
            'domains': [
              {'address': 'mieru.example.com', 'priority': 1},
            ],
            'protocols': [
              {
                'type': 'mieru',
                'port': 8964,
                'username': 'u',
                'password': 'p',
                'priority': 1,
              },
            ],
          },
        ],
      );
      await expectLater(
        SubscriptionParser.parse(asJson(onlyMieru)),
        throwsA(
          isA<SubscriptionParseException>().having(
            (e) => e.kind,
            'kind',
            SubscriptionParseErrorKind.noNodes,
          ),
        ),
      );

      final mixedNode = validNode(id: 'mixed');
      final protocols = (mixedNode['protocols'] as List<dynamic>).cast<Map>();
      mixedNode['protocols'] = <Map<String, dynamic>>[
        {
          'type': 'mieru',
          'port': 8964,
          'username': 'u',
          'password': 'p',
          'priority': 0,
        },
        ...protocols.cast<Map<String, dynamic>>(),
      ];
      final raw = minimalSubscription(nodes: [mixedNode, validNode(id: 'ok')]);
      final sub = await SubscriptionParser.parse(asJson(raw));
      final mixed = sub.nodes.firstWhere((n) => n.id == 'mixed');

      expect(mixed.channels, isNotEmpty);
      expect(
        mixed.supportedProtocolTypes,
        isNot(contains(ProtocolType.mieru)),
      );
      expect(
        mixed.channels.map((c) => c.protocol),
        isNot(contains(ProtocolType.mieru)),
      );
      expect(
        mixed.toProtocolCandidates().map((s) => s.protocol),
        isNot(contains(ProtocolType.mieru)),
      );
      expect(
        mixed
            .toProtocolCandidates(preferred: ProtocolType.mieru)
            .first
            .protocol,
        isNot(ProtocolType.mieru),
      );
      final mieruProto = mixed.protocols.firstWhere(
        (p) => p.protocolType == ProtocolType.mieru,
      );
      expect(
        mixed.toServerNode(protocol: mieruProto).protocol,
        isNot(ProtocolType.mieru),
      );
      expect(
        mixed.toServerNode(channelKey: 'mieru').protocol,
        isNot(ProtocolType.mieru),
      );
      expect(mixed.bestProtocol?.protocolType, isNot(ProtocolType.mieru));
    });

    test('Base64 с не-UTF8 именем узла не ломает всю подписку', () async {
      final bytes = <int>[
        ...utf8.encode(
          'vless://11111111-1111-1111-1111-111111111111'
          '@ok.example.com:443#',
        ),
        0xcf,
        0xf0,
        0xff,
        0x41,
      ];

      final sub = await SubscriptionParser.parse(base64Encode(bytes));

      expect(sub.nodes, hasLength(1));
      expect(sub.nodes.single.primaryAddress, 'ok.example.com');
      expect(sub.nodes.single.name, contains('\uFFFD'));
    });

    test('список только неподдерживаемых или битых URI даёт noNodes', () async {
      for (final raw in [
        'ssr://aGVsbG8\nsocks://u:p@socks.example.com:1080#S',
        'vless://11111111-1111-1111-1111-111111111111'
            '@bad.example.com:70000#BadPort',
        base64Encode(utf8.encode('http://u:p@proxy.example.com:8080#H')),
      ]) {
        await expectLater(
          SubscriptionParser.parse(raw),
          throwsA(
            isA<SubscriptionParseException>().having(
              (e) => e.kind,
              'kind',
              SubscriptionParseErrorKind.noNodes,
            ),
          ),
        );
      }
    });
  });
}
