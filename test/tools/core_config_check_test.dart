import 'dart:convert';
import 'dart:io';

import 'package:fetu/core/constants/protocol_constants.dart';
import 'package:fetu/core/transports/transport_module_runtime.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/connection/services/singbox_module_builder.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:flutter_test/flutter_test.dart';

const _uuid = '550e8400-e29b-41d4-a716-446655440000';
const _realityPublicKey = 'AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8';
const _masquePrivateKey =
    'MHcCAQEEIIXZ0Z2dnj5zx2+8DaFJgszYTLfEbDTK5XdGdF8+gBnSoAoGCCqGSM49AwEHoUQDQgAEOA7cBOe1iMQL01mWpHBwgNNLi9nhbhagLh3Btq+TJzwLpOCDCQaRcoVQE6tfeSqu1B/fvgVGDIJmLChtED4SPw==';
const _masquePublicKey =
    'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEOA7cBOe1iMQL01mWpHBwgNNLi9nhbhagLh3Btq+TJzwLpOCDCQaRcoVQE6tfeSqu1B/fvgVGDIJmLChtED4SPw==';

String _base64Key(int seed) => base64.encode(
      List<int>.generate(32, (index) => (index + seed) & 0xFF),
    );

void main() {
  final corePath = Platform.environment['FETU_SINGBOX_BIN']?.trim();
  final skipReason = corePath == null || corePath.isEmpty
      ? 'FETU_SINGBOX_BIN не задан — проверка реального ядра пропущена'
      : null;

  group('sing-box-lx config check', () {
    test(
      'версия закреплённого ядра совпадает с ProtocolConstants.singBoxVersion',
      () async {
        final result = await Process.run(corePath!, const ['version']);
        expect(
          result.exitCode,
          0,
          reason: 'stdout: ${result.stdout}\nstderr: ${result.stderr}',
        );
        expect(
          '${result.stdout}',
          contains(ProtocolConstants.singBoxVersion),
        );
      },
      skip: skipReason,
    );

    for (final protocol in ProtocolConstants.supportedProtocols) {
      test(
        '${protocol.name}: сгенерированный конфиг проходит sing-box check',
        () async {
          final node = _nodeFor(protocol);
          expect(
            SingBoxConfigGenerator.canGenerate(node),
            isTrue,
            reason: 'генератор должен принимать ${protocol.name}',
          );
          await _checkConfig(corePath!, node);
        },
        skip: skipReason,
      );
    }

    test(
      'каскад relay + split-правило проходят sing-box check',
      () async {
        const relay = ServerNode(
          id: 'relay',
          name: 'Relay',
          countryCode: 'RU',
          address: 'relay.example.com',
          protocol: ProtocolType.hysteria2,
          config: {
            'port': 443,
            'password': 'relay-password',
            'tls_sni': 'relay.example.com',
          },
        );
        final exitNode = _nodeFor(ProtocolType.vlessReality);
        final config = SingBoxConfigGenerator.generate(
          exitNode,
          relayNode: relay,
          splitRules: const [
            SplitRule(
              id: 'split-1',
              type: RuleType.domainSuffix,
              pattern: 'example.org',
              action: RuleAction.direct,
            ),
          ],
        );
        await _checkRawConfig(corePath!, 'cascade', config);
      },
      skip: skipReason,
    );

    test(
      'VLESS XHTTP stream-one проходит sing-box check',
      () async {
        final node = _node(
          ProtocolType.vless,
          {
            'port': 443,
            'uuid': _uuid,
            'transport': 'xhttp',
            'mode': 'stream-one',
            'path': '/x',
            'host': 'cdn.example.com',
            'tls_sni': 'cdn.example.com',
          },
          address: 'cdn.example.com',
        );
        await _checkConfig(corePath!, node);
      },
      skip: skipReason,
    );

    test(
      'Android: модульный конфиг без bypass-правил проходит sing-box check',
      () async {
        final previous = SingBoxModuleBuilder.isAndroidOverrideForTesting;
        SingBoxModuleBuilder.isAndroidOverrideForTesting = true;
        try {
          for (final protocol in [
            ProtocolType.olcrtc,
            ProtocolType.stormdns,
          ]) {
            final node = _nodeFor(protocol);
            final config = SingBoxConfigGenerator.generate(
              node,
              moduleEndpoints: const {
                'olcrtc': TransportModuleEndpoint(
                  host: '127.0.0.1',
                  port: 1081,
                ),
                'stormdns': TransportModuleEndpoint(
                  host: '127.0.0.1',
                  port: 1082,
                ),
              },
            );
            await _checkRawConfig(
              corePath!,
              '${protocol.name}-android-no-bypass',
              config,
            );
          }
        } finally {
          SingBoxModuleBuilder.isAndroidOverrideForTesting = previous;
        }
      },
      skip: skipReason,
    );

    test(
      'ECH base64 оборачивается в PEM и проходит sing-box check',
      () async {
        final node = _node(
          ProtocolType.vless,
          {
            'port': 443,
            'uuid': _uuid,
            'tls_sni': 'example.com',
            'ech': {
              'enabled': true,
              'config': ['AEn+DQBF'],
            },
          },
        );
        await _checkConfig(corePath!, node);
      },
      skip: skipReason,
    );

    test(
      'TrustTunnel HTTP/3 (QUIC) проходит sing-box check',
      () async {
        final node = _node(
          ProtocolType.trusttunnel,
          {
            'port': 443,
            'username': 'trusttunnel-user',
            'password': 'trusttunnel-password',
            'tls_sni': 'vpn.example.com',
            'quic': true,
            'quic_congestion_control': 'bbr',
            'network': 'udp',
            'health_check': true,
            'idle_timeout': '5m',
          },
        );
        await _checkConfig(corePath!, node);
      },
      skip: skipReason,
    );

    test(
      'TrustTunnel с disable_sni и сертификатом проходит sing-box check',
      () async {
        final node = _node(
          ProtocolType.trusttunnel,
          {
            'port': 443,
            'username': 'trusttunnel-user',
            'password': 'trusttunnel-password',
            'tls_sni': 'vpn.example.com',
            'disable_sni': true,
            'network': ['tcp', 'udp'],
            'alpn': ['h2'],
          },
        );
        await _checkConfig(corePath!, node);
      },
      skip: skipReason,
    );

    test(
      'MASQUE standard (CONNECT-IP) проходит sing-box check',
      () async {
        final node = _node(
          ProtocolType.masque,
          {
            'port': 443,
            'profile': 'standard',
            'vhttp': 'h3',
            'uri': 'https://masque.example.com/.well-known/masque/ip/*/*/',
            'ip': '172.16.0.2',
            'tls_sni': 'masque.example.com',
            'idle_timeout': '10m',
            'keep_alive_period': '30s',
            'network_list': ['tcp', 'udp'],
          },
          address: 'masque.example.com',
        );
        await _checkConfig(corePath!, node);
      },
      skip: skipReason,
    );

    test(
      'MASQUE cloudflare h2 с MTU 16000 проходит sing-box check',
      () async {
        final node = _node(
          ProtocolType.masque,
          {
            'port': 443,
            'profile': 'cloudflare',
            'vhttp': 'h2',
            'private_key': _masquePrivateKey,
            'public_key': _masquePublicKey,
            'ip': '172.16.0.2',
            'tls_sni': 'www.microsoft.com',
            'mtu': 16000,
            'disable_sni': true,
            'tls_fragment': true,
            'fragment_fallback_delay': '500ms',
            'tls_record_fragment': true,
          },
        );
        await _checkConfig(corePath!, node);
      },
      skip: skipReason,
    );
  });
}

