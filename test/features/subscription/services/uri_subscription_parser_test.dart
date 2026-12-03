import 'dart:convert';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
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
      expect(node.hasTcpFallback, isTrue);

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
          'vless://11111111-1111-1111-1111-111111111111@1.2.3.4:443?type=raw&security=reality&pbk=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA&sid=abcd&sni=www.microsoft.com&flow=xtls-rprx-vision#RealityVision';
      const rawXhttp =
          'vless://22222222-2222-2222-2222-222222222222@5.6.7.8:443?type=xhttp&security=reality&pbk=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA&sni=www.apple.com&fp=safari&path=%2Fxhttp&host=cdn.apple.com&fragment=1#RealityXHTTP';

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

      final xhttpConfig = jsonDecode(
        SingBoxConfigGenerator.generate(sub.nodes[1].toServerNode()),
      ) as Map<String, dynamic>;
      final xhttpProxy = (xhttpConfig['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .first;
      expect(xhttpProxy.containsKey('flow'), isFalse);
      expect(xhttpProxy['transport'], {
        'type': 'http',
        'path': '/xhttp',
        'host': ['cdn.apple.com'],
      });
      expect(
        (xhttpProxy['tls'] as Map<String, dynamic>)['utls'],
        {'enabled': true, 'fingerprint': 'safari'},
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
      expect(naiveProxy['type'], 'http');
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

    test('убирает flow=none и не навязывает Vision для обычного VLESS+TLS', () {
      const flowNoneReality =
          'vless://11111111-1111-1111-1111-111111111111@1.2.3.4:443?type=tcp&flow=none&security=reality&pbk=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA&sni=www.microsoft.com#NoFlowReality';
      const plainTls =
          'vless://22222222-2222-2222-2222-222222222222@1.2.3.5:443?type=tcp&security=tls&sni=cdn.example.com#PlainTls';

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
          'hy2://hy-pw@moscow.hisnlink.icu:8448?sni=riga.hisnlink.icu&obfs=salamander&obfs-password=sal&mport=40000-49999#%F0%9F%87%B1%F0%9F%87%BB%20%D0%9B%D0%B0%D1%82%D0%B2%D0%B8%D1%8F';
      const anytls =
          'anytls://any-pw@moscow.hisnlink.icu:8448?sni=riga.hisnlink.icu&fp=chrome#%F0%9F%87%B1%F0%9F%87%BB%20%D0%9B%D0%B0%D1%82%D0%B2%D0%B8%D1%8F%20%E2%80%A2%20TCP';

      final sub = UriSubscriptionParser.tryParse('$hy2\n$anytls');
      expect(sub, isNotNull);
      expect(sub!.nodes, hasLength(1));

      final node = sub.nodes.single;
      expect(node.name, '🇱🇻 Латвия');
      expect(node.country, 'LV');
      expect(node.hasTcpFallback, isTrue);
      expect(
        node.protocols.map((p) => p.type).toList(),
        ['hysteria2', 'anytls'],
      );
      expect(node.toProtocolCandidates().map((n) => n.protocol).toList(), [
        ProtocolType.hysteria2,
        ProtocolType.anytls,
      ]);
    });
  });
}
