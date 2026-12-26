import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const node = SubscriptionNode(
    id: 'srv-1',
    name: 'Server 1',
    country: 'NL',
    protocols: [
      NodeProtocol(
        type: 'vless',
        port: 443,
        address: '203.0.113.10',
        credentials: {'uuid': 'u'},
      ),
      NodeProtocol(
        type: 'trojan',
        port: 8443,
        address: '203.0.113.10',
        credentials: {'password': 'p'},
      ),
    ],
  );

  test('активный туннель: bypass=false делает узел недоступным без tcpProbe',
      () async {
    var tcpProbeCalls = 0;
    final bypassCalls = <String>[];
    final ping = PingService(
      isTunnelActive: () => true,
      bypassTcpProbe: (host, port, _) async {
        bypassCalls.add('$host:$port');
        return false;
      },
      tcpProbe: (_, __, ___) async {
        tcpProbeCalls++;
        return const Duration(milliseconds: 5);
      },
    );

    expect(PingService.hasTcpPorts(node), isTrue);
    final sample = await ping.measureNode(node);
    expect(sample.isReachable, isFalse);
    expect(sample.latencyMs, isNull);
    expect(tcpProbeCalls, 0);
    expect(bypassCalls, isNotEmpty);

    final protocols = await ping.measureProtocols(node, forceRefresh: true);
    expect(protocols, isEmpty);
    expect(tcpProbeCalls, 0);
  });

  test('активный туннель: bypass=true даёт reachable и реальный RTT', () async {
    var tcpProbeCalls = 0;
    final ping = PingService(
      isTunnelActive: () => true,
      bypassTcpProbe: (_, __, ___) async {
        await Future<void>.delayed(const Duration(milliseconds: 30));
        return true;
      },
      tcpProbe: (_, __, ___) async {
        tcpProbeCalls++;
        return const Duration(milliseconds: 1);
      },
    );

    final sample = await ping.measureNode(node);
    expect(sample.isReachable, isTrue);
    expect(sample.latencyMs, greaterThanOrEqualTo(25));
    expect(tcpProbeCalls, 0);
  });

  test('bypass=null (не поддерживается) делает fallback на tcpProbe', () async {
    var tcpProbeCalls = 0;
    final ping = PingService(
      isTunnelActive: () => true,
      bypassTcpProbe: (_, __, ___) async => null,
      tcpProbe: (_, __, ___) async {
        tcpProbeCalls++;
        return const Duration(milliseconds: 42);
      },
    );

    final sample = await ping.measureNode(node, forceRefresh: true);
    expect(sample.isReachable, isTrue);
    expect(sample.latencyMs, 42);
    expect(tcpProbeCalls, greaterThan(0));
  });

  test('при выключенном туннеле bypassTcpProbe не вызывается', () async {
    var bypassCalls = 0;
    final ping = PingService(
      isTunnelActive: () => false,
      bypassTcpProbe: (_, __, ___) async {
        bypassCalls++;
        return false;
      },
      tcpProbe: (_, __, ___) async => const Duration(milliseconds: 15),
    );

    final sample = await ping.measureNode(node);
    final protocols = await ping.measureProtocols(node);
    expect(sample.latencyMs, 15);
    expect(protocols[ProtocolType.vless], 15);
    expect(bypassCalls, 0);
  });

  test('measureProtocols и measureAll используют bypass при активном туннеле',
      () async {
    final bypassPorts = <int>{};
    var tcpProbeCalls = 0;
    final ping = PingService(
      isTunnelActive: () => true,
      bypassTcpProbe: (_, port, __) async {
        bypassPorts.add(port);
        return port == 8443;
      },
      tcpProbe: (_, __, ___) async {
        tcpProbeCalls++;
        return const Duration(milliseconds: 5);
      },
    );

    final protocols = await ping.measureProtocols(node);
    expect(protocols[ProtocolType.trojan], isNotNull);
    expect(protocols.containsKey(ProtocolType.vless), isFalse);
    expect(bypassPorts, containsAll([443, 8443]));

    final samples = await ping.measureAll([node]);
    expect(samples[node]!.isReachable, isTrue);
    expect(samples[node]!.latencyMs, isNot(5));
    expect(tcpProbeCalls, 0);
  });

  test('кэш bypass и non-bypass не пересекаются ни в узле, ни в endpoint RTT',
      () async {
    var tunnelActive = false;
    var bypassCalls = 0;
    final ping = PingService(
      isTunnelActive: () => tunnelActive,
      bypassTcpProbe: (_, __, ___) async {
        bypassCalls++;
        return true;
      },
      tcpProbe: (_, __, ___) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return const Duration(milliseconds: 200);
      },
    );

    final directSample = await ping.measureNode(node);
    expect(directSample.latencyMs, 200);
    final directProtocols = await ping.measureProtocols(node);
    expect(directProtocols[ProtocolType.vless], 200);

    // Туннель подняли: старые «прямые» результаты не должны вернуться из кэша.
    tunnelActive = true;
    expect(ping.getCached(node), isNull);
    final bypassSample = await ping.measureNode(node);
    expect(bypassSample.isReachable, isTrue);
    expect(bypassSample.latencyMs, isNot(200));
    final bypassProtocols = await ping.measureProtocols(node);
    expect(bypassProtocols[ProtocolType.vless], isNot(200));
    expect(bypassCalls, greaterThan(0));

    // И обратно: при выключенном туннеле берётся прямой кэш, а не bypass.
    tunnelActive = false;
    final backToDirect = await ping.measureNode(node);
    expect(backToDirect.latencyMs, 200);
    expect(identical(backToDirect, directSample), isTrue);
  });
}
