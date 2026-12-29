import 'dart:convert';

import 'package:fetu/features/connection/models/config_generation_exception.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:flutter_test/flutter_test.dart';

const _masquePrivateKey =
    'MHcCAQEEIIXZ0Z2dnj5zx2+8DaFJgszYTLfEbDTK5XdGdF8+gBnSoAoGCCqGSM49AwEHoUQDQgAEOA7cBOe1iMQL01mWpHBwgNNLi9nhbhagLh3Btq+TJzwLpOCDCQaRcoVQE6tfeSqu1B/fvgVGDIJmLChtED4SPw==';
const _masquePublicKey =
    'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEOA7cBOe1iMQL01mWpHBwgNNLi9nhbhagLh3Btq+TJzwLpOCDCQaRcoVQE6tfeSqu1B/fvgVGDIJmLChtED4SPw==';

ServerNode _node(
  ProtocolType protocol,
  Map<String, dynamic> config, {
  String address = 'vpn.example.com',
}) =>
    ServerNode(
      id: '${protocol.name}-1',
      name: protocol.displayName,
      countryCode: 'DE',
      address: address,
      protocol: protocol,
      config: config,
    );

Map<String, dynamic> _outbound(ServerNode node) {
  final decoded =
      jsonDecode(SingBoxConfigGenerator.generate(node)) as Map<String, dynamic>;
  return (decoded['outbounds'] as List).first as Map<String, dynamic>;
}

