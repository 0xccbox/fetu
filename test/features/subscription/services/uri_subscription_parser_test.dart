import 'dart:convert';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:fetu/features/subscription/services/uri_subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UriSubscriptionParser — основные протоколы', () {
    test('парсит anytls:// и генерирует валидный конфиг sing-box', () {
      const raw =
          'anytls://my-pass@de.example.com:8443/?sni=cdn.example.com&fp=firefox&alpn=h2,http/1.1&insecure=1&idle_session_check_interval=30s&idle_session_timeout=45s&min_idle_session=1#%F0%9F%87%A9%F0%9F%87%AA%20Frankfurt%20AnyTLS';

      final sub = UriSubscriptionParser.tryParse(raw);
      expect(sub, isNotNull);
      expect(sub!.nodes, hasLength(1));

      final node = sub.nodes.first;
      expect(node.country, 'DE');

      final serverNode = node.toServerNode();
      expect(serverNode.protocol, ProtocolType.anytls);

      final generated = jsonDecode(SingBoxConfigGenerator.generate(serverNode))
          as Map<String, dynamic>;
      final proxy = (generated['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;

      expect(proxy['type'], 'anytls');
      expect(proxy['server'], 'de.example.com');
      expect(proxy['server_port'], 8443);
      expect(proxy['password'], 'my-pass');
      expect(proxy['idle_session_check_interval'], '30s');
      expect(proxy['idle_session_timeout'], '45s');
      expect(proxy['min_idle_session'], 1);
      expect(proxy['tls'], {
        'enabled': true,
        'insecure': true,
        'server_name': 'cdn.example.com',
        'alpn': ['h2', 'http/1.1'],
        'utls': {'enabled': true, 'fingerprint': 'firefox'},
      });
    });

    test(
        'парсит vless:// Reality (raw/Vision, xhttp, сохраняет fp и ставит chrome по умолчанию)',
        () {
      const rawVision =
          'vless://11111111-1111-1111-1111-111111111111@192.0.2.1:443?type=raw&security=reality&pbk=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA&sid=abcd&sni=tls-a.example&flow=xtls-rprx-vision#RealityVision';
      const rawXhttp =
          'vless://22222222-2222-2222-2222-222222222222@198.51.100.1:443?type=xhttp&security=reality&pbk=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA&sni=tls-b.example&fp=safari&path=%2Fxhttp&host=cdn.example.com&fragment=1#RealityXHTTP';

      final sub = UriSubscriptionParser.tryParse('$rawVision\n$rawXhttp');
      expect(sub, isNotNull);
      expect(sub!.nodes, hasLength(2));

      final visionConfig = jsonDecode(
        SingBoxConfigGenerator.generate(sub.nodes[0].toServerNode()),
      ) as Map<String, dynamic>;
      final visionProxy = (visionConfig['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(visionProxy['type'], 'vless');
      expect(visionProxy['flow'], 'xtls-rprx-vision');
      expect(visionProxy.containsKey('transport'), isFalse);
      expect(
        (visionProxy['tls'] as Map<String, dynamic>)['utls'],
        {'enabled': true, 'fingerprint': 'chrome'},
      );

      final xhttpNode = sub.nodes[1].toServerNode();
      expect(xhttpNode.config['transport'], 'xhttp');
      expect(xhttpNode.config['path'], '/xhttp');
      expect(xhttpNode.config['utls_fingerprint'], 'safari');
      expect(xhttpNode.config['tls_fragment'], isTrue);
      expect(SingBoxConfigGenerator.canGenerate(xhttpNode), isTrue);
      final xhttpConfig = jsonDecode(
        SingBoxConfigGenerator.generate(xhttpNode),
      ) as Map<String, dynamic>;
      final xhttpProxy = (xhttpConfig['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(xhttpProxy.containsKey('flow'), isFalse);
      expect(
        (xhttpProxy['transport'] as Map<String, dynamic>)['type'],
        'xhttp',
      );
      expect(
        (xhttpProxy['transport'] as Map<String, dynamic>)['host'],
        'cdn.example.com',
      );
      expect((xhttpProxy['tls'] as Map<String, dynamic>)['fragment'], isTrue);
    });

    test(
        'парсит hy2:// с salamander и mport (port hopping), а также naive+https://',
        () {
      const hy2 =
          'hy2://hy-pass@nl.example.com:443?sni=nl.example.com&obfs=salamander&obfs-password=salpass&mport=20000-50000,8443&hop_interval=30s#NL-Hy2';
      const naive =
          'naive+https://nuser:npass@fi.example.com:443?sni=cdn.fi.example.com#FI-Naive';

      final encoded = base64Encode(utf8.encode('$hy2\n$naive'));
      final sub = UriSubscriptionParser.tryParse(encoded);
      expect(sub, isNotNull);
      expect(sub!.nodes, hasLength(2));

      final hy2Node = sub.nodes[0].toServerNode();
      expect(hy2Node.protocol, ProtocolType.hysteria2);
      final hy2Config = jsonDecode(SingBoxConfigGenerator.generate(hy2Node))
          as Map<String, dynamic>;
      final hy2Proxy = (hy2Config['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(hy2Proxy['server_ports'], ['20000:50000', '8443:8443']);
      expect(hy2Proxy['hop_interval'], '30s');
      expect(hy2Proxy['obfs'], {'type': 'salamander', 'password': 'salpass'});

      final naiveNode = sub.nodes[1].toServerNode();
      expect(naiveNode.protocol, ProtocolType.naive);
      final naiveConfig = jsonDecode(SingBoxConfigGenerator.generate(naiveNode))
          as Map<String, dynamic>;
      final naiveProxy = (naiveConfig['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(naiveProxy['type'], 'naive');
      expect(naiveProxy['username'], 'nuser');
      expect(naiveProxy['password'], 'npass');
    });

    test('не ломает percent-encoded двоеточие в naive+https://', () {
      const raw =
          'naive+https://user%3Aname:p%40ss%3A1@fi.example.com:443?sni=fi.example.com#EncodedNaive';
      final sub = UriSubscriptionParser.tryParse(raw)!;
      final naiveConfig = jsonDecode(
        SingBoxConfigGenerator.generate(sub.nodes.single.toServerNode()),
      ) as Map<String, dynamic>;
      final proxy = (naiveConfig['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;

      expect(proxy['username'], 'user:name');
      expect(proxy['password'], 'p@ss:1');
    });

    test(
        'vless:// XHTTP с mode/extra/key_share/client_version/record_fragment и naive QUIC',
        () {
      final extra = Uri.encodeComponent(
        jsonEncode({
          'xPaddingBytes': '150-350',
          'noGRPCHeader': true,
          'xmux': {'maxConnections': '2-4'},
        }),
      );
      final raw = [
        'vless://11111111-1111-1111-1111-111111111111@xhttp.example.com:443'
            '?type=xhttp&mode=packet-up&path=%2Fx&host=cdn.example.com'
            '&security=reality&pbk=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA'
            '&key_share=hybrid&client_version=26.3.27&record_fragment=1&extra=$extra#XHTTP2',
        'naive+https://nu:np@naive.example.com:8443?sni=cdn.naive.example&fp=chrome_155&quic=1&insecure_concurrency=2#NaiveQ',
      ].join('\n');

      final sub = UriSubscriptionParser.tryParse(raw)!;
      expect(sub.nodes, hasLength(2));

      final xhttpCfg = jsonDecode(
        SingBoxConfigGenerator.generate(sub.nodes[0].toServerNode()),
      ) as Map<String, dynamic>;
      final xhttpOut = (xhttpCfg['outbounds'] as List).first as Map;
      final tr = xhttpOut['transport'] as Map;
      expect(tr['type'], 'xhttp');
      expect(tr['mode'], 'packet-up');
      expect(tr['x_padding_bytes'], '150-350');
      expect(tr['no_grpc_header'], isTrue);
      expect(tr['xmux'], {'max_connections': '2-4'});
      final tls = xhttpOut['tls'] as Map;
      expect(tls['record_fragment'], isTrue);
      expect((tls['reality'] as Map)['key_share'], 'hybrid');
      expect((tls['reality'] as Map)['client_version'], '26.3.27');

      final naiveServer = sub.nodes[1].toServerNode();
      expect(naiveServer.config['utls_fingerprint'], 'chrome_155');

      final naiveCfg = jsonDecode(
        SingBoxConfigGenerator.generate(naiveServer),
      ) as Map<String, dynamic>;
      final naiveOut = (naiveCfg['outbounds'] as List).first as Map;
      expect(naiveOut['type'], 'naive');
      expect(naiveOut['quic'], isTrue);
      expect(naiveOut['insecure_concurrency'], 2);
      expect(naiveOut['tls'], {
        'enabled': true,
        'server_name': 'cdn.naive.example',
      });
    });

    test('hy2: параметры, склеенные без &, не теряют obfs и obfs-password', () {
      // Некорректная строка: `obfs=salamander` склеен с `obfs-password=…`
      // без разделителя `&` — раньше пароль обфускации терялся молча.
      const raw =
          'hysteria2://glued-pass@ru.example.com:443?sni=ru.example.com&obfs=salamanderobfs-password=gluedsecret&insecure=1#RU-Glued';

      final sub = UriSubscriptionParser.tryParse(raw)!;
      expect(sub.nodes, hasLength(1));

      final node = sub.nodes.single.toServerNode();
      expect(node.protocol, ProtocolType.hysteria2);
      final config = jsonDecode(SingBoxConfigGenerator.generate(node))
          as Map<String, dynamic>;
      final proxy = (config['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(proxy['obfs'], {'type': 'salamander', 'password': 'gluedsecret'});
      expect((proxy['tls'] as Map<String, dynamic>)['insecure'], isTrue);
    });

    test('убирает flow=none и не навязывает Vision для обычного VLESS+TLS', () {
      const flowNoneReality =
          'vless://11111111-1111-1111-1111-111111111111@192.0.2.1:443?type=tcp&flow=none&security=reality&pbk=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA&sni=tls-a.example#NoFlowReality';
      const plainTls =
          'vless://22222222-2222-2222-2222-222222222222@192.0.2.2:443?type=tcp&security=tls&sni=cdn.example.com#PlainTls';

      final sub =
          UriSubscriptionParser.tryParse('$flowNoneReality\n$plainTls')!;
      final firstJson = jsonDecode(
        SingBoxConfigGenerator.generate(sub.nodes[0].toServerNode()),
      ) as Map<String, dynamic>;
      final firstProxy = (firstJson['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      final secondJson = jsonDecode(
        SingBoxConfigGenerator.generate(sub.nodes[1].toServerNode()),
      ) as Map<String, dynamic>;
      final secondProxy = (secondJson['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;

      expect(firstProxy.containsKey('flow'), isFalse);
      expect(secondProxy.containsKey('flow'), isFalse);
    });

    test(
        'пропускает пустой salamander и невалидные mport, нормализует таймеры без единиц',
        () {
      const hy2 =
          'hy2://pw@nl.example.com:443?obfs=salamander&mport=20000-70000,500-100,20000-20010&hop_interval=30#Hy2Edge';
      const anytls =
          'anytls://pw@de.example.com:443?idle_session_check_interval=30&idle_session_timeout=45#AnyTlsEdge';

      final sub = UriSubscriptionParser.tryParse('$hy2\n$anytls')!;
      final hy2Json = jsonDecode(
        SingBoxConfigGenerator.generate(sub.nodes[0].toServerNode()),
      ) as Map<String, dynamic>;
      final hy2Proxy = (hy2Json['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      final anyTlsJson = jsonDecode(
        SingBoxConfigGenerator.generate(sub.nodes[1].toServerNode()),
      ) as Map<String, dynamic>;
      final anyTlsProxy = (anyTlsJson['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;

      expect(hy2Proxy.containsKey('obfs'), isFalse);
      expect(hy2Proxy['server_ports'], ['20000:20010']);
      expect(hy2Proxy['hop_interval'], '30s');
      expect(anyTlsProxy['idle_session_check_interval'], '30s');
      expect(anyTlsProxy['idle_session_timeout'], '45s');
    });

    test('объединяет hy2:// и anytls:// одного узла (с суффиксом • TCP)', () {
      const hy2 =
          'hy2://hy-pw@node-a.example:8448?sni=tls-a.example&obfs=salamander&obfs-password=sal&mport=40000-49999#%F0%9F%87%A8%F0%9F%87%A6%20%D0%A3%D0%B7%D0%B5%D0%BB%20%D0%90';
      const anytls =
          'anytls://any-pw@node-a.example:8448?sni=tls-a.example&fp=chrome#%F0%9F%87%A8%F0%9F%87%A6%20%D0%A3%D0%B7%D0%B5%D0%BB%20%D0%90%20%E2%80%A2%20TCP';

      final sub = UriSubscriptionParser.tryParse('$hy2\n$anytls');
      expect(sub, isNotNull);
      expect(sub!.nodes, hasLength(1));

      final node = sub.nodes.single;
      expect(node.name, '🇨🇦 Узел А');
      expect(node.country, 'CA');
      expect(
        node.protocols.map((p) => p.type).toList(),
        ['hysteria2', 'anytls'],
      );
      expect(node.toProtocolCandidates().map((n) => n.protocol).toList(), [
        ProtocolType.hysteria2,
        ProtocolType.anytls,
      ]);
    });

    test('объединяет Reality с другими протоколами того же узла', () {
      final name = Uri.encodeComponent('🇨🇦 Узел А');
      final realityName = Uri.encodeComponent('🇨🇦 Узел А • REALITY');
      final hy2 = 'hy2://test@node-a.example:8443#$name';
      final anytls = 'anytls://test@node-a.example:8443#$name';
      final vless = 'vless://11111111-1111-1111-1111-111111111111'
          '@node-a.example:443?security=reality&pbk=test#$realityName';
      for (final lines in [
        [hy2, anytls, vless],
        [vless, anytls, hy2],
      ]) {
        final nodes = UriSubscriptionParser.tryParse(lines.join('\n'))!.nodes;
        expect(nodes, hasLength(1));
        final node = nodes.single;
        expect(node.name, '🇨🇦 Узел А');
        expect(
          node.supportedProtocolTypes,
          unorderedEquals([
            ProtocolType.hysteria2,
            ProtocolType.anytls,
            ProtocolType.vlessReality,
          ]),
        );
        final candidates = node.toProtocolCandidates(
          preferred: ProtocolType.vlessReality,
        );
        expect(candidates.first.protocol, ProtocolType.vlessReality);
        expect(candidates.first.config['port'], 443);
      }
    });

    test('сохраняет обычный VLESS и Reality как разные каналы', () {
      final name = Uri.encodeComponent('Sample Node');
      final realityName = Uri.encodeComponent('Sample Node • VLESS Reality');
      const user = '11111111-1111-1111-1111-111111111111';
      final plain = 'vless://$user@node-a.example:8443#$name';
      final reality = 'vless://$user@node-a.example:443'
          '?security=reality&pbk=test#$realityName';
      final node =
          UriSubscriptionParser.tryParse('$plain\n$reality')!.nodes.single;
      expect(
        node.supportedProtocolTypes,
        unorderedEquals([
          ProtocolType.vless,
          ProtocolType.vlessReality,
        ]),
      );
    });

    test('не объединяет одноимённые узлы на разных адресах', () {
      final name = Uri.encodeComponent('🇨🇦 Узел А');
      final realityName = Uri.encodeComponent('🇨🇦 Узел А • REALITY');
      final hy2 = 'hy2://test@node-a.example:8443#$name';
      final vless = 'vless://11111111-1111-1111-1111-111111111111'
          '@node-b.example:443?security=reality&pbk=test#$realityName';
      final nodes = UriSubscriptionParser.tryParse('$hy2\n$vless')!.nodes;
      expect(nodes, hasLength(2));
      expect(nodes.last.name, '🇨🇦 Узел А • REALITY');
    });
  });

  group('UriSubscriptionParser — стабильная идентичность узлов', () {
    const hy2 =
        'hy2://hy-pw@node-a.example:8448?sni=tls-a.example#%F0%9F%87%A8%F0%9F%87%A6%20Sample%20Node';
    const anytls =
        'anytls://any-pw@node-a.example:8448?sni=tls-a.example#%F0%9F%87%A8%F0%9F%87%A6%20Sample%20Node%20%E2%80%A2%20TCP';
    const vless =
        'vless://11111111-1111-1111-1111-111111111111@192.0.2.1:443?type=raw&security=reality&pbk=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA&sni=tls-a.example#%F0%9F%87%A9%F0%9F%87%AA%20Germany';

    test('перестановка строк не меняет id узлов', () {
      final first = UriSubscriptionParser.tryParse('$hy2\n$vless')!;
      final second = UriSubscriptionParser.tryParse('$vless\n$hy2')!;

      final firstIds = first.nodes.map((n) => n.id).toSet();
      final secondIds = second.nodes.map((n) => n.id).toSet();
      expect(firstIds, secondIds);
      // Один сервер (hy2+anytls) склеен, отдельный vless — свой узел.
      expect(first.nodes, hasLength(2));
    });

    test('id не содержит адрес сервера открытым текстом', () {
      final sub = UriSubscriptionParser.tryParse(hy2)!;
      final id = sub.nodes.single.id;
      expect(id, isNot(contains('node-a')));
      expect(id, isNot(contains('example')));
      expect(id, startsWith('hysteria2-'));
    });

    test('один и тот же host:port:type под разными именами сливается', () {
      const a =
          'hy2://pw1@de.example.com:443?sni=de.example.com#%F0%9F%87%A9%F0%9F%87%AA%20Germany';
      const b =
          'hy2://pw2@de.example.com:443?sni=de.example.com#%F0%9F%87%A9%F0%9F%87%AA%20Germany%20Backup';

      final sub = UriSubscriptionParser.tryParse('$a\n$b');
      expect(sub, isNotNull);
      expect(sub!.nodes, hasLength(1));
      expect(sub.nodes.single.protocols, hasLength(1));
    });

    test('слияние по id и по имени конфлюэнтно при любом порядке строк', () {
      // hy2 под разными именами (одинаковый id) + anytls с тем же именем,
      // что и второй hy2 (группировка по host+имени).
      const x =
          'hy2://pw1@de.example.com:443?sni=de.example.com#%F0%9F%87%A9%F0%9F%87%AA%20Alpha';
      const y =
          'hy2://pw2@de.example.com:443?sni=de.example.com#%F0%9F%87%A9%F0%9F%87%AA%20Beta';
      const z =
          'anytls://pw3@de.example.com:8443?sni=de.example.com#%F0%9F%87%A9%F0%9F%87%AA%20Beta';

      String profile(List<SubscriptionNode> nodes) => [
            for (final node in nodes)
              '${node.id}:'
                  '${(node.protocols.map((p) => p.type).toList()..sort()).join(',')}',
          ].join(';');

      final orders = [
        [x, y, z],
        [x, z, y],
        [y, x, z],
        [y, z, x],
        [z, x, y],
        [z, y, x],
      ];
      final profiles = {
        for (final order in orders)
          order.join('|'):
              profile(UriSubscriptionParser.tryParse(order.join('\n'))!.nodes),
      };
      expect(
        profiles.values.toSet().length,
        1,
        reason: 'все порядки дают один профиль',
      );
      final only = profiles.values.first;
      // Один узел: hy2 и anytls одного сервера склеены, TCP-канал сохранён.
      expect(only, contains('hysteria2'));
      expect(only, contains('anytls'));
      expect(only.split(';').length, 1);
    });

    test('изменение порядка строк не ломает id после обновления подписки', () {
      final before = UriSubscriptionParser.tryParse('$hy2\n$anytls\n$vless')!;

      // Обновление: vless переехал в начало, anytls поменялся местами с hy2.
      final after = UriSubscriptionParser.tryParse('$vless\n$anytls\n$hy2')!;

      String keyOf(SubscriptionNode n) => '${n.id}:${n.name}';
      final beforeKeys = before.nodes.map(keyOf).toSet();
      final afterKeys = after.nodes.map(keyOf).toSet();
      expect(afterKeys, beforeKeys);
    });
  });
}
