import 'dart:convert';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Trojan, ECH и multiplex', () {
    Map<String, dynamic> proxyOutbound(ServerNode node) {
      final config = jsonDecode(SingBoxConfigGenerator.generate(node))
          as Map<String, dynamic>;
      return (config['outbounds'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .firstWhere((o) => o['tag'] == 'proxy');
    }

    test('генерирует Trojan outbound с TLS и multiplex', () {
      const node = ServerNode(
        id: 'trojan-1',
        name: 'Trojan',
        countryCode: 'NL',
        address: 'nl.example.com',
        protocol: ProtocolType.trojan,
        config: {
          'port': 443,
          'password': 'secret',
          'tls_sni': 'nl.example.com',
          'utls_fingerprint': 'chrome',
          'multiplex': {
            'enabled': true,
            'protocol': 'smux',
            'max_connections': 4,
            'padding': true,
          },
        },
      );

      final outbound = proxyOutbound(node);

      expect(outbound['type'], 'trojan');
      expect(outbound['server_port'], 443);
      expect(outbound['password'], 'secret');
      final tls = outbound['tls'] as Map<String, dynamic>;
      expect(tls['enabled'], isTrue);
      expect(tls['server_name'], 'nl.example.com');
      expect(tls['utls'], {'enabled': true, 'fingerprint': 'chrome'});
      expect(outbound['multiplex'], {
        'enabled': true,
        'protocol': 'smux',
        'max_connections': 4,
        'padding': true,
      });
    });

    test('передаёт ECH-конфиг и путь ключа в tls.ech', () {
      const node = ServerNode(
        id: 'ech-1',
        name: 'ECH',
        countryCode: 'DE',
        address: 'de.example.com',
        protocol: ProtocolType.vless,
        config: {
          'port': 443,
          'uuid': 'uuid',
          'tls_sni': 'de.example.com',
          'ech': {
            'enabled': true,
            'config': ['AEn+DQBF'],
            'query_server_name': 'cloudflare-ech.com',
          },
        },
      );

      final tls = proxyOutbound(node)['tls'] as Map<String, dynamic>;

      expect(tls['ech'], {
        'enabled': true,
        'config': [
          '-----BEGIN ECH CONFIGS-----',
          'AEn+DQBF',
          '-----END ECH CONFIGS-----',
        ],
        'query_server_name': 'cloudflare-ech.com',
      });

      const pathNode = ServerNode(
        id: 'ech-2',
        name: 'ECH path',
        countryCode: 'DE',
        address: 'de.example.com',
        protocol: ProtocolType.anytls,
        config: {
          'port': 443,
          'password': 'p',
          'ech_config_path': '/data/ech.pem',
        },
      );
      final pathTls = proxyOutbound(pathNode)['tls'] as Map<String, dynamic>;
      expect(pathTls['ech'], {
        'enabled': true,
        'config_path': '/data/ech.pem',
      });
    });

    test('нормализует CamelCase/hyphen mux-параметры и отключает mux=false',
        () {
      const node = ServerNode(
        id: 'mux-1',
        name: 'Mux',
        countryCode: 'DE',
        address: 'de.example.com',
        protocol: ProtocolType.vmess,
        config: {
          'port': 443,
          'uuid': 'u',
          'security': 'auto',
          'tls_enabled': true,
          'mux': {
            'enabled': true,
            'protocol': 'yamux',
            'maxConnections': 6,
            'min-streams': 2,
            'padding': false,
          },
        },
      );

      expect(proxyOutbound(node)['multiplex'], {
        'enabled': true,
        'protocol': 'yamux',
        'max_connections': 6,
        'min_streams': 2,
        'padding': false,
      });

      const disabled = ServerNode(
        id: 'mux-off',
        name: 'Mux off',
        countryCode: 'DE',
        address: 'de.example.com',
        protocol: ProtocolType.vless,
        config: {'port': 443, 'uuid': 'u', 'mux': false},
      );
      expect(proxyOutbound(disabled).containsKey('multiplex'), isFalse);
    });

    test('парсит trojan:// с транспортом, ECH и mux', () async {
      const link = 'trojan://secret@tr.example.com:443'
          '?security=tls&sni=cdn.example.com&type=ws&path=%2Fws'
          '&host=cdn.example.com&fp=firefox&mux=1&ech=AEn%2BDQBF'
          '#NL%20Trojan';
      final sub = await SubscriptionParser.parse(link);

      expect(sub.nodes, hasLength(1));
      final node = sub.nodes.single;
      expect(node.channels.single.protocol, ProtocolType.trojan);
      final server = node.toServerNode(channelKey: 'trojan');
      expect(server.config['password'], 'secret');
      expect(server.config['tls_sni'], 'cdn.example.com');
      expect(server.config['transport'], 'ws');
      expect(server.config['path'], '/ws');
      expect(server.config['utls_fingerprint'], 'firefox');
      expect(server.config['multiplex'], {'enabled': true});
      expect(server.config['ech_config'], 'AEn+DQBF');

      final outbound = proxyOutbound(server);
      expect(outbound['type'], 'trojan');
      expect((outbound['transport'] as Map<String, dynamic>)['type'], 'ws');
      expect(outbound['multiplex'], {'enabled': true});
      final tls = outbound['tls'] as Map<String, dynamic>;
      expect(tls['ech'], {
        'enabled': true,
        'config': [
          '-----BEGIN ECH CONFIGS-----',
          'AEn+DQBF',
          '-----END ECH CONFIGS-----',
        ],
      });
    });
  });
}
