import 'dart:convert';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

const _masquePrivateKey =
    'MHcCAQEEIIXZ0Z2dnj5zx2+8DaFJgszYTLfEbDTK5XdGdF8+gBnSoAoGCCqGSM49AwEHoUQDQgAEOA7cBOe1iMQL01mWpHBwgNNLi9nhbhagLh3Btq+TJzwLpOCDCQaRcoVQE6tfeSqu1B/fvgVGDIJmLChtED4SPw==';
const _masquePublicKey =
    'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEOA7cBOe1iMQL01mWpHBwgNNLi9nhbhagLh3Btq+TJzwLpOCDCQaRcoVQE6tfeSqu1B/fvgVGDIJmLChtED4SPw==';

void main() {
  test('sing-box JSON: outbounds trusttunnel и masque разбираются', () async {
    final payload = jsonEncode({
      'outbounds': [
        {
          'type': 'trusttunnel',
          'tag': 'DE TrustTunnel',
          'server': 'tt.example.com',
          'server_port': 443,
          'username': 'user',
          'password': 'secret',
          'quic': true,
          'quic_congestion_control': 'bbr',
          'network': 'tcp',
          'health_check': true,
          'idle_timeout': '5m',
          'tls': {
            'enabled': true,
            'server_name': 'tt.example.com',
            'insecure': true,
            'fragment': true,
            'fragment_fallback_delay': '500ms',
            'record_fragment': true,
            'disable_sni': true,
            'certificate_path': '/etc/ssl/tt-ca.pem',
            'alpn': ['h2'],
            'utls': {'enabled': true, 'fingerprint': 'chrome'},
          },
        },
        {
          'type': 'masque',
          'tag': 'NL MASQUE',
          'server': 'masque.example.com',
          'server_port': 443,
          'profile': 'cloudflare',
          'vhttp': 'h3',
          'private_key': _masquePrivateKey,
          'public_key': _masquePublicKey,
          'ip': '172.16.0.2',
          'ipv6': '2606:4700:110:8a36:df92:102a:9602:fa18',
          'uri': 'https://masque.example.com/.well-known/masque/ip/*/*/',
          'mtu': 1280,
          'idle_timeout': '10m',
          'keep_alive_period': '30s',
          'network_list': ['tcp', 'udp'],
          'tls': {
            'enabled': true,
            'server_name': 'www.microsoft.com',
            'fragment': true,
            'record_fragment': true,
          },
        },
        {'type': 'direct', 'tag': 'direct'},
      ],
    });
    final sub = await SubscriptionParser.parse(payload);
    expect(sub, isNotNull);
    final nodes = sub.nodes;
    expect(nodes, hasLength(2));

    final tt = nodes.firstWhere(
      (node) => node.protocols.single.type == 'trusttunnel',
    );
    final ttProtocol = tt.protocols.single;
    expect(ttProtocol.port, 443);
    expect(ttProtocol.credentials['username'], 'user');
    expect(ttProtocol.credentials['password'], 'secret');
    expect(ttProtocol.credentials['quic'], isTrue);
    expect(ttProtocol.credentials['quic_congestion_control'], 'bbr');
    expect(ttProtocol.credentials['tls_sni'], 'tt.example.com');
    expect(ttProtocol.credentials['tls_insecure'], isTrue);
    expect(ttProtocol.credentials['tls_fragment'], isTrue);
    expect(ttProtocol.credentials['tls_record_fragment'], isTrue);
    expect(ttProtocol.credentials['health_check'], isTrue);
    expect(ttProtocol.credentials['idle_timeout'], '5m');
    expect(ttProtocol.credentials['utls_fingerprint'], 'chrome');
    expect(ttProtocol.credentials['disable_sni'], isTrue);
    expect(ttProtocol.credentials['certificate_path'], '/etc/ssl/tt-ca.pem');

    final ttServer = tt.toServerNode(protocol: ttProtocol);
    expect(ttServer.protocol, ProtocolType.trusttunnel);
    expect(SingBoxConfigGenerator.canGenerate(ttServer), isTrue);
    final ttConfig = SingBoxConfigGenerator.generate(ttServer);
    expect(ttConfig, contains('"type":"trusttunnel"'));
    expect(ttConfig, contains('"quic":true'));
    expect(ttConfig, contains('"fragment":true'));

    final masque = nodes.firstWhere(
      (node) => node.protocols.single.type == 'masque',
    );
    final masqueProtocol = masque.protocols.single;
    expect(masqueProtocol.credentials['profile'], 'cloudflare');
    expect(masqueProtocol.credentials['vhttp'], 'h3');
    expect(masqueProtocol.credentials['private_key'], _masquePrivateKey);
    expect(masqueProtocol.credentials['public_key'], _masquePublicKey);
    expect(masqueProtocol.credentials['ip'], '172.16.0.2');
    expect(masqueProtocol.credentials['mtu'], 1280);
    expect(masqueProtocol.credentials['network_list'], ['tcp', 'udp']);
    expect(masqueProtocol.credentials['tls_sni'], 'www.microsoft.com');

    final masqueServer = masque.toServerNode(protocol: masqueProtocol);
    expect(masqueServer.protocol, ProtocolType.masque);
    expect(SingBoxConfigGenerator.canGenerate(masqueServer), isTrue);
    final masqueConfig = SingBoxConfigGenerator.generate(masqueServer);
    expect(masqueConfig, contains('"type":"masque"'));
    expect(masqueConfig, contains('"profile":"cloudflare"'));
  });

  test('JSON v2: узлы trusttunnel и masque переживают сериализацию', () {
    final node = SubscriptionNode.fromJson(const {
      'id': 'tt-1',
      'name': 'DE TrustTunnel',
      'domains': [
        {'address': 'tt.example.com', 'priority': 1, 'type': 'domain'},
      ],
      'protocols': [
        {
          'type': 'tt',
          'port': 443,
          'priority': 8,
          'username': 'user',
          'password': 'secret',
          'tls_sni': 'sni.example.com',
          'health_check': true,
          'network': 'udp',
          'quic': true,
          'anti_dpi': true,
          'certificate':
              '-----BEGIN CERTIFICATE-----\nAA==\n-----END CERTIFICATE-----',
        },
      ],
    });
    final protocol = node.protocols.single;
    expect(protocol.type, 'trusttunnel');
    expect(NodeProtocol.normalizeType('trust-tunnel'), 'trusttunnel');
    expect(protocol.credentials['username'], 'user');
    expect(protocol.credentials['health_check'], isTrue);
    expect(protocol.credentials['network'], 'udp');
    expect(protocol.credentials['quic'], isTrue);

    final server = node.toServerNode(protocol: protocol);
    expect(server.protocol, ProtocolType.trusttunnel);
    expect(SingBoxConfigGenerator.canGenerate(server), isTrue);
    final config = SingBoxConfigGenerator.generate(server);
    expect(config, contains('"network":"udp"'));
    expect(config, contains('"certificate":['));
    expect(config, contains('"health_check":true'));
    expect(config, contains('"fragment":true'));

    final masqueNode = SubscriptionNode.fromJson(const {
      'id': 'masque-1',
      'name': 'NL MASQUE',
      'domains': [
        {'address': 'masque.example.com', 'priority': 1, 'type': 'domain'},
      ],
      'protocols': [
        {
          'type': 'masque',
          'port': 443,
          'priority': 9,
          'profile': 'cloudflare',
          'vhttp': 'h3',
          'private_key': _masquePrivateKey,
          'public_key': _masquePublicKey,
          'ip': '172.16.0.2',
          'disable_sni': true,
          'mtu': 1280,
        },
      ],
    });
    final masqueProtocol = masqueNode.protocols.single;
    expect(masqueProtocol.type, 'masque');
    final masqueServer = masqueNode.toServerNode(protocol: masqueProtocol);
    expect(masqueServer.protocol, ProtocolType.masque);
    expect(SingBoxConfigGenerator.canGenerate(masqueServer), isTrue);
    final masqueConfig = SingBoxConfigGenerator.generate(masqueServer);
    expect(masqueConfig, contains('"profile":"cloudflare"'));
    expect(masqueConfig, contains('"disable_sni":true'));
    expect(masqueConfig, contains('"private_key":"$_masquePrivateKey"'));
    expect(masqueConfig, contains('"public_key":"$_masquePublicKey"'));
  });

  test('MASQUE standard без адресов не создаёт узел из sing-box JSON',
      () async {
    final payload = jsonEncode({
      'outbounds': [
        {
          'type': 'masque',
          'tag': 'Broken MASQUE',
          'server': 'masque.example.com',
          'server_port': 443,
          'profile': 'standard',
          'uri': 'https://masque.example.com/.well-known/masque/ip/*/*/',
        },
      ],
    });
    await expectLater(
      SubscriptionParser.parse(payload),
      throwsA(isA<SubscriptionParseException>()),
    );
  });
}
