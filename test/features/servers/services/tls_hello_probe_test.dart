import 'dart:typed_data';

import 'package:fetu/features/servers/services/tls_hello_probe.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';

void main() {
  test('buildMinimalTlsClientHello включает SNI, session_id и X25519 key_share',
      () {
    final key = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));
    final bytes = buildMinimalTlsClientHello(
      sni: 'example.com',
      x25519PublicKey: key,
    );
    expect(bytes.length, greaterThan(120));
    expect(bytes[0], 0x16);
    expect(bytes[1], 0x03);
    expect(bytes[2], 0x01);
    final recordLen = (bytes[3] << 8) | bytes[4];
    expect(recordLen, bytes.length - 5);
    expect(bytes[5], 0x01);
    // legacy_session_id длиной 32 байта (позиция 5+1+3+2+32 = 43).
    expect(bytes[43], 32);
    final payload = String.fromCharCodes(Uint8List.sublistView(bytes));
    expect(payload, contains('example.com'));
    // Расширение key_share (0x00, 0x33, 0x00, 0x26, 0x00, 0x24, 0x00, 0x1d, 0x00, 0x20).
    var hasKeyShare = false;
    for (var i = 0; i < bytes.length - 42; i++) {
      if (bytes[i] == 0x00 &&
          bytes[i + 1] == 0x33 &&
          bytes[i + 2] == 0x00 &&
          bytes[i + 3] == 0x26 &&
          bytes[i + 6] == 0x00 &&
          bytes[i + 7] == 0x1d &&
          bytes[i + 8] == 0x00 &&
          bytes[i + 9] == 0x20) {
        hasKeyShare = true;
        break;
      }
    }
    expect(hasKeyShare, isTrue);
  });

  test('normalizeProbeHost снимает квадратные скобки IPv6 и точку в конце', () {
    expect(normalizeProbeHost('[::1]'), '::1');
    expect(normalizeProbeHost('example.com.'), 'example.com');
  });

  test('extractServerProbeTargets пропускает UDP-only и различает SNI', () {
    final udp = SubscriptionNode.fromJson(udpOnlyNode());
    expect(extractServerProbeTargets(udp), isEmpty);

    const quicOnly = SubscriptionNode(
      id: 'quic-only',
      name: 'QUIC only',
      protocols: [
        NodeProtocol(
          type: 'trusttunnel',
          port: 443,
          credentials: {'username': 'u', 'password': 'p', 'quic': true},
        ),
        NodeProtocol(
          type: 'masque',
          port: 443,
          credentials: {
            'profile': 'standard',
            'vhttp': 'auto',
            'ip': '1.2.3.4',
          },
        ),
      ],
    );
    expect(extractServerProbeTargets(quicOnly), isEmpty);

    const node = SubscriptionNode(
      id: 'dual-sni',
      name: 'Dual',
      protocols: [
        NodeProtocol(
          type: 'vless',
          port: 443,
          priority: 1,
          address: 'edge.example',
          reality: {'server_name': 'a.example', 'public_key': 'pk'},
        ),
        NodeProtocol(
          type: 'trojan',
          port: 443,
          priority: 2,
          address: 'edge.example',
          credentials: {'sni': 'b.example', 'password': 'pw'},
        ),
      ],
    );
    final targets = extractServerProbeTargets(node);
    expect(targets.map((t) => t.sni).toList(), ['a.example', 'b.example']);
  });

  test('isTlsNodeProtocol уважает явный tls_enabled: false', () {
    const plain = NodeProtocol(
      type: 'vless',
      port: 443,
      credentials: {'tls_enabled': false, 'sni': 'stale.example'},
    );
    expect(isTlsNodeProtocol(plain), isFalse);
  });
}
