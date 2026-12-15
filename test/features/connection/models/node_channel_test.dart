import 'dart:convert';

import 'package:fetu/features/connection/models/node_channel.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/subscription/models/node_domain_entry.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NodeChannelKey', () {
    test('нормализует транспорт и строит стабильный ключ', () {
      expect(NodeChannelKey.of(ProtocolType.anytls, null), 'anytls');
      expect(
        NodeChannelKey.of(ProtocolType.vlessReality, 'raw'),
        'vlessReality:tcp',
      );
      expect(
        NodeChannelKey.of(ProtocolType.vlessReality, 'splithttp'),
        'vlessReality:xhttp',
      );
      expect(NodeChannelKey.of(ProtocolType.vmess, 'websocket'), 'vmess:ws');
      expect(NodeChannelKey.of(ProtocolType.vless, 'gun'), 'vless:grpc');
      expect(NodeChannelKey.of(ProtocolType.vless, 'h2'), 'vless:http');
      expect(NodeChannelKey.of(ProtocolType.vmess, 'mkcp'), 'vmess:kcp');
    });

    test('разбирает ключ на протокол и транспорт', () {
      expect(
        NodeChannelKey.protocolOf('vlessReality:xhttp'),
        ProtocolType.vlessReality,
      );
      expect(NodeChannelKey.transportOf('vlessReality:xhttp'), 'xhttp');
      expect(NodeChannelKey.transportOf('anytls'), isNull);
      expect(NodeChannelKey.protocolOf('unknown'), isNull);
    });

    test(
        'строит систематичные короткие метки для всех протоколов и транспортов',
        () {
      expect(
        NodeChannelKey.label(ProtocolType.vlessReality, 'tcp'),
        'VLESS Reality',
      );
      expect(
        NodeChannelKey.label(ProtocolType.vlessReality, 'raw'),
        'VLESS Reality',
      );
      expect(
        NodeChannelKey.label(ProtocolType.vlessReality, 'xhttp'),
        'Reality XHTTP',
      );
      expect(
        NodeChannelKey.label(ProtocolType.vlessReality, 'ws'),
        'Reality WS',
      );
      expect(
        NodeChannelKey.label(ProtocolType.vlessReality, 'grpc'),
        'Reality gRPC',
      );
      expect(
        NodeChannelKey.label(ProtocolType.vlessReality, 'h2'),
        'Reality H2',
      );
      expect(
        NodeChannelKey.label(ProtocolType.vlessReality, 'httpupgrade'),
        'Reality HTTPUpgrade',
      );
      expect(
        NodeChannelKey.label(ProtocolType.vlessReality, 'mkcp'),
        'Reality mKCP',
      );
      expect(
        NodeChannelKey.label(ProtocolType.vlessReality, 'quic'),
        'Reality QUIC',
      );
      expect(NodeChannelKey.label(ProtocolType.vless, 'tcp'), 'VLESS');
      expect(NodeChannelKey.label(ProtocolType.vless, 'ws'), 'VLESS WS');
      expect(NodeChannelKey.label(ProtocolType.vless, 'xhttp'), 'VLESS XHTTP');
      expect(NodeChannelKey.label(ProtocolType.vless, 'gun'), 'VLESS gRPC');
      expect(NodeChannelKey.label(ProtocolType.vmess, null), 'VMess');
      expect(NodeChannelKey.label(ProtocolType.vmess, 'ws'), 'VMess WS');
      expect(
        NodeChannelKey.label(ProtocolType.hysteria2, null),
        'Hysteria 2',
      );
      expect(
        NodeChannelKey.label(ProtocolType.amneziaWg, null),
        'AmneziaWG',
      );
      expect(NodeChannelKey.label(ProtocolType.anytls, null), 'AnyTLS');
      expect(NodeChannelKey.label(ProtocolType.naive, null), 'NaiveProxy');
      expect(
        NodeChannelKey.label(ProtocolType.shadowsocks, null),
        'Shadowsocks',
      );
      expect(NodeChannelKey.label(ProtocolType.wireguard, null), 'WireGuard');
      expect(NodeChannelKey.label(ProtocolType.tuic, null), 'TUIC');
      expect(NodeChannelKey.label(ProtocolType.shadowTls, null), 'ShadowTLS');
    });
  });

  group('ServerNode.channelKey', () {
    const base = ServerNode(
      id: 'node',
      name: 'Node',
      countryCode: 'DE',
      address: 'example.com',
      protocol: ProtocolType.vlessReality,
      config: {},
    );

    test('без ключа канал совпадает с протоколом (старые сессии)', () {
      expect(base.effectiveChannelKey, 'vlessReality');
      expect(base.channelTransport, isNull);
    });

    test('выделяет транспорт из ключа и нормализует raw', () {
      final raw = base.copyWith(channelKey: 'vlessReality:raw');
      final xhttp = base.copyWith(channelKey: 'vlessReality:xhttp');
      expect(raw.channelTransport, 'tcp');
      expect(xhttp.channelTransport, 'xhttp');
      expect(raw.effectiveChannelKey, 'vlessReality:raw');
    });

    test('ключ переживает сериализацию и старый JSON', () {
      final xhttp = base.copyWith(channelKey: 'vlessReality:xhttp');
      final decoded = ServerNode.fromJson(
        jsonDecode(jsonEncode(xhttp.toJson())) as Map<String, dynamic>,
      );
      expect(decoded.channelKey, 'vlessReality:xhttp');

      final legacyJson = xhttp.toJson()..remove('channel_key');
      final legacy = ServerNode.fromJson(legacyJson);
      expect(legacy.channelKey, isNull);
      expect(legacy.effectiveChannelKey, 'vlessReality');
    });
  });

  group('SubscriptionNode.resolveChannelPreference', () {
    const node = SubscriptionNode(
      id: 'node-1',
      name: 'Germany',
      domains: [NodeDomainEntry(address: 'de.example.com', priority: 1)],
      protocols: [
        NodeProtocol(
          type: 'vless',
          port: 443,
          priority: 1,
          credentials: {'uuid': 'u', 'transport': 'raw'},
          reality: {'public_key': 'pk'},
        ),
        NodeProtocol(
          type: 'vless',
          port: 8443,
          priority: 2,
          credentials: {'uuid': 'u', 'transport': 'xhttp'},
          reality: {'public_key': 'pk'},
        ),
      ],
    );

    test('выбирает точный ключ канала и legacy-ключ по типу', () {
      expect(
        node.resolveChannelPreference('vlessReality:xhttp')?.key,
        'vlessReality:xhttp',
      );
      expect(
        node.resolveChannelPreference('vlessReality')?.key,
        'vlessReality:tcp',
      );
      expect(
        node.resolveChannelPreference('vlessReality:ws')?.key,
        'vlessReality:tcp',
      );
      expect(node.resolveChannelPreference('naive'), isNull);
    });
  });
}
