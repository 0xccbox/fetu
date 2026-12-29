import 'dart:convert';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:fetu/features/subscription/services/panel_json_subscription_parser.dart';
import 'package:fetu/features/subscription/services/panel_yaml_subscription_parser.dart';
import 'package:fetu/features/subscription/services/uri_olcrtc_parser.dart';
import 'package:fetu/features/subscription/services/uri_stormdns_parser.dart';
import 'package:fetu/features/subscription/services/uri_subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

const _key = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

String _stormUri(Map<String, dynamic> profile, {String scheme = 'stormdns'}) {
  final payload =
      base64Url.encode(utf8.encode(jsonEncode(profile))).replaceAll('=', '');
  return '$scheme://$payload';
}

void main() {
  group('UriOlcRtcParser', () {
    test('разбирает datachannel URI с MIMO-именем', () {
      final node = UriOlcRtcParser.parse(
        'olcrtc://wbstream?datachannel@room-01#$_key\$My Node',
      );
      expect(node, isNotNull);
      expect(node!.name, 'My Node');
      expect(node.protocols.single.type, 'olcrtc');
      expect(node.protocols.single.port, 0);
      final credentials = node.protocols.single.credentials;
      expect(credentials['provider'], 'wbstream');
      expect(credentials['transport'], 'datachannel');
      expect(credentials['room_id'], 'room-01');
      expect(credentials['key'], _key);
      expect(credentials['udp'], isFalse);
      expect(node.toServerNode().protocol, ProtocolType.olcrtc);
    });

    test('разбирает параметры транспортов vp8/sei/video', () {
      final vp8 = UriOlcRtcParser.parse(
        'olcrtc://wbstream?vp8channel<vp8-fps=60&vp8-batch=64>@room#$_key\$V',
      );
      expect(vp8!.protocols.single.credentials['vp8_fps'], 60);
      expect(vp8.protocols.single.credentials['vp8_batch_size'], 64);

      final sei = UriOlcRtcParser.parse(
        'olcrtc://telemost?seichannel<fps=30&batch=32&frag=900&ack-ms=2000>'
        '@room#$_key\$S',
      );
      expect(sei!.protocols.single.credentials['sei_fps'], 30);
      expect(sei.protocols.single.credentials['sei_batch_size'], 32);
      expect(sei.protocols.single.credentials['sei_fragment_size'], 900);
      expect(sei.protocols.single.credentials['sei_ack_timeout_ms'], 2000);

      final video = UriOlcRtcParser.parse(
        'olcrtc://telemost?videochannel<video-w=1280&video-h=720&video-fps=25'
        '&video-codec=tile&video-qr-size=512&video-qr-recovery=high'
        '&video-tile-module=30&video-tile-rs=20>@room#$_key\$Vid',
      );
      final c = video!.protocols.single.credentials;
      expect(c['video_width'], 1280);
      expect(c['video_height'], 720);
      expect(c['video_fps'], 25);
      expect(c['video_codec'], 'tile');
      expect(c['video_qr_size'], 512);
      expect(c['video_qr_recovery'], 'high');
      expect(c['video_tile_module'], 30);
      expect(c['video_tile_rs'], 20);
    });

    test('отклоняет битые и небезопасные URI', () {
      for (final line in [
        'olcrtc://jitsi?datachannel@room#short',
        'olcrtc://unknown?datachannel@room#$_key',
        'olcrtc://jitsi?badtransport@room#$_key',
        'olcrtc://jitsi?datachannel@#$_key',
        'olcrtc://jitsi?datachannel@room',
        'olcrtc://jitsi?datachannel<vp8-fps=abc>@room#$_key',
        'olcrtc://jitsi?datachannel<vp8-fps=60>extra@room#$_key',
        'olcrtc://jitsi?datachannel@room#$_key\$name\nsecond',
        'olcrtc://none?datachannel@room#$_key',
      ]) {
        expect(UriOlcRtcParser.parse(line), isNull, reason: line);
      }
    });
  });

  group('UriStormDnsParser', () {
    test('разбирает whitedns.profile v1', () {
      final node = UriStormDnsParser.parse(
        _stormUri({
          'schema': 'whitedns.profile',
          'version': 1,
          'profile': {
            'name': 'Storm Node',
            'server': {
              'domain': 'v.example.com',
              'encryption_key': 'storm-key',
              'encryption_method': 5,
            },
            'resolvers': ['1.1.1.1', '8.8.8.8'],
          },
        }),
      );
      expect(node, isNotNull);
      expect(node!.name, 'Storm Node');
      expect(node.protocols.single.type, 'stormdns');
      final c = node.protocols.single.credentials;
      expect(c['domains'], ['v.example.com']);
      expect(c['key'], 'storm-key');
      expect(c['encryption_method'], 5);
      expect(c['resolvers'], ['1.1.1.1', '8.8.8.8']);
      expect(node.toServerNode().protocol, ProtocolType.stormdns);
    });

    test('поддерживает masterdns и простой JSON fallback', () {
      final node = UriStormDnsParser.parse(
        _stormUri(
          {
            'name': 'Fallback',
            'domains': ['a.example.com'],
            'encryption_key': 'key-1',
            'data_encryption_method': 3,
            'dns_servers': ['9.9.9.9'],
          },
          scheme: 'masterdns',
        ),
      );
      expect(node, isNotNull);
      expect(node!.name, 'Fallback');
      expect(node.protocols.single.credentials['encryption_method'], 3);
      expect(node.protocols.single.credentials['resolvers'], ['9.9.9.9']);
    });

    test('имя по умолчанию берётся из домена', () {
      final node = UriStormDnsParser.parse(
        _stormUri({
          'domains': ['v.example.com'],
          'key': 'key-1',
          'encryption_method': 5,
        }),
      );
      expect(node!.name, 'v.example.com');
    });

    test('отклоняет небезопасные методы, схемы и битый base64', () {
      for (final profile in <Map<String, dynamic>>[
        {
          'schema': 'whitedns.profile',
          'version': 1,
          'profile': {
            'server': {
              'domain': 'v.example.com',
              'encryption_key': 'key',
              'encryption_method': 0,
            },
          },
        },
        {
          'schema': 'whitedns.profile',
          'version': 1,
          'profile': {
            'server': {
              'domain': 'v.example.com',
              'encryption_key': 'key',
              'encryption_method': 1,
            },
          },
        },
        {
          'schema': 'whitedns.profile',
          'version': 2,
          'profile': {
            'server': {
              'domain': 'v.example.com',
              'encryption_key': 'key',
              'encryption_method': 5,
            },
          },
        },
        {
          'schema': 'other',
          'domains': ['v.example.com'],
        },
        {
          'domains': ['bad domain'],
          'key': 'k',
          'encryption_method': 5,
        },
        {
          'domains': ['v.example.com'],
          'key': '',
          'encryption_method': 5,
        },
      ]) {
        expect(
          UriStormDnsParser.parse(_stormUri(profile)),
          isNull,
          reason: '$profile',
        );
      }
      expect(UriStormDnsParser.parse('stormdns://not-base64!!!'), isNull);
      expect(UriStormDnsParser.parse('stormdns://'), isNull);
      expect(UriStormDnsParser.parse('olcrtc://x'), isNull);
    });
  });

  group('UriSubscriptionParser — модульные подписки', () {
    test('разбирает смешанный список с olcrtc и stormdns', () {
      final sub = UriSubscriptionParser.tryParse(
        [
          'olcrtc://jitsi?datachannel@room-1#$_key\$Olc Node',
          _stormUri({
            'schema': 'whitedns.profile',
            'version': 1,
            'profile': {
              'name': 'Storm Node',
              'server': {
                'domain': 'v.example.com',
                'encryption_key': 'key',
                'encryption_method': 5,
              },
            },
          }),
        ].join('\n'),
      );
      expect(sub, isNotNull);
      expect(sub!.nodes, hasLength(2));
      expect(
        sub.nodes.map((n) => n.protocols.single.protocolType),
        containsAll([ProtocolType.olcrtc, ProtocolType.stormdns]),
      );
    });

    test('sub.md: глобальное #name и локальные ##name у OlcRTC', () {
      final sub = UriSubscriptionParser.tryParse('''
#name: My Olc Sub
#refresh: 10m
olcrtc://wbstream?datachannel@room-1#$_key\$MIMO One
##name: RU-1
##color: #4A90E2
##comment: first

olcrtc://jitsi?datachannel@room-2#$_key\$MIMO Two
##name: DE-Backup
''');
      expect(sub, isNotNull);
      expect(sub!.name, 'My Olc Sub');
      expect(sub.nodes.map((n) => n.name), ['RU-1', 'DE-Backup']);
      expect(sub.nodes.first.protocols.single.credentials['room_id'], 'room-1');
    });

    test('sub.md: метаданные не применяются к другим протоколам', () {
      const vless =
          'vless://550e8400-e29b-41d4-a716-446655440000@example.com:443'
          '?security=tls&sni=example.com#Original';
      final sub = UriSubscriptionParser.tryParse('''
#name: Comment Name
$vless
##name: Should Not Apply
''');
      expect(sub, isNotNull);
      expect(sub!.name, isEmpty);
      expect(sub.nodes.single.name, 'Original');
    });
  });

  group('JSON v2 и панельные форматы', () {
    test('SubscriptionNode.fromJson понимает credentials модулей', () {
      final olc = SubscriptionNode.fromJson(const {
        'id': 'olc',
        'name': 'Olc',
        'domains': [
          {'address': 'room-1', 'priority': 1, 'type': 'domain'},
        ],
        'protocols': [
          {
            'type': 'olc-rtc',
            'port': 0,
            'credentials': {
              'provider': 'jitsi',
              'transport': 'vp8channel',
              'room_id': 'room-1',
              'key': _key,
              'token': 'tok',
              'udp': false,
              'vp8_fps': 30,
            },
          },
        ],
      });
      expect(olc.protocols.single.protocolType, ProtocolType.olcrtc);
      expect(olc.toServerNode().config['provider'], 'jitsi');
      expect(olc.toServerNode().config['vp8_fps'], 30);
      expect(olc.toServerNode().config['token'], 'tok');

      final storm = SubscriptionNode.fromJson(const {
        'id': 'storm',
        'name': 'Storm',
        'domains': [
          {'address': 'v.example.com', 'priority': 1, 'type': 'domain'},
        ],
        'protocols': [
          {
            'type': 'storm-dns',
            'port': 0,
            'credentials': {
              'domains': ['v.example.com'],
              'encryption_method': 4,
              'key': 'k',
              'resolvers': ['1.1.1.1'],
            },
          },
        ],
      });
      expect(storm.protocols.single.protocolType, ProtocolType.stormdns);
      expect(storm.toServerNode().config['encryption_method'], 4);
    });

    test('sing-box JSON outbound olcrtc/stormdns', () {
      final sub = PanelJsonSubscriptionParser.tryParseDecoded({
        'outbounds': [
          {
            'type': 'olcrtc',
            'tag': 'Olc JSON',
            'auth': {'provider': 'jitsi', 'token': 'tok'},
            'room': {'id': 'room-json', 'channel': 'ch'},
            'crypto': {'key': _key},
            'net': {'transport': 'vp8channel', 'dns': '8.8.8.8'},
            'engine': {
              'name': 'custom',
              'url': 'https://engine.example',
              'token': 'etok',
            },
            'liveness': {
              'interval': 10,
              'timeout': 15,
              'failures': 4,
            },
            'lifecycle': {'max_session_duration': '6h'},
          },
          {
            'type': 'stormdns',
            'tag': 'Storm JSON',
            'domains': ['v.example.com'],
            'encryption_method': 5,
            'key': 'storm-key',
            'resolvers': ['1.1.1.1'],
          },
        ],
      });
      expect(sub, isNotNull);
      expect(sub!.nodes, hasLength(2));
      final olc = sub.nodes.firstWhere(
        (n) => n.protocols.single.protocolType == ProtocolType.olcrtc,
      );
      expect(olc.name, 'Olc JSON');
      final c = olc.protocols.single.credentials;
      expect(c['token'], 'tok');
      expect(c['channel_id'], 'ch');
      expect(c['transport'], 'vp8channel');
      expect(c['dns_server'], '8.8.8.8');
      expect(c['engine_url'], 'https://engine.example');
      expect(c['engine_token'], 'etok');
      expect(c['liveness_interval'], 10);
      expect(c['max_session_duration'], '6h');
      final storm = sub.nodes.firstWhere(
        (n) => n.protocols.single.protocolType == ProtocolType.stormdns,
      );
      expect(storm.name, 'Storm JSON');
      expect(storm.protocols.single.credentials['encryption_method'], 5);
    });

    test('YAML proxies olcrtc/stormdns без server/port', () {
      final sub = PanelYamlSubscriptionParser.tryParse('''
proxies:
  - name: Olc YAML
    type: olcrtc
    provider: jitsi
    room_id: room-yaml
    key: $_key
  - name: Storm YAML
    type: stormdns
    domains: [v.example.com]
    encryption_method: 5
    key: storm-key
    resolvers: [1.1.1.1]
''');
      expect(sub, isNotNull);
      expect(sub!.nodes, hasLength(2));
      expect(sub.nodes[0].name, 'Olc YAML');
      expect(sub.nodes[0].protocols.single.protocolType, ProtocolType.olcrtc);
      expect(sub.nodes[1].protocols.single.protocolType, ProtocolType.stormdns);
    });
  });

  group('Модульные узлы с дверями', () {
    test('toProtocolCandidates не требует порта для module-протоколов', () {
      final node = SubscriptionNode.fromJson(const {
        'id': 'mod',
        'name': 'Module Door',
        'domains': [
          {'address': 'door.example.com', 'priority': 1, 'type': 'domain'},
        ],
        'entries': [
          {
            'id': 'door-1',
            'address': 'door.example.com',
            'status': 'active',
            'priority': 1,
          },
        ],
        'protocols': [
          {
            'type': 'olcrtc',
            'port': 0,
            'credentials': {
              'provider': 'jitsi',
              'room_id': 'room-door',
              'key': _key,
            },
          },
        ],
      });
      final candidates = node.toProtocolCandidates();
      expect(candidates, isNotEmpty);
      expect(candidates.first.protocol, ProtocolType.olcrtc);
      expect(candidates.first.address, 'door.example.com');
      expect(candidates.first.config['room_id'], 'room-door');
    });
  });
}
