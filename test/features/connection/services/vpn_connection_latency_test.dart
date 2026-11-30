import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../mocks/mock_vpn_method_channel.dart';

/// Канал, который, как Android/Windows, отдаёт ping = 0.
class _ZeroPingChannel extends MockVpnMethodChannel {
  void emit(int ping) => simulateMetricsUpdate(
        NativeVpnMetrics(
          uploadBytes: 1,
          downloadBytes: 2,
          uploadSpeed: 0,
          downloadSpeed: 0,
          ping: ping,
          timestamp: DateTime.now(),
        ),
      );
}

void main() {
  const node = ServerNode(
    id: 'n',
    name: 'n',
    countryCode: 'US',
    address: '127.0.0.1',
    protocol: ProtocolType.shadowsocks,
    config: {
      'server_port': 8388,
      'password': 'p',
      'method': 'chacha20-ietf-poly1305',
    },
  );

  late _ZeroPingChannel channel;
  late VpnConnectionService service;
  var probeResult = const Duration(milliseconds: 128);

  setUp(() {
    probeResult = const Duration(milliseconds: 128);
    channel = _ZeroPingChannel();
    service = VpnConnectionService(
      channel: channel,
      latencyProbe: () async => probeResult,
      latencyFirstDelay: const Duration(milliseconds: 10),
      latencyInterval: const Duration(milliseconds: 20),
    );
  });

  tearDown(() => service.dispose());

  test('нулевой нативный ping заменяется замером Real-Delay', () async {
    await service.connect(node);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    channel.emit(0);
    await Future<void>.delayed(Duration.zero);
    expect(service.currentMetrics.latency, 128);
  });

  test('ненулевой нативный ping имеет приоритет', () async {
    await service.connect(node);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    channel.emit(42);
    await Future<void>.delayed(Duration.zero);
    expect(service.currentMetrics.latency, 42);
  });

  test('после отключения замер сбрасывается и больше не выполняется', () async {
    await service.connect(node);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await service.disconnect();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(service.currentState, ConnectionState.disconnected);
    channel.emit(0);
    await Future<void>.delayed(Duration.zero);
    expect(service.currentMetrics.latency, isNull);
  });
}
