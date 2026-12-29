import 'package:fetu/core/transports/olcrtc_config.dart';
import 'package:fetu/core/transports/olcrtc_yaml_builder.dart';
import 'package:fetu/core/transports/transport_module_runtime.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:flutter_test/flutter_test.dart';

const _key = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

Map<String, dynamic> _base([Map<String, dynamic> extra = const {}]) => {
      'provider': 'jitsi',
      'room_id': 'https://meet.jit.si/fetu-room',
      'key': _key,
      ...extra,
    };

void main() {
  group('OlcRtcConfig.normalize', () {
    test('приводит алиасы, дефолты и числовые поля', () {
      final result = OlcRtcConfig.normalize({
        'auth_provider': 'JITSI',
        'net_transport': 'VP8CHANNEL',
        'room': ' room-1 ',
        'channel': 'ch-1',
        'crypto_key': _key,
        'vp8-fps': '45',
        'vp8-batch': '32',
        'dns': '1.1.1.1',
        'debug': 'yes',
        'udp': '0',
        'direct': 'domain:example.com\nfull:api.example.com',
        'unknown_field': 'dropped',
      });
      expect(result['provider'], 'jitsi');
      expect(result['transport'], 'vp8channel');
      expect(result['room_id'], 'room-1');
      expect(result['channel_id'], 'ch-1');
      expect(result['key'], _key);
      expect(result['vp8_fps'], 45);
      expect(result['vp8_batch_size'], 32);
      expect(result['dns_server'], '1.1.1.1');
      expect(result['debug'], isTrue);
      expect(result['udp'], isFalse);
      expect(
        result['direct_rules'],
        ['domain:example.com', 'full:api.example.com'],
      );
      expect(result.containsKey('unknown_field'), isFalse);
    });

    test('поддерживает транспортные алиасы seichannel/videochannel', () {
      final sei = OlcRtcConfig.normalize(
        _base({
          'transport': 'seichannel',
          'fps': '60',
          'batch': '64',
          'frag': '900',
          'ack-ms': '2000',
        }),
      );
      expect(sei['sei_fps'], 60);
      expect(sei['sei_batch_size'], 64);
      expect(sei['sei_fragment_size'], 900);
      expect(sei['sei_ack_timeout_ms'], 2000);
      final video = OlcRtcConfig.normalize(
        _base({
          'transport': 'videochannel',
          'fps': '25',
          'video-w': 1280,
          'video-h': 720,
          'video-codec': 'tile',
          'video-qr-recovery': 'high',
        }),
      );
      expect(video['video_fps'], 25);
      expect(video['video_width'], 1280);
      expect(video['video_height'], 720);
      expect(video['video_codec'], 'tile');
      expect(video['video_qr_recovery'], 'high');
    });

    test('по умолчанию datachannel и udp=false', () {
      final result = OlcRtcConfig.normalize(_base());
      expect(result['transport'], 'datachannel');
      expect(result['udp'], isFalse);
    });
  });

  group('OlcRtcConfig.validate', () {
    test('принимает валидный профиль и direct engine', () {
      expect(() => OlcRtcConfig.validate(_base()), returnsNormally);
      expect(
        () => OlcRtcConfig.validate(
          _base({
            'provider': 'none',
            'engine_url': 'https://engine.example.com/ws',
            'engine_name': 'custom',
            'engine_token': 'secret-token',
            'token': 'provider-token',
          }),
        ),
        returnsNormally,
      );
    });

    test('отклоняет провайдера, транспорт, комнату и ключ', () {
      void expectInvalid(Map<String, dynamic> config, String messagePart) {
        expect(
          () => OlcRtcConfig.validate(config),
          throwsA(
            isA<TransportModuleException>()
                .having(
                  (e) => e.code,
                  'code',
                  TransportModuleErrorCode.invalidConfig,
                )
                .having((e) => e.message, 'message', contains(messagePart)),
          ),
        );
      }

      expectInvalid(_base({'provider': 'unknown'}), 'provider');
      expectInvalid(_base({'provider': ''}), 'provider');
      expectInvalid(_base({'transport': 'carrierpigeon'}), 'transport');
      expectInvalid(_base({'room_id': '  '}), 'room_id');
      expectInvalid(_base({'key': 'abc'}), '64 hex');
      expectInvalid(_base({'key': 'z' * 64}), '64 hex');
      expectInvalid(_base({'provider': 'none'}), 'engine_url');
      expectInvalid(
        _base({'provider': 'none', 'engine_url': 'ftp://bad'}),
        'engine_url',
      );
      expectInvalid(_base({'udp': true}), 'UDP');
      expectInvalid(_base({'token': 'bad\ntoken'}), 'token');
      expectInvalid(_base({'channel_id': 'x' * 257}), 'channel_id');
    });

    test('отклоняет параметры полос вне диапазонов', () {
      for (final entry in <String, Object>{
        'vp8_fps': 0,
        'vp8_batch_size': 2048,
        'sei_fps': 241,
        'sei_batch_size': 0,
        'sei_fragment_size': 70000,
        'sei_ack_timeout_ms': 50,
        'video_width': 8,
        'video_height': 5000,
        'video_fps': 0,
        'video_qr_size': 0,
        'video_tile_module': 300,
        'video_tile_rs': 201,
        'liveness_interval': 0,
        'liveness_timeout': 0,
        'liveness_failures': 101,
      }.entries) {
        expect(
          () => OlcRtcConfig.validate(_base({entry.key: entry.value})),
          throwsA(isA<TransportModuleException>()),
          reason: '${entry.key}=${entry.value} должен быть отклонён',
        );
      }
    });

    test('проверяет codec, recovery, длительность и direct_rules', () {
      expect(
        () => OlcRtcConfig.validate(_base({'video_codec': 'vp9'})),
        throwsA(isA<TransportModuleException>()),
      );
      expect(
        () => OlcRtcConfig.validate(_base({'video_qr_recovery': 'ultra'})),
        throwsA(isA<TransportModuleException>()),
      );
      expect(
        () => OlcRtcConfig.validate(_base({'max_session_duration': '6 hours'})),
        throwsA(isA<TransportModuleException>()),
      );
      expect(
        () => OlcRtcConfig.validate(
          _base({
            'direct_rules': ['domain:a\nb'],
          }),
        ),
        throwsA(isA<TransportModuleException>()),
      );
      expect(
        () => OlcRtcConfig.validate(
          _base({
            'direct_rules': ['domain:example.com', '10.0.0.0/8'],
            'max_session_duration': '6h',
            'video_codec': 'qrcode',
            'video_qr_recovery': 'medium',
          }),
        ),
        returnsNormally,
      );
    });

    test('проверяет DNS-серверы и normalizeDnsEndpoint', () {
      expect(OlcRtcConfig.normalizeDnsEndpoint('1.1.1.1'), '1.1.1.1:53');
      expect(
        OlcRtcConfig.normalizeDnsEndpoint('dns.example:5353'),
        'dns.example:5353',
      );
      expect(
        OlcRtcConfig.normalizeDnsEndpoint('2001:db8::1'),
        '[2001:db8::1]:53',
      );
      expect(
        OlcRtcConfig.normalizeDnsEndpoint('[2001:db8::1]:5353'),
        '[2001:db8::1]:5353',
      );
      expect(
        OlcRtcConfig.normalizeDnsEndpoint('[2001:db8::1]'),
        '[2001:db8::1]:53',
      );
      expect(
        () => OlcRtcConfig.normalizeDnsEndpoint('1.1.1.1:70000'),
        throwsA(isA<TransportModuleException>()),
      );
      expect(
        () => OlcRtcConfig.normalizeDnsEndpoint('[bad'),
        throwsA(isA<TransportModuleException>()),
      );
      expect(
        () => OlcRtcConfig.validate(
          _base({
            'dns_servers': ['1.1.1.1:99999'],
          }),
        ),
        throwsA(isA<TransportModuleException>()),
      );
    });

    test('isAllowedField принимает канонические поля и алиасы', () {
      expect(OlcRtcConfig.isAllowedField('provider'), isTrue);
      expect(OlcRtcConfig.isAllowedField('auth_provider'), isTrue);
      expect(OlcRtcConfig.isAllowedField('ack-ms'), isTrue);
      expect(OlcRtcConfig.isAllowedField('token'), isTrue);
      expect(OlcRtcConfig.isAllowedField('listen_port'), isFalse);
      expect(OlcRtcConfig.isAllowedField('profiles'), isFalse);
    });

    test('дескриптор помечает token и engine_token секретами', () {
      final safety = ProtocolType.olcrtc.transportDescriptor.safety;
      expect(safety.allowedConfigFields, contains('token'));
      expect(safety.redactKeys, containsAll(['key', 'room_id', 'token']));
    });
  });

  group('OlcRtcYamlBuilder', () {
    test('собирает полный YAML для datachannel', () {
      final yaml = OlcRtcYamlBuilder.buildYaml(
        config: _base({
          'token': 'provider-token',
          'channel_id': 'chan-1',
          'dns_servers': ['9.9.9.9', '1.1.1.1'],
          'direct_rules': ['domain:example.com', '10.0.0.0/8'],
          'liveness_interval': 10,
          'liveness_timeout': 15,
          'liveness_failures': 4,
          'max_session_duration': '6h',
          'debug': true,
        }),
        host: '127.0.0.1',
        port: 10808,
        dnsServers: const ['8.8.8.8'],
      );
      expect(yaml, contains('mode: cnc\n'));
      expect(yaml, contains('auth:\n  provider: "jitsi"\n'));
      expect(yaml, contains('  token: "provider-token"\n'));
      expect(yaml, contains('room:\n  id: "https://meet.jit.si/fetu-room"\n'));
      expect(yaml, contains('  channel: "chan-1"\n'));
      expect(yaml, contains('crypto:\n  key: "$_key"\n'));
      expect(yaml, contains('  transport: "datachannel"\n'));
      expect(yaml, contains('  dns: "9.9.9.9:53"\n'));
      expect(yaml, contains('socks:\n  host: "127.0.0.1"\n  port: 10808\n'));
      expect(yaml, contains('udp:\n  enabled: false\n'));
      expect(yaml, contains('route:\n  direct:\n'));
      expect(yaml, contains('    - "domain:example.com"\n'));
      expect(yaml, contains('    - "10.0.0.0/8"\n'));
      expect(yaml, contains('liveness:\n  interval: 10s\n'));
      expect(yaml, contains('  timeout: 15s\n'));
      expect(yaml, contains('  failures: 4\n'));
      expect(yaml, contains('lifecycle:\n  max_session_duration: "6h"\n'));
      expect(yaml, contains('debug: true\n'));
      expect(yaml, isNot(contains('vp8:')));
      expect(yaml, isNot(contains('sei:')));
      expect(yaml, isNot(contains('video:')));
    });

    test('добавляет секции транспортов и direct engine', () {
      final vp8 = OlcRtcYamlBuilder.buildYaml(
        config: _base({'transport': 'vp8channel'}),
        host: '127.0.0.1',
        port: 1080,
        dnsServers: const [],
      );
      expect(vp8, contains('vp8:\n  fps: 60\n  batch_size: 64\n'));
      expect(vp8, contains('  dns: "1.1.1.1:53"\n'));

      final sei = OlcRtcYamlBuilder.buildYaml(
        config: _base({
          'transport': 'seichannel',
          'sei_fps': 24,
          'sei_batch_size': 32,
          'sei_fragment_size': 800,
          'sei_ack_timeout_ms': 1500,
        }),
        host: '127.0.0.1',
        port: 1080,
        dnsServers: const [],
      );
      expect(sei, contains('sei:\n  fps: 24\n  batch_size: 32\n'));
      expect(sei, contains('  fragment_size: 800\n'));
      expect(sei, contains('  ack_timeout_ms: 1500\n'));

      final video = OlcRtcYamlBuilder.buildYaml(
        config: _base({
          'transport': 'videochannel',
          'video_width': 1280,
          'video_height': 720,
          'video_fps': 25,
          'video_codec': 'tile',
          'video_qr_size': 512,
          'video_qr_recovery': 'high',
          'video_tile_module': 30,
          'video_tile_rs': 20,
        }),
        host: '127.0.0.1',
        port: 1080,
        dnsServers: const [],
      );
      expect(video, contains('video:\n  width: 1280\n  height: 720\n'));
      expect(video, contains('  fps: 25\n  codec: "tile"\n'));
      expect(video, contains('  qr_size: 512\n'));
      expect(video, contains('  qr_recovery: "high"\n'));
      expect(video, contains('  tile_module: 30\n  tile_rs: 20\n'));

      final engine = OlcRtcYamlBuilder.buildYaml(
        config: _base({
          'provider': 'none',
          'engine_url': 'https://engine.example/ws',
          'engine_name': 'custom',
          'engine_token': 'engine-secret',
        }),
        host: '127.0.0.1',
        port: 1080,
        dnsServers: const [],
      );
      expect(engine, contains('  engine_url: "https://engine.example/ws"\n'));
      expect(engine, contains('  engine_name: "custom"\n'));
      expect(engine, contains('  engine_token: "engine-secret"\n'));
    });

    test('экранирует YAML-строки и отклоняет невалидный конфиг', () {
      final yaml = OlcRtcYamlBuilder.buildYaml(
        config: _base({'room_id': 'room "quoted"\nline'}),
        host: '127.0.0.1',
        port: 1080,
        dnsServers: const [],
      );
      expect(yaml, contains(r'  id: "room \"quoted\"\nline"'));
      expect(
        () => OlcRtcYamlBuilder.buildYaml(
          config: _base({'key': 'bad'}),
          host: '127.0.0.1',
          port: 1080,
          dnsServers: const [],
        ),
        throwsA(isA<TransportModuleException>()),
      );
    });
  });
}