ServerNode _nodeFor(ProtocolType protocol) {
  return switch (protocol) {
    ProtocolType.shadowsocks => _node(
        protocol,
        {
          'server_port': 8388,
          'method': '2022-blake3-aes-256-gcm',
          'password': _base64Key(1),
        },
      ),
    ProtocolType.hysteria2 => _node(
        protocol,
        {
          'port': 443,
          'password': 'hy2-password',
          'tls_sni': 'example.com',
          'server_ports': ['20000-30000'],
          'hop_interval': '30s',
          'obfs': {'type': 'salamander', 'password': 'obfs-password'},
        },
      ),
    ProtocolType.amneziaWg => _node(
        protocol,
        {
          'port': 51820,
          'private_key': _base64Key(3),
          'peer_public_key': _base64Key(7),
          'local_address': ['10.0.0.2/32'],
          'jc': 4,
          'jmin': 40,
          'jmax': 70,
          's1': 15,
          's2': 20,
          's3': 16,
          's4': 24,
          'h1': 1024,
          'h2': '2000-3000',
          'i1': '<b 0x0102>',
          'header_protection_key': _base64Key(11),
          'content_padding_addition': '10-40',
          'rekey_after_time': '90-150',
          'random_trailers': true,
          'disable_cookies': true,
          'persistent_keepalive_interval': '15-25',
        },
        address: '1.2.3.4',
      ),
    ProtocolType.vlessReality => _node(
        protocol,
        {
          'port': 443,
          'uuid': _uuid,
          'flow': 'xtls-rprx-vision',
          'tls_sni': 'www.microsoft.com',
          'reality': {
            'public_key': _realityPublicKey,
            'short_id': '6ba85179e30d4fc2',
          },
        },
      ),
    ProtocolType.anytls => _node(
        protocol,
        {
          'port': 443,
          'password': 'anytls-password',
          'tls_sni': 'example.com',
          'utls_fingerprint': 'firefox',
          'idle_session_check_interval': '30s',
          'idle_session_timeout': '45s',
          'min_idle_session': 2,
        },
      ),
    ProtocolType.naive => _node(
        protocol,
        {
          'port': 8443,
          'username': 'user1',
          'password': 'naive-password',
          'tls_sni': 'cdn.example.com',
        },
      ),
    ProtocolType.wireguard => _node(
        protocol,
        {
          'port': 51820,
          'private_key': _base64Key(13),
          'peer_public_key': _base64Key(17),
          'local_address': ['10.0.0.2/32'],
          'persistent_keepalive_interval': 25,
        },
        address: '1.2.3.5',
      ),
    ProtocolType.vless => _node(
        protocol,
        {
          'port': 443,
          'uuid': _uuid,
          'tls_sni': 'example.com',
        },
      ),
    ProtocolType.tuic => _node(
        protocol,
        {
          'port': 443,
          'uuid': _uuid,
          'password': 'tuic-password',
          'tls_sni': 'example.com',
        },
      ),
    ProtocolType.vmess => _node(
        protocol,
        {
          'port': 443,
          'uuid': _uuid,
          'security': 'auto',
        },
      ),
    ProtocolType.shadowTls => _node(
        protocol,
        {
          'port': 443,
          'method': '2022-blake3-aes-256-gcm',
          'password': _base64Key(19),
          'shadowtls_password': 'shadowtls-password',
          'shadowtls_version': 3,
          'tls_sni': 'www.microsoft.com',
        },
      ),
    ProtocolType.trojan => _node(
        protocol,
        {
          'port': 443,
          'password': 'trojan-password',
          'tls_sni': 'example.com',
          'multiplex': {'enabled': true, 'protocol': 'smux'},
        },
      ),
    ProtocolType.trusttunnel => _node(
        protocol,
        {
          'port': 443,
          'username': 'trusttunnel-user',
          'password': 'trusttunnel-password',
          'tls_sni': 'vpn.example.com',
          'utls_fingerprint': 'chrome',
        },
      ),
    ProtocolType.masque => _node(
        protocol,
        {
          'port': 443,
          'profile': 'cloudflare',
          'vhttp': 'h3',
          'private_key': _masquePrivateKey,
          'public_key': _masquePublicKey,
          'ip': '172.16.0.2',
          'ipv6': '2606:4700:110:8a36:df92:102a:9602:fa18',
          'tls_sni': 'www.microsoft.com',
        },
      ),
    ProtocolType.olcrtc => _node(
        protocol,
        {
          'provider': 'jitsi',
          'room_id': 'https://meet.jit.si/fetu-core-check',
          'key': '0123456789abcdef' * 4,
          'transport': 'datachannel',
        },
      ),
    ProtocolType.stormdns => _node(
        protocol,
        {
          'domains': ['example.com'],
          'encryption_method': 5,
          'key': 'stormdns-core-check-key',
          'resolvers': ['1.1.1.1'],
        },
      ),
    ProtocolType.mieru =>
      throw StateError('Mieru не входит в supportedProtocols'),
  };
}

