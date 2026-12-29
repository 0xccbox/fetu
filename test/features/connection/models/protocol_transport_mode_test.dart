import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProtocolType — эффективный TCP/UDP-транспорт профиля', () {
    test('TrustTunnel: h2 — TCP, quic/upstream http3 — UDP-only', () {
      expect(
        ProtocolType.trusttunnel.supportsTcpForConfig(const {'port': 443}),
        isTrue,
      );
      expect(
        ProtocolType.trusttunnel.isUdpOnlyForConfig(const {'port': 443}),
        isFalse,
      );
      for (final config in [
        const {'port': 443, 'quic': true},
        const {'port': 443, 'upstream_protocol': 2},
        const {'port': 443, 'upstream_protocol': 'http3'},
      ]) {
        expect(
          ProtocolType.trusttunnel.supportsTcpForConfig(config),
          isFalse,
          reason: '$config',
        );
        expect(ProtocolType.trusttunnel.isUdpOnlyForConfig(config), isTrue);
      }
    });

    test('MASQUE: standard и h3 — UDP-only, auto/h2 — TCP-capable', () {
      expect(
        ProtocolType.masque.supportsTcpForConfig(
          const {'profile': 'standard', 'vhttp': 'auto'},
        ),
        isFalse,
      );
      expect(
        ProtocolType.masque.supportsTcpForConfig(
          const {'profile': 'standard', 'vhttp': 'h3'},
        ),
        isFalse,
      );
      expect(
        ProtocolType.masque.supportsTcpForConfig(
          const {'profile': 'cloudflare', 'vhttp': 'h3'},
        ),
        isFalse,
      );
      expect(
        ProtocolType.masque.supportsTcpForConfig(
          const {'profile': 'cloudflare', 'vhttp': 'auto'},
        ),
        isTrue,
      );
      expect(
        ProtocolType.masque.supportsTcpForConfig(
          const {'profile': 'cloudflare', 'vhttp': 'h2'},
        ),
        isTrue,
      );
      expect(
        ProtocolType.masque.supportsTcpForConfig(
          const {'profile': 'cloudflare', 'vhttp': 'H3'},
        ),
        isFalse,
      );
      expect(
        ProtocolType.masque.supportsTcpForConfig(const {'port': 443}),
        isTrue,
      );
    });

    test('UDP-протоколы остаются UDP-only, TCP — TCP-capable', () {
      expect(
        ProtocolType.hysteria2.supportsTcpForConfig(const {'port': 443}),
        isFalse,
      );
      expect(
        ProtocolType.vless.supportsTcpForConfig(const {'port': 443}),
        isTrue,
      );
    });

    test('ServerNode и NodeProtocol используют конфиг профиля', () {
      const quicNode = ServerNode(
        id: 'tt',
        name: 'TT',
        countryCode: 'DE',
        address: 'vpn.example.com',
        protocol: ProtocolType.trusttunnel,
        config: {'port': 443, 'quic': true},
      );
      expect(quicNode.supportsTcp, isFalse);
      expect(quicNode.isUdpOnly, isTrue);

      const quicProtocol = NodeProtocol(
        type: 'trusttunnel',
        port: 443,
        credentials: {'quic': true},
      );
      expect(quicProtocol.supportsTcp, isFalse);
      expect(quicProtocol.isUdpOnly, isTrue);

      const masqueStandard = NodeProtocol(
        type: 'masque',
        port: 443,
        credentials: {'profile': 'standard', 'vhttp': 'auto'},
      );
      expect(masqueStandard.supportsTcp, isFalse);
      expect(masqueStandard.isUdpOnly, isTrue);

      const masqueAuto = NodeProtocol(
        type: 'masque',
        port: 443,
        credentials: {'profile': 'cloudflare', 'vhttp': 'auto'},
      );
      expect(masqueAuto.supportsTcp, isTrue);
      expect(masqueAuto.isUdpOnly, isFalse);
    });
  });
}
