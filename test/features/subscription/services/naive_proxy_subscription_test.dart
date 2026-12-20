import 'dart:convert';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription_protocol_config_builder.dart';
import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:fetu/features/subscription/services/uri_subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _proxyOutbound(ServerNode node) {
  final config =
      jsonDecode(SingBoxConfigGenerator.generate(node)) as Map<String, dynamic>;
  return (config['outbounds'] as List<dynamic>)
      .cast<Map<String, dynamic>>()
      .firstWhere((outbound) => outbound['tag'] == 'proxy');
}

void main() {
  test('naive+quic:// включает QUIC, UoT и дополнительные заголовки', () {
    final extraHeaders = Uri.encodeComponent(
      'X-Username: user\r\nX-Password: p:w',
    );
    final raw = 'naive+quic://nu:np@quic.example.com'
        '?uot=1&quic_congestion_control=bbr2&insecure_concurrency=2'
        '&extra-headers=$extraHeaders#DE-Naive';

    final sub = UriSubscriptionParser.tryParse(raw)!;
    final server = sub.nodes.single.toServerNode();
    final out = _proxyOutbound(server);

    expect(server.protocol, ProtocolType.naive);
    expect(out['type'], 'naive');
    expect(out['server_port'], 443);
    expect(out['username'], 'nu');
    expect(out['password'], 'np');
    expect(out['quic'], isTrue);
    expect(out['quic_congestion_control'], 'bbr2');
    expect(out['insecure_concurrency'], 2);
    expect(out['udp_over_tcp'], isTrue);
    expect(out['extra_headers'], {
      'X-Username': 'user',
      'X-Password': 'p:w',
    });
    expect(out['tls'], {'enabled': true});
  });

  test('naive+https:// понимает kebab-case UoT и версию 1', () {
    final sub = UriSubscriptionParser.tryParse(
      'naive+https://u:p@naive.example:8443'
      '?udp-over-tcp=true&uot_version=1&quic_congestion_control=bbr2#HTTPS',
    )!;
    final out = _proxyOutbound(sub.nodes.single.toServerNode());

    expect(out['type'], 'naive');
    expect(out['server_port'], 8443);
    expect(out.containsKey('quic'), isFalse);
    expect(out.containsKey('quic_congestion_control'), isFalse);
    expect(out['udp_over_tcp'], {'enabled': true, 'version': 1});
  });

  test('неизвестный алгоритм QUIC отбрасывается, а не ломает конфиг', () {
    final sub = UriSubscriptionParser.tryParse(
      'naive+quic://u:p@naive.example?quic_congestion_control=bbr_standard',
    )!;
    final out = _proxyOutbound(sub.nodes.single.toServerNode());

    expect(out['quic'], isTrue);
    expect(out.containsKey('quic_congestion_control'), isFalse);
  });

  test('naive+https:// без новых параметров не добавляет лишние поля', () {
    final sub = UriSubscriptionParser.tryParse(
      'naive+https://u:p@naive.example?padding=true#HTTPS',
    )!;
    final out = _proxyOutbound(sub.nodes.single.toServerNode());

    expect(out['type'], 'naive');
    expect(out.containsKey('quic'), isFalse);
    expect(out.containsKey('udp_over_tcp'), isFalse);
    expect(out.containsKey('extra_headers'), isFalse);
    expect(out['tls'], {'enabled': true});
  });

  test('sing-box JSON сохраняет UoT, QUIC и extra_headers NaiveProxy',
      () async {
    final payload = jsonEncode({
      'outbounds': [
        {
          'type': 'naive',
          'tag': '🇩🇪 Германия Naive',
          'server': 'naive.example.com',
          'server_port': 8443,
          'username': 'nu',
          'password': 'np',
          'insecure_concurrency': 2,
          'quic': true,
          'quic_congestion_control': 'cubic',
          'udp_over_tcp': {'enabled': true, 'version': 1},
          'extra_headers': {
            'X-Username': ['first', 'second'],
          },
          'tls': {
            'enabled': true,
            'server_name': 'cdn.naive.example',
            'utls': {'enabled': true, 'fingerprint': 'chrome'},
            'alpn': ['h2'],
          },
        },
      ],
    });

    final sub = await SubscriptionParser.parse(payload);
    final out = _proxyOutbound(sub.nodes.single.toServerNode());

    expect(out['type'], 'naive');
    expect(out['server'], 'naive.example.com');
    expect(out['server_port'], 8443);
    expect(out['username'], 'nu');
    expect(out['password'], 'np');
    expect(out['quic'], isTrue);
    expect(out['quic_congestion_control'], 'cubic');
    expect(out['insecure_concurrency'], 2);
    expect(out['udp_over_tcp'], {'enabled': true, 'version': 1});
    expect(out['extra_headers'], {
      'X-Username': ['first', 'second'],
    });
    expect(out['tls'], {
      'enabled': true,
      'server_name': 'cdn.naive.example',
    });
  });

  test('v2: новые поля Naive переживают сохранение и сборку конфига', () {
    final protocol = NodeProtocol.fromJson(const {
      'type': 'naive',
      'port': 443,
      'priority': 4,
      'credentials': {
        'username': 'nu',
        'password': 'np',
        'quic': true,
        'quic_congestion_control': 'reno',
        'udp_over_tcp': {'enabled': true, 'version': 1},
        'extra_headers': {'X-Token': 'secret-value'},
        'tls_sni': 'cdn.naive.example',
      },
    });
    final restored = NodeProtocol.fromJson(
      jsonDecode(jsonEncode(protocol.toJson())) as Map<String, dynamic>,
    );
    final config = SubscriptionProtocolConfigBuilder.build(restored);
    final out = _proxyOutbound(
      ServerNode(
        id: 'naive-v2',
        name: 'DE Naive',
        countryCode: 'DE',
        address: 'naive.example',
        protocol: ProtocolType.naive,
        config: config,
      ),
    );

    expect(out['type'], 'naive');
    expect(out['quic'], isTrue);
    expect(out['quic_congestion_control'], 'reno');
    expect(out['udp_over_tcp'], {'enabled': true, 'version': 1});
    expect(out['extra_headers'], {'X-Token': 'secret-value'});
    expect(out['tls'], {
      'enabled': true,
      'server_name': 'cdn.naive.example',
    });
  });
}
