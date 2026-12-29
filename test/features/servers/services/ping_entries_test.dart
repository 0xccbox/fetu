import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/subscription/models/node_domain_entry.dart';
import 'package:fetu/features/subscription/models/node_entry.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const node = SubscriptionNode(
    id: 'nl-1',
    name: 'Netherlands',
    country: 'NL',
    entries: [
      NodeEntry(
        id: 'cascade-a',
        address: 'a.example',
        ports: {'vless': 8443},
      ),
      NodeEntry(
        id: 'cascade-b',
        address: 'b.example',
        ports: {'vless': 9443},
      ),
    ],
    protocols: [
      NodeProtocol(
        type: 'vless',
        port: 443,
        credentials: {'uuid': 'u', 'sni': 'shared.example'},
        reality: {'public_key': 'pk', 'server_name': 'shared.example'},
      ),
    ],
  );

  test('пинг и протоколы выбирают лучшую дверь среди всех входов', () async {
    final probed = <String>[];
    final ping = PingService(
      tcpProbe: (host, port, _) async {
        probed.add('$host:$port');
        if (host == 'a.example') return const Duration(milliseconds: 80);
        if (host == 'b.example') return const Duration(milliseconds: 20);
        return null;
      },
    );

    final sample = await ping.measureNode(node);
    expect(probed, containsAll(['a.example:8443', 'b.example:9443']));
    expect(sample.isReachable, isTrue);
    expect(sample.latencyMs, 20);

    final protocols = await ping.measureProtocols(node);
    expect(protocols[ProtocolType.vlessReality], 20);
  });

  test('порт из двери работает, даже если у протокола порт не задан', () async {
    const doorOnlyPort = SubscriptionNode(
      id: 'nl-2',
      name: 'Netherlands',
      country: 'NL',
      entries: [
        NodeEntry(
          id: 'a',
          address: 'a.example',
          ports: {'vless': 8443},
        ),
      ],
      protocols: [
        NodeProtocol(
          type: 'vless',
          port: 0,
          credentials: {'uuid': 'u', 'sni': 'shared.example'},
          reality: {'public_key': 'pk', 'server_name': 'shared.example'},
        ),
      ],
    );

    final ping = PingService(
      tcpProbe: (host, port, _) async {
        expect('$host:$port', 'a.example:8443');
        return const Duration(milliseconds: 15);
      },
    );

    final sample = await ping.measureNode(doorOnlyPort);
    expect(sample.latencyMs, 15);
  });

  test('адрес протокола важнее адреса двери при пинге узла с входами',
      () async {
    const cdnNode = SubscriptionNode(
      id: 'nl-cdn',
      name: 'Netherlands CDN',
      country: 'NL',
      entries: [
        NodeEntry(
          id: 'door-a',
          address: 'door.example',
          ports: {'vless': 8443},
        ),
      ],
      protocols: [
        NodeProtocol(
          type: 'vless',
          port: 443,
          address: 'cdn.example',
          credentials: {'uuid': 'u', 'sni': 'cdn.example'},
        ),
      ],
    );
    final probed = <String>[];
    final ping = PingService(
      tcpProbe: (host, port, _) async {
        probed.add('$host:$port');
        return host == 'cdn.example' ? const Duration(milliseconds: 25) : null;
      },
    );

    final sample = await ping.measureNode(cdnNode);
    expect(sample.isReachable, isTrue);
    expect(sample.latencyMs, 25);
    expect(probed, contains('cdn.example:8443'));
    expect(probed, isNot(contains('door.example:8443')));
  });

  test('UDP-only TrustTunnel/MASQUE не получают TCP-зонд', () async {
    const udpOnly = SubscriptionNode(
      id: 'udp-only',
      name: 'UDP only',
      protocols: [
        NodeProtocol(
          type: 'trusttunnel',
          port: 443,
          credentials: {
            'username': 'u',
            'password': 'p',
            'tls_sni': 'vpn.example',
            'quic': true,
          },
        ),
        NodeProtocol(
          type: 'masque',
          port: 443,
          credentials: {
            'profile': 'standard',
            'vhttp': 'h3',
            'ip': '172.16.0.2',
            'uri': 'https://masque.example/.well-known/masque/ip/*/*/',
          },
        ),
      ],
    );
    var probed = 0;
    final ping = PingService(
      tcpProbe: (host, port, _) async {
        probed++;
        return const Duration(milliseconds: 10);
      },
    );

    expect(PingService.hasTcpPorts(udpOnly), isFalse);
    final sample = await ping.measureNode(udpOnly);
    expect(sample.isReachable, isFalse);
    expect(await ping.measureProtocols(udpOnly), isEmpty);
    expect(probed, 0);
  });

  test('TCP-capable TrustTunnel/MASQUE профили пингуются', () async {
    const tcpCapable = SubscriptionNode(
      id: 'tcp-capable',
      name: 'TCP capable',
      domains: [
        NodeDomainEntry(address: 'vpn.example', priority: 1),
      ],
      protocols: [
        NodeProtocol(
          type: 'trusttunnel',
          port: 443,
          credentials: {
            'username': 'u',
            'password': 'p',
            'tls_sni': 'vpn.example',
          },
        ),
        NodeProtocol(
          type: 'masque',
          port: 8443,
          credentials: {
            'profile': 'cloudflare',
            'vhttp': 'auto',
            'private_key': 'k',
            'public_key': 'p',
            'ip': '172.16.0.2',
          },
        ),
      ],
    );
    final probed = <String>[];
    final ping = PingService(
      tcpProbe: (host, port, _) async {
        probed.add('$host:$port');
        return const Duration(milliseconds: 25);
      },
    );

    expect(PingService.hasTcpPorts(tcpCapable), isTrue);
    final protocols = await ping.measureProtocols(tcpCapable);
    expect(probed, containsAll(['vpn.example:443', 'vpn.example:8443']));
    expect(protocols[ProtocolType.trusttunnel], 25);
    expect(protocols[ProtocolType.masque], 25);
  });

  test('порт протокола вне диапазона 1..65535 не пингуется', () async {
    const invalidPort = SubscriptionNode(
      id: 'bad-port',
      name: 'Bad port',
      entries: [],
      domains: [],
      protocols: [
        NodeProtocol(
          type: 'vless',
          port: 70000,
          credentials: {'uuid': 'u'},
        ),
      ],
    );
    var probed = 0;
    final ping = PingService(
      tcpProbe: (host, port, _) async {
        probed++;
        return const Duration(milliseconds: 10);
      },
    );

    expect(PingService.hasTcpPorts(invalidPort), isFalse);
    final sample = await ping.measureNode(invalidPort);
    expect(sample.isReachable, isFalse);
    expect(probed, 0);
  });
}