ServerNode _node(
  ProtocolType protocol,
  Map<String, dynamic> config, {
  String address = 'example.com',
}) =>
    ServerNode(
      id: 'core-${protocol.name}',
      name: '${protocol.displayName} Core Check',
      countryCode: 'DE',
      address: address,
      protocol: protocol,
      config: config,
    );

Future<void> _checkConfig(String corePath, ServerNode node) async {
  final config = SingBoxConfigGenerator.generate(
    node,
    moduleEndpoints: const {
      'olcrtc': TransportModuleEndpoint(host: '127.0.0.1', port: 1081),
      'stormdns': TransportModuleEndpoint(host: '127.0.0.1', port: 1082),
    },
  );
  await _checkRawConfig(corePath, node.protocol.name, config);
}

Future<void> _checkRawConfig(
  String corePath,
  String label,
  String config,
) async {
  final dir = Directory.systemTemp.createTempSync('fetu-core-check-');
  try {
    final file = File('${dir.path}/$label.json');
    file.writeAsStringSync(config);
    final result = await Process.run(corePath, ['check', '-c', file.path]);
    expect(
      result.exitCode,
      0,
      reason: '$label config rejected by core:\n'
          'stdout: ${result.stdout}\nstderr: ${result.stderr}\n'
          'config: $config',
    );
  } finally {
    dir.deleteSync(recursive: true);
  }
}
