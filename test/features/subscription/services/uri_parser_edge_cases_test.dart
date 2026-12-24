import 'dart:convert';

import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

const _uuid = '11111111-1111-1111-1111-111111111111';
final _wgKey = '${'A' * 43}=';

String _vmessJson(int port) => base64Encode(
      utf8.encode(
        jsonEncode({
          'v': '2',
          'ps': 'VM',
          'add': 'vm-bad.example.com',
          'port': port,
          'id': _uuid,
          'aid': '0',
          'net': 'ws',
          'path': '/',
        }),
      ),
    );

void main() {
  test(
      'строки с портом вне диапазона 1..65535 отбрасываются, а не ломают конфиг',
      () async {
    final ssBad = 'ss://${base64Encode(utf8.encode('aes-256-gcm:pw'))}'
        '@ss-bad.example.com:70000#SSBad';
    final shadowTlsBad = 'ss://${base64Encode(utf8.encode('aes-256-gcm:pw'))}'
        '@stls-bad.example.com:443?plugin='
        '${Uri.encodeComponent('shadow-tls;host=www.example.com;password=p;version=3;port=70000')}'
        '#StlsBad';
    final lines = [
      'hysteria2://pw@hy-bad.example.com:70000#HYBad',
      'vless://$_uuid@vless-bad.example.com:70000?security=tls#VLBad',
      'anytls://pw@any-bad.example.com:70000#AnyBad',
      'naive+https://u:p@naive-bad.example.com:70000#NaiveBad',
      'trojan://pw@trojan-bad.example.com:70000#TrojanBad',
      'tuic://$_uuid:pw@tuic-bad.example.com:70000#TuicBad',
      'vmess://${_vmessJson(70000)}',
      'vmess://$_uuid@vmess-uri-bad.example.com:70000#VmessUriBad',
      'wireguard://$_wgKey@wg-bad.example.com:70000'
          '?publickey=${Uri.encodeComponent(_wgKey)}#WGBad',
      ssBad,
      shadowTlsBad,
      'vless://$_uuid@ok.example.com:443?security=tls#OK',
    ];

    final sub = await SubscriptionParser.parse(lines.join('\n'));

    expect(sub.nodes, hasLength(1));
    expect(sub.nodes.single.name, 'OK');
    expect(sub.nodes.single.protocols.single.port, 443);
  });

  test('WireGuard по IPv6 без порта использует порт по умолчанию 51820',
      () async {
    final withoutPort = await SubscriptionParser.parse(
      'wireguard://$_wgKey@[2001:db8::1]'
      '?publickey=${Uri.encodeComponent(_wgKey)}#WG6',
    );
    final node = withoutPort.nodes.single;
    expect(node.primaryAddress, '2001:db8::1');
    expect(node.protocols.single.port, 51820);

    final withPort = await SubscriptionParser.parse(
      'wireguard://$_wgKey@[2001:db8::1]:9443'
      '?publickey=${Uri.encodeComponent(_wgKey)}#WG6Port',
    );
    expect(withPort.nodes.single.primaryAddress, '2001:db8::1');
    expect(withPort.nodes.single.protocols.single.port, 9443);
  });

  test('WireGuard с битым IPv6 в скобках отбрасывается', () async {
    final lines = [
      'wireguard://$_wgKey@[2001:db8::gg]:51820'
          '?publickey=${Uri.encodeComponent(_wgKey)}#BadPort',
      'wireguard://$_wgKey@[2001:db8::gg]'
          '?publickey=${Uri.encodeComponent(_wgKey)}#BadNoPort',
      'wireguard://$_wgKey@[not-ip]:51820'
          '?publickey=${Uri.encodeComponent(_wgKey)}#BadHost',
      'wireguard://$_wgKey@[2001:db8::1]:51820'
          '?publickey=${Uri.encodeComponent(_wgKey)}#Good',
    ];

    final sub = await SubscriptionParser.parse(lines.join('\n'));

    expect(sub.nodes.map((n) => n.name), ['Good']);
    expect(sub.nodes.single.primaryAddress, '2001:db8::1');
  });

  test('Base64 URL-safe без паддинга и с переносами строк разбирается',
      () async {
    const link = 'vless://$_uuid@ok.example.com:443?security=tls#OK';
    final encoded = base64Url
        .encode(utf8.encode(link))
        .replaceAll('=', '')
        .replaceAllMapped(RegExp('.{1,20}'), (m) => '${m[0]}\r\n');

    final sub = await SubscriptionParser.parse('  $encoded  ');

    expect(sub.nodes.single.name, 'OK');
    expect(sub.nodes.single.primaryAddress, 'ok.example.com');
  });
}
