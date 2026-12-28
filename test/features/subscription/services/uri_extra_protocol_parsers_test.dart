import 'dart:convert';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

const _uuid = '11111111-1111-1111-1111-111111111111';
final _key1 = '${'A' * 40}/+B=';
final _key2 = '${'C' * 43}=';

String _b64(String text) =>
    base64.encode(utf8.encode(text)).replaceAll('=', '');

Future<SubscriptionNode> _single(String line) async {
  final sub = await SubscriptionParser.parse(line);
  expect(sub.nodes, hasLength(1));
  return sub.nodes.first;
}

Map<String, dynamic> _config(SubscriptionNode node, {ServerNode? relay}) =>
    jsonDecode(
      SingBoxConfigGenerator.generate(node.toServerNode(), relayNode: relay),
    ) as Map<String, dynamic>;

Map<String, dynamic> _m(Object? value) => value! as Map<String, dynamic>;

Map<String, dynamic> _proxy(Map<String, dynamic> config) =>
    (config['outbounds'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((o) => o['tag'] == 'proxy');

void main() {
  group('VMess', () {
    test('base64-JSON (v2rayN): WS + TLS', () async {
      final json = jsonEncode({
        'v': '2',
        'ps': '🇩🇪 DE VMess',
        'add': 'vm.example.com',
        'port': '443',
        'id': _uuid,
        'aid': '0',
        'scy': 'auto',
        'net': 'ws',
        'host': 'cdn.example.com',
        'path': '/ws',
        'tls': 'tls',
      });
      final node = await _single('vmess://${base64.encode(utf8.encode(json))}');

      expect(node.name, '🇩🇪 DE VMess');
      expect(node.country, 'DE');
      expect(node.bestProtocol!.protocolType, ProtocolType.vmess);

      final out = _proxy(_config(node));
      expect(out['type'], 'vmess');
      expect(out['uuid'], _uuid);
      expect(out['server_port'], 443);
      expect(_m(out['transport'])['type'], 'ws');
      expect(_m(out['transport'])['path'], '/ws');
      expect(_m(_m(out['transport'])['headers'])['Host'], 'cdn.example.com');
      // SNI берётся из host, если sni не задан.
      expect(_m(out['tls'])['server_name'], 'cdn.example.com');
    });

    test('URI-форма uuid@host:port без TLS', () async {
      final node = await _single(
        'vmess://$_uuid@1.2.3.4:8080?encryption=auto&type=tcp&security=none#Plain',
      );
      final out = _proxy(_config(node));
      expect(out['type'], 'vmess');
      expect(out.containsKey('tls'), isFalse);
      expect(out.containsKey('transport'), isFalse);
    });

    test('mKCP не поддерживается: строка пропускается', () async {
      final json = jsonEncode({
        'add': 'a.example.com',
        'port': 1,
        'id': _uuid,
        'net': 'kcp',
      });
      const ok = 'vless://$_uuid@1.2.3.4:443?security=none#ok';
      final sub = await SubscriptionParser.parse(
        'vmess://${base64.encode(utf8.encode(json))}\n$ok',
      );
      expect(sub.nodes, hasLength(1));
      expect(sub.nodes.first.bestProtocol!.type, 'vless');
    });
  });

  group('TUIC', () {
    test('tuic:// даёт QUIC-outbound с h3 по умолчанию', () async {
      final node = await _single(
        'tuic://$_uuid:pa%40ss@tuic.example.com:4443'
        '?congestion_control=cubic&udp_relay_mode=quic&sni=tuic.example.com'
        '&allow_insecure=1#TUIC',
      );
      expect(node.bestProtocol!.protocolType, ProtocolType.tuic);

      final out = _proxy(_config(node));
      expect(out['type'], 'tuic');
      expect(out['uuid'], _uuid);
      expect(out['password'], 'pa@ss');
      expect(out['congestion_control'], 'cubic');
      expect(out['udp_relay_mode'], 'quic');
      expect(_m(out['tls'])['alpn'], ['h3']);
      expect(_m(out['tls'])['insecure'], isTrue);
      expect(_m(out['tls'])['server_name'], 'tuic.example.com');
    });

    test('без пароля ссылка отбрасывается', () async {
      await expectLater(
        SubscriptionParser.parse('tuic://$_uuid@tuic.example.com:443#bad'),
        throwsA(isA<SubscriptionParseException>()),
      );
    });
  });

  group('WireGuard', () {
    test('wireguard:// с ключами, содержащими / и +', () async {
      final node = await _single(
        'wireguard://$_key1@wg.example.com:51820'
        '?publickey=${Uri.encodeComponent(_key2)}'
        '&address=10.7.0.2,fd00::2&mtu=1280&reserved=1,2,3#WG',
      );
      expect(node.bestProtocol!.protocolType, ProtocolType.wireguard);

      final config = _config(node);
      final endpoint = (config['endpoints'] as List).single as Map;
      expect(endpoint['type'], 'wireguard');
      expect(endpoint['tag'], 'proxy');
      expect(endpoint['private_key'], _key1);
      expect(endpoint['address'], ['10.7.0.2/32', 'fd00::2/128']);
      expect(endpoint['mtu'], 1280);
      final peer = (endpoint['peers'] as List).single as Map;
      expect(peer['public_key'], _key2);
      expect(peer['port'], 51820);
      expect(peer['reserved'], [1, 2, 3]);
    });

    test('base64url-ключи без паддинга принимаются и канонизируются (A34)',
        () async {
      // 32 байта: 0xFB, 0xFF, ... дают в base64 символы + и /.
      final rawPrivate = base64Url
          .encode(List<int>.generate(32, (i) => (i * 37 + 251) & 0xff))
          .replaceAll('=', '');
      final rawPublic = base64Url
          .encode(List<int>.generate(32, (i) => (i * 53 + 17) & 0xff))
          .replaceAll('=', '');
      expect(rawPrivate.length, 43);
      expect(rawPrivate.contains('-') || rawPrivate.contains('_'), isTrue);

      final node = await _single(
        'wireguard://$rawPrivate@wg.example.com:51820'
        '?publickey=$rawPublic#URL',
      );

      final config = _config(node);
      final endpoint = (config['endpoints'] as List).single as Map;
      final peer = (endpoint['peers'] as List).single as Map;
      expect(endpoint['private_key'], isNot(rawPrivate));
      expect(base64Decode(endpoint['private_key'] as String), hasLength(32));
      expect(base64Decode(peer['public_key'] as String), hasLength(32));
    });

    test('ключ неверной длины или неверный алфавит отклоняется', () async {
      for (final bad in ['short', '${'A' * 42}==', '!' * 43]) {
        await expectLater(
          SubscriptionParser.parse(
            'wireguard://$bad@wg.example.com:51820?publickey=$_key2#bad',
          ),
          throwsA(isA<SubscriptionParseException>()),
          reason: bad,
        );
      }
    });

    test('некорректный ключ — строка отбрасывается', () async {
      await expectLater(
        SubscriptionParser.parse(
          'wireguard://short@wg.example.com:51820?publickey=short#bad',
        ),
        throwsA(isA<SubscriptionParseException>()),
      );
    });

    test('awg:// и wireguard с AWG 2.0/3.x параметрами → AmneziaWG endpoint',
        () async {
      final node = await _single(
        'awg://$_key1@awg.example.com:51820'
        '?publickey=${Uri.encodeComponent(_key2)}'
        '&jc=4&jmin=40&jmax=70&s1=15&s2=20&s3=12&s4=18'
        '&h1=100-200&h2=300&i1=${Uri.encodeComponent('<b 0x0102>')}'
        '&random_trailers=1&disable_cookies=1&persistent_keepalive_interval=15-25#AWG',
      );
      expect(node.bestProtocol!.protocolType, ProtocolType.amneziaWg);

      final config = _config(node);
      final endpoint = (config['endpoints'] as List).single as Map;
      expect(endpoint['type'], 'wireguard');
      expect(endpoint['jc'], 4);
      expect(endpoint['s3'], 12);
      expect(endpoint['h1'], '100-200');
      expect(endpoint['h2'], 300);
      expect(endpoint['i1'], '<b 0x0102>');
      expect(endpoint['random_trailers'], isTrue);
      expect(endpoint['disable_cookies'], isTrue);
      final peer = (endpoint['peers'] as List).single as Map;
      expect(peer['persistent_keepalive_interval'], '15-25');
    });
  });

  group('ShadowTLS', () {
    String ssLink(String query) =>
        'ss://${_b64('aes-128-gcm:sspass')}@stls.example.com:443?$query#STLS';

    test('ss + SIP003-плагин shadow-tls → два outbound (SS поверх ShadowTLS)',
        () async {
      final node = await _single(
        ssLink(
          'plugin=${Uri.encodeComponent('shadow-tls;host=www.microsoft.com;password=tlspass;version=3')}',
        ),
      );
      expect(node.bestProtocol!.protocolType, ProtocolType.shadowTls);

      final outbounds =
          (_config(node)['outbounds'] as List).cast<Map<String, dynamic>>();
      final ss = outbounds.firstWhere((o) => o['tag'] == 'proxy');
      final stls = outbounds.firstWhere((o) => o['type'] == 'shadowtls');
      expect(ss['type'], 'shadowsocks');
      expect(ss['detour'], stls['tag']);
      expect(ss['method'], 'aes-128-gcm');
      expect(ss['password'], 'sspass');
      expect(stls['version'], 3);
      expect(stls['password'], 'tlspass');
      expect(_m(stls['tls'])['server_name'], 'www.microsoft.com');
      expect(_m(_m(stls['tls'])['utls'])['fingerprint'], 'chrome');
    });

    test('Shadowrocket-форма shadow-tls=<base64 json>', () async {
      final blob = _b64(
        jsonEncode({
          'version': '3',
          'password': 'tlspass',
          'host': 'www.apple.com',
        }),
      );
      final node = await _single(ssLink('shadow-tls=$blob'));
      expect(node.bestProtocol!.protocolType, ProtocolType.shadowTls);
    });

    test('ShadowTLS поверх каскадного узла: detour = relay', () async {
      final node = await _single(
        ssLink(
          'plugin=${Uri.encodeComponent('shadow-tls;host=a.com;password=p;version=3')}',
        ),
      );
      final relay =
          (await _single('vless://$_uuid@5.6.7.8:443?security=none#r'))
              .toServerNode();
      final outbounds = (_config(node, relay: relay)['outbounds'] as List)
          .cast<Map<String, dynamic>>();
      final stls = outbounds.firstWhere((o) => o['type'] == 'shadowtls');
      expect(stls['detour'], 'relay');
      expect(outbounds.any((o) => o['tag'] == 'relay'), isTrue);
    });

    test('v3 без пароля ShadowTLS отбрасывается; обычный ss не затронут',
        () async {
      final sub = await SubscriptionParser.parse(
        '${ssLink('plugin=${Uri.encodeComponent('shadow-tls;host=a.com;version=3')}')}\n'
        'ss://${_b64('aes-128-gcm:plain')}@plain.example.com:8388#Plain',
      );
      expect(sub.nodes, hasLength(1));
      expect(sub.nodes.first.bestProtocol!.type, 'shadowsocks');
    });
  });

  test('смешанная подписка: Reality + VMess + TUIC + WG в одной выдаче',
      () async {
    final vmessJson = jsonEncode({
      'add': 'vm.example.com',
      'port': 443,
      'id': _uuid,
      'net': 'tcp',
    });
    final sub = await SubscriptionParser.parse(
      [
        'vless://$_uuid@1.1.1.1:443?type=tcp&security=reality&pbk=${'A' * 43}&sni=a.com&flow=xtls-rprx-vision#Reality',
        'vmess://${base64.encode(utf8.encode(vmessJson))}',
        'tuic://$_uuid:pw@2.2.2.2:443#TUIC',
        'wireguard://$_key1@3.3.3.3:51820?publickey=${Uri.encodeComponent(_key2)}#WG',
      ].join('\n'),
    );
    final types = [for (final n in sub.nodes) n.bestProtocol!.protocolType];
    expect(
      types,
      containsAll([
        ProtocolType.vlessReality,
        ProtocolType.vmess,
        ProtocolType.tuic,
        ProtocolType.wireguard,
      ]),
    );
  });
}