void main() {
  test('TrustTunnel h2: собирает outbound с TLS, uTLS Chrome и без quic', () {
    final node = _node(ProtocolType.trusttunnel, {
      'port': 443,
      'username': 'user',
      'password': 'secret',
      'tls_sni': 'vpn.example.com',
      'network': 'tcp',
      'health_check': true,
      'idle_timeout': '5m',
    });
    expect(SingBoxConfigGenerator.canGenerate(node), isTrue);
    final outbound = _outbound(node);
    expect(outbound['type'], 'trusttunnel');
    expect(outbound['server'], 'vpn.example.com');
    expect(outbound['server_port'], 443);
    expect(outbound['username'], 'user');
    expect(outbound['password'], 'secret');
    expect(outbound['network'], 'tcp');
    expect(outbound['health_check'], isTrue);
    expect(outbound['idle_timeout'], '5m');
    final tls = outbound['tls'] as Map<String, dynamic>;
    expect(tls['enabled'], isTrue);
    expect(tls['server_name'], 'vpn.example.com');
    expect((tls['utls'] as Map<String, dynamic>)['fingerprint'], 'chrome');
    expect(outbound.containsKey('quic'), isFalse);
  });

  test('TrustTunnel quic: включает HTTP/3 и не передаёт uTLS', () {
    final node = _node(ProtocolType.trusttunnel, {
      'port': 443,
      'username': 'user',
      'password': 'secret',
      'tls_sni': 'vpn.example.com',
      'quic': true,
      'quic_congestion_control': 'bbr',
      'utls_fingerprint': 'chrome',
    });
    final outbound = _outbound(node);
    expect(outbound['quic'], isTrue);
    expect(outbound['quic_congestion_control'], 'bbr');
    expect(
      (outbound['tls'] as Map<String, dynamic>).containsKey('utls'),
      isFalse,
    );
  });

  test(
      'TrustTunnel: certificate_path передаётся путём, а не inline-сертификатом',
      () {
    final node = _node(ProtocolType.trusttunnel, {
      'port': 443,
      'username': 'user',
      'password': 'secret',
      'tls_sni': 'vpn.example.com',
      'certificate_path': '/etc/fetu/ca.pem',
    });
    final outbound = _outbound(node);
    final tls = outbound['tls'] as Map<String, dynamic>;
    expect(tls['certificate_path'], '/etc/fetu/ca.pem');
    expect(tls.containsKey('certificate'), isFalse);
  });

  test('TrustTunnel: IP-сервер без SNI отклоняется', () {
    final node = _node(
      ProtocolType.trusttunnel,
      {
        'port': 443,
        'username': 'user',
        'password': 'secret',
      },
      address: '203.0.113.10',
    );
    expect(SingBoxConfigGenerator.canGenerate(node), isFalse);
    expect(
      () => SingBoxConfigGenerator.generate(node),
      throwsA(
        isA<ConfigGenerationException>().having(
          (error) => error.message,
          'message',
          contains('tls_sni'),
        ),
      ),
    );
  });

  test('TrustTunnel: пустые учётные данные отклоняются', () {
    final node = _node(ProtocolType.trusttunnel, {
      'port': 443,
      'username': 'user',
      'password': '',
      'tls_sni': 'vpn.example.com',
    });
    expect(SingBoxConfigGenerator.canGenerate(node), isFalse);
  });

  test('TrustTunnel: network принимает только tcp/udp', () {
    final valid = _node(ProtocolType.trusttunnel, {
      'port': 443,
      'username': 'user',
      'password': 'secret',
      'tls_sni': 'vpn.example.com',
      'network': ['TCP', 'udp'],
    });
    final outbound = _outbound(valid);
    expect(outbound['network'], ['tcp', 'udp']);

    final invalid = _node(ProtocolType.trusttunnel, {
      'port': 443,
      'username': 'user',
      'password': 'secret',
      'tls_sni': 'vpn.example.com',
      'network': 'icmp',
    });
    expect(SingBoxConfigGenerator.canGenerate(invalid), isFalse);
    expect(
      () => SingBoxConfigGenerator.generate(invalid),
      throwsA(isA<ConfigGenerationException>()),
    );
  });

  test('TrustTunnel: неизвестный congestion control отклоняется', () {
    final node = _node(ProtocolType.trusttunnel, {
      'port': 443,
      'username': 'user',
      'password': 'secret',
      'tls_sni': 'vpn.example.com',
      'quic': true,
      'quic_congestion_control': 'bbr2',
    });
    expect(SingBoxConfigGenerator.canGenerate(node), isFalse);
  });

  test('MASQUE cloudflare: собирает outbound без поля network', () {
    final node = _node(ProtocolType.masque, {
      'port': 443,
      'profile': 'cloudflare',
      'vhttp': 'h3',
      'private_key': _masquePrivateKey,
      'public_key': _masquePublicKey,
      'ip': '172.16.0.2',
      'ipv6': '2606:4700:110:8a36:df92:102a:9602:fa18',
      'tls_sni': 'www.microsoft.com',
      'mtu': 1280,
      'keep_alive_period': '30s',
    });
    expect(SingBoxConfigGenerator.canGenerate(node), isTrue);
    final outbound = _outbound(node);
    expect(outbound['type'], 'masque');
    expect(outbound['profile'], 'cloudflare');
    expect(outbound['vhttp'], 'h3');
    expect(outbound['private_key'], _masquePrivateKey);
    expect(outbound['public_key'], _masquePublicKey);
    expect(outbound['ip'], '172.16.0.2');
    expect(outbound['mtu'], 1280);
    expect(outbound['keep_alive_period'], '30s');
    expect(outbound.containsKey('network'), isFalse);
    final tls = outbound['tls'] as Map<String, dynamic>;
    expect(tls['server_name'], 'www.microsoft.com');
  });

  test('MASQUE standard: требует uri и не принимает h2', () {
    final base = {
      'port': 443,
      'profile': 'standard',
      'server_name': 'masque.example.com',
      'ip': '172.16.0.2',
    };
    expect(
      SingBoxConfigGenerator.canGenerate(
        _node(ProtocolType.masque, {...base, 'vhttp': 'h3'}),
      ),
      isFalse,
    );
    final valid = _node(ProtocolType.masque, {
      ...base,
      'vhttp': 'h3',
      'uri': 'https://masque.example.com/.well-known/masque/ip/*/*/',
    });
    expect(SingBoxConfigGenerator.canGenerate(valid), isTrue);
    final outbound = _outbound(valid);
    expect(outbound['profile'], 'standard');
    expect(
      outbound['uri'],
      'https://masque.example.com/.well-known/masque/ip/*/*/',
    );
    final h2 = _node(ProtocolType.masque, {
      ...base,
      'vhttp': 'h2',
      'uri': 'https://masque.example.com/.well-known/masque/ip/*/*/',
    });
    expect(SingBoxConfigGenerator.canGenerate(h2), isFalse);
  });

  test('MASQUE: standard + auto допускает MTU больше 16000, h2 — нет', () {
    final standardAuto = _node(ProtocolType.masque, {
      'port': 443,
      'profile': 'standard',
      'vhttp': 'auto',
      'uri': 'https://masque.example.com/.well-known/masque/ip/*/*/',
      'ip': '172.16.0.2',
      'mtu': 20000,
    });
    expect(SingBoxConfigGenerator.canGenerate(standardAuto), isTrue);
    expect(_outbound(standardAuto)['mtu'], 20000);

    final cloudflareAuto = _node(ProtocolType.masque, {
      'port': 443,
      'profile': 'cloudflare',
      'vhttp': 'auto',
      'private_key': _masquePrivateKey,
      'public_key': _masquePublicKey,
      'ip': '172.16.0.2',
      'mtu': 20000,
    });
    expect(SingBoxConfigGenerator.canGenerate(cloudflareAuto), isFalse);
  });

  test('MASQUE: network_list проверяет сети, нулевой MTU допустим', () {
    final valid = _node(ProtocolType.masque, {
      'port': 443,
      'profile': 'cloudflare',
      'private_key': _masquePrivateKey,
      'public_key': _masquePublicKey,
      'ip': '172.16.0.2',
      'mtu': 0,
      'network_list': ['TCP', 'udp'],
    });
    final outbound = _outbound(valid);
    expect(outbound['network_list'], ['tcp', 'udp']);
    expect(outbound['mtu'], 0);

    final invalid = _node(ProtocolType.masque, {
      'port': 443,
      'profile': 'cloudflare',
      'private_key': _masquePrivateKey,
      'public_key': _masquePublicKey,
      'ip': '172.16.0.2',
      'network_list': 'icmp',
    });
    expect(SingBoxConfigGenerator.canGenerate(invalid), isFalse);
  });

  test('MASQUE: проверяет обязательные ключи, адреса и MTU', () {
    final noKeys = _node(ProtocolType.masque, {
      'port': 443,
      'profile': 'cloudflare',
      'ip': '172.16.0.2',
    });
    expect(SingBoxConfigGenerator.canGenerate(noKeys), isFalse);

    final noIp = _node(ProtocolType.masque, {
      'port': 443,
      'profile': 'cloudflare',
      'private_key': _masquePrivateKey,
      'public_key': _masquePublicKey,
    });
    expect(SingBoxConfigGenerator.canGenerate(noIp), isFalse);

    final badMtu = _node(ProtocolType.masque, {
      'port': 443,
      'profile': 'cloudflare',
      'vhttp': 'h2',
      'private_key': _masquePrivateKey,
      'public_key': _masquePublicKey,
      'ip': '172.16.0.2',
      'mtu': 20000,
    });
    expect(SingBoxConfigGenerator.canGenerate(badMtu), isFalse);
  });
}
