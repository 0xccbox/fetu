import 'dart:convert';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/subscription/services/uri_subscription_parser.dart';
import 'package:fetu/features/subscription/services/uri_trusttunnel_parser.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> _varint(int value) {
  if (value < 64) return [value];
  if (value < 16384) {
    return [(0x40 | (value >> 8)) & 0xff, value & 0xff];
  }
  return [
    0x80 | ((value >> 24) & 0x3f),
    (value >> 16) & 0xff,
    (value >> 8) & 0xff,
    value & 0xff,
  ];
}

List<int> _tlv(int tag, List<int> value) => [
      ..._varint(tag),
      ..._varint(value.length),
      ...value,
    ];

List<int> _tlvString(int tag, String value) => _tlv(tag, utf8.encode(value));

List<int> _tlvByte(int tag, int value) => _tlv(tag, [value]);

List<int> _tlvStringList(int tag, List<String> values) {
  final payload = <int>[];
  for (final value in values) {
    final bytes = utf8.encode(value);
    payload.addAll([..._varint(bytes.length), ...bytes]);
  }
  return _tlv(tag, payload);
}

String _link(List<int> tlv, {String? fragment}) {
  final payload = base64Url.encode(tlv).replaceAll('=', '');
  return 'tt://?$payload${fragment == null ? '' : '#$fragment'}';
}

List<int> _baseFields({
  int version = 1,
  String hostname = 'vpn.example.com',
  String address = '1.2.3.4:443',
  String username = 'premium',
  String password = 's3cretPass',
}) =>
    [
      ..._tlv(0x00, _varint(version)),
      ..._tlvString(0x01, hostname),
      ..._tlvString(0x02, address),
      ..._tlvString(0x05, username),
      ..._tlvString(0x06, password),
    ];

