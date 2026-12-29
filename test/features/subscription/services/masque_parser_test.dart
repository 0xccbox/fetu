import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/subscription/services/uri_masque_parser.dart';
import 'package:fetu/features/subscription/services/uri_subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

const _privateKey =
    'MHcCAQEEIIXZ0Z2dnj5zx2+8DaFJgszYTLfEbDTK5XdGdF8+gBnSoAoGCCqGSM49AwEHoUQDQgAEOA7cBOe1iMQL01mWpHBwgNNLi9nhbhagLh3Btq+TJzwLpOCDCQaRcoVQE6tfeSqu1B/fvgVGDIJmLChtED4SPw==';
const _publicKey =
    'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEOA7cBOe1iMQL01mWpHBwgNNLi9nhbhagLh3Btq+TJzwLpOCDCQaRcoVQE6tfeSqu1B/fvgVGDIJmLChtED4SPw==';

String _escapedKey(String key) =>
    key.replaceAll('/', '%2F').replaceAll('+', '%2B');

void main() {
  group('UriMasqueParser (masque://)', () {
    test('разбирает WARP-ссылку со всеми параметрами', () {
      final link = 'masque://${_escapedKey(_privateKey)}@162.159.198.2:443'
          '?publickey=${_escapedKey(_publicKey)}'
          '&address=172.16.0.2%2F32,2606%3A4700%3A110%3A8a36%3A%3A2%2F128'
          '&profile=cloudflare&vhttp=h3&sni=www.microsoft.com'
          '&mtu=1280&idle_timeout=10m&keep_alive=30s#WARP%20DE';
      final node = UriMasqueParser.parse(link)!;
      expect(node.name, 'WARP DE');
      expect(node.primaryAddress, '162.159.198.2');
      final protocol = node.protocols.single;
      expect(protocol.type, 'masque');
      expect(protocol.port, 443);
      expect(protocol.priority, 9);
      expect(protocol.credentials['profile'], 'cloudflare');
      expect(protocol.credentials['vhttp'], 'h3');
      expect(protocol.credentials['private_key'], _privateKey);
      expect(protocol.credentials['public_key'], _publicKey);
      expect(protocol.credentials['ip'], '172.16.0.2/32');
      expect(protocol.credentials['ipv6'], '2606:4700:110:8a36::2/128');
      expect(protocol.credentials['tls_sni'], 'www.microsoft.com');
      expect(protocol.credentials['mtu'], 1280);
      expect(protocol.credentials['idle_timeout'], '10m');
      expect(protocol.credentials['keep_alive_period'], '30s');
    });

    test('поддерживает приватный ключ в query и legacy network', () {
      final link = 'masque://masque.example.com'
          '?privatekey=${_escapedKey(_privateKey)}'
          '&public_key=${_escapedKey(_publicKey).replaceAll('+', ' ')}'
          '&ip=172.16.0.2&network=h2&disable_sni=1&keep_alive_period=25s';
      final node = UriMasqueParser.parse(link)!;
      expect(node.primaryAddress, 'masque.example.com');
      final c = node.protocols.single.credentials;
      expect(c['profile'], 'cloudflare');
      expect(c['vhttp'], 'h2');
      expect(c['private_key'], _privateKey);
      expect(c['public_key'], _publicKey);
      expect(c['ip'], '172.16.0.2');
      expect(c['disable_sni'], isTrue);
      expect(c['keep_alive_period'], '25s');
    });

    test('standard + auto с IPv6-хостом строит корректный uri', () {
      const link = 'masque://[2001:db8::1]:443'
          '?profile=standard&vhttp=auto&address=172.16.0.2&mtu=20000';
      final node = UriMasqueParser.parse(link)!;
      expect(node.primaryAddress, '2001:db8::1');
      expect(
        node.protocols.single.credentials['uri'],
        'https://[2001:db8::1]/.well-known/masque/ip/*/*/',
      );
    });

    test('standard profile выводит uri и не требует ключей', () {
      const link = 'masque://masque.example.com:8443'
          '?profile=standard&vhttp=h3&address=172.16.0.2#Self-hosted';
      final node = UriMasqueParser.parse(link)!;
      final c = node.protocols.single.credentials;
      expect(c['profile'], 'standard');
      expect(c['uri'], 'https://masque.example.com/.well-known/masque/ip/*/*/');
      expect(c['private_key'], isNull);
      expect(node.protocols.single.port, 8443);
    });

    test('битые и несовместимые ссылки отклоняются', () {
      expect(UriMasqueParser.parse('masque://'), isNull);
      expect(
        UriMasqueParser.parse('masque://162.159.198.2:443?address=172.16.0.2'),
        isNull,
      );
      expect(
        UriMasqueParser.parse(
          'masque://162.159.198.2:443?publickey=$_publicKey'
          '&address=172.16.0.2&vhttp=h2',
        ),
        isNull,
      );
      expect(
        UriMasqueParser.parse(
          'masque://masque.example.com?profile=standard&vhttp=h2'
          '&address=172.16.0.2',
        ),
        isNull,
      );
      expect(
        UriMasqueParser.parse(
          'masque://${_escapedKey(_privateKey)}@masque.example.com'
          '?publickey=${_escapedKey(_publicKey)}&address=172.16.0.2&mtu=abc',
        ),
        isNull,
      );
      expect(
        UriMasqueParser.parse(
          'masque://${_escapedKey(_privateKey)}@masque.example.com'
          '?publickey=${_escapedKey(_publicKey)}&address=172.16.0.2&mtu=17000'
          '&vhttp=h2',
        ),
        isNull,
      );
      expect(
        UriMasqueParser.parse(
          'masque://${_escapedKey(_privateKey)}@masque.example.com'
          '?publickey=${_escapedKey(_publicKey)}&address=172.16.0.2'
          '&profile=unknown',
        ),
        isNull,
      );
    });

    test('интегрируется с UriSubscriptionParser и генератором sing-box', () {
      final link = 'masque://${_escapedKey(_privateKey)}@162.159.198.2:443'
          '?publickey=${_escapedKey(_publicKey)}&address=172.16.0.2'
          '&profile=cloudflare&vhttp=h3#WARP';
      final sub = UriSubscriptionParser.tryParse(link)!;
      final node = sub.nodes.single;
      final server = node.toServerNode(protocol: node.protocols.single);
      expect(server.protocol, ProtocolType.masque);
      expect(SingBoxConfigGenerator.canGenerate(server), isTrue);
      final config = SingBoxConfigGenerator.generate(server);
      expect(config, contains('"type":"masque"'));
      expect(config, contains('"private_key":"$_privateKey"'));
      expect(config, contains('"public_key":"$_publicKey"'));
    });
  });
}