void main() {
  group('UriTrustTunnelParser (tt://)', () {
    test('разбирает v1 со всеми полями, сертификатом и DNS upstreams', () {
      final certA = [0x30, 0x03, 0x02, 0x01, 0x01];
      final certB = [0x30, 0x03, 0x02, 0x01, 0x02];
      final link = _link(
        [
          ..._baseFields(),
          ..._tlvString(0x02, '[2001:db8::1]:8443'),
          ..._tlvString(0x03, 'sni.example.org'),
          ..._tlvByte(0x04, 0),
          ..._tlvByte(0x07, 1),
          ..._tlv(0x08, [...certA, ...certB]),
          ..._tlvByte(0x09, 2),
          ..._tlvByte(0x0A, 1),
          ..._tlvString(0x0C, 'Германия'),
          ..._tlvStringList(0x0D, ['1.1.1.1', 'tls://dns.example.com']),
          ..._tlvString(0x0E, 'https://sub.example.com/tt'),
          ..._tlvByte(0x10, 3),
          ..._tlvString(0x7F, 'unknown-ignored'),
        ],
        fragment: 'fallback',
      );
      final node = UriTrustTunnelParser.parse(link)!;
      expect(node.name, 'Германия');
      expect(node.primaryAddress, '1.2.3.4');
      final protocol = node.protocols.single;
      expect(protocol.type, 'trusttunnel');
      expect(protocol.port, 443);
      expect(protocol.credentials['username'], 'premium');
      expect(protocol.credentials['password'], 's3cretPass');
      expect(protocol.credentials['tls_sni'], 'sni.example.org');
      expect(protocol.credentials['tls_insecure'], isTrue);
      expect(protocol.credentials['quic'], isTrue);
      expect(protocol.credentials['quic_congestion_control'], 'bbr');
      expect(protocol.credentials['utls_fingerprint'], 'firefox');
      expect(protocol.credentials['tls_fragment'], isTrue);
      expect(protocol.credentials['has_ipv6'], isFalse);
      expect(protocol.credentials['dns_upstreams'], [
        '1.1.1.1',
        'tls://dns.example.com',
      ]);
      expect(
        protocol.credentials['subscription_url'],
        'https://sub.example.com/tt',
      );
      final certs = protocol.credentials['certificate'] as List;
      expect(certs, hasLength(2));
      expect(certs.first, contains('-----BEGIN CERTIFICATE-----'));
      expect(certs.first, contains(base64.encode(certA)));
      expect(certs.last, contains(base64.encode(certB)));
    });

    test('использует первый адрес из повторяющихся TLV и IPv6', () {
      final link = _link([
        ..._baseFields(address: '[2001:db8::1]:443'),
        ..._tlvString(0x02, '5.6.7.8:443'),
      ]);
      final node = UriTrustTunnelParser.parse(link)!;
      expect(node.primaryAddress, '2001:db8::1');
      expect(node.protocols.single.port, 443);
    });

    test('по умолчанию http2, SNI из hostname и отпечаток chrome', () {
      final node = UriTrustTunnelParser.parse(
        _link(_baseFields(), fragment: 'DE%20Main'),
      )!;
      expect(node.name, 'DE Main');
      final c = node.protocols.single.credentials;
      expect(c['tls_sni'], 'vpn.example.com');
      expect(c['quic'], isNull);
      expect(c['utls_fingerprint'], 'chrome');
      expect(c['tls_insecure'], isNull);
    });

    test('tls_profile 5/6 отключает маскировку uTLS', () {
      for (final profile in [5, 6]) {
        final node = UriTrustTunnelParser.parse(
          _link([..._baseFields(), ..._tlvByte(0x10, profile)]),
        )!;
        expect(node.protocols.single.credentials['utls_fingerprint'], 'none');
      }
    });

    test('subscription-only v2 и неподдерживаемая версия отклоняются', () {
      final subscriptionOnly = _link([
        ..._tlv(0x00, _varint(2)),
        ..._tlvString(0x0E, 'https://sub.example.com/tt'),
      ]);
      expect(UriTrustTunnelParser.parse(subscriptionOnly), isNull);

      final futureVersion = _link([..._baseFields(version: 3)]);
      expect(UriTrustTunnelParser.parse(futureVersion), isNull);
    });

    test('битые ссылки отклоняются', () {
      expect(UriTrustTunnelParser.parse('tt://?'), isNull);
      expect(UriTrustTunnelParser.parse('tt://?not-base64!!!'), isNull);
      expect(UriTrustTunnelParser.parse(_link([0x01, 0x7f])), isNull);
      expect(
        UriTrustTunnelParser.parse(
          _link([
            ..._tlvString(0x01, 'vpn.example.com'),
            ..._tlvString(0x02, '1.2.3.4:443'),
            ..._tlvString(0x05, 'premium'),
          ]),
        ),
        isNull,
      );
      expect(
        UriTrustTunnelParser.parse(
          _link([
            ..._baseFields(),
            ..._tlvString(0x0E, 'http://insecure.example.com/tt'),
          ]),
        ),
        isNull,
      );
      expect(
        UriTrustTunnelParser.parse(
          _link([..._baseFields(), ..._tlvByte(0x10, 7)]),
        ),
        isNull,
      );
      expect(
        UriTrustTunnelParser.parse(
          _link([..._baseFields(), ..._tlvByte(0x09, 3)]),
        ),
        isNull,
      );
      expect(
        UriTrustTunnelParser.parse(
          _link([
            ..._baseFields(),
            ..._tlv(0x0D, [0x05, 0x41]),
          ]),
        ),
        isNull,
      );
    });

    test('интегрируется с UriSubscriptionParser и генератором sing-box', () {
      final link = _link([
        ..._baseFields(hostname: 'vpn.example.com', address: '203.0.113.5:443'),
        ..._tlvString(0x03, 'sni.example.com'),
        ..._tlvByte(0x09, 1),
      ]);
      final sub = UriSubscriptionParser.tryParse(link)!;
      final node = sub.nodes.single;
      expect(node.protocols.single.type, 'trusttunnel');
      final ServerNode server =
          node.toServerNode(protocol: node.protocols.single);
      expect(server.protocol, ProtocolType.trusttunnel);
      expect(SingBoxConfigGenerator.canGenerate(server), isTrue);
      final config = SingBoxConfigGenerator.generate(server);
      expect(config, contains('"type":"trusttunnel"'));
      expect(config, contains('"server_name":"sni.example.com"'));
      expect(config, contains('"username":"premium"'));
    });
  });
}
