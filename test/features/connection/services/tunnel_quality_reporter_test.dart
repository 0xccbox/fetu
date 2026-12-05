import 'dart:async';
import 'dart:convert';

import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_quality_reporter.dart';
import 'package:fetu/features/failover/models/failover_event.dart';
import 'package:fetu/features/failover/models/protocol_health.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

FailoverEvent _event(FailoverReason reason) => FailoverEvent(
      timestamp: DateTime(2026),
      fromProtocol: ProtocolType.hysteria2,
      toProtocol: ProtocolType.vlessReality,
      reason: reason,
      health: ProtocolHealth.failed,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test/shell-reporter');
  final sent = <Map<String, dynamic>>[];

  late StreamController<ConnectionState> states;
  late StreamController<FailoverEvent> failovers;
  late ConnectionState state;
  int? latency;
  late TunnelQualityReporter reporter;

  setUp(() {
    sent.clear();
    state = ConnectionState.connected;
    latency = 80;
    states = StreamController<ConnectionState>.broadcast();
    failovers = StreamController<FailoverEvent>.broadcast();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'updateTunnelLive') {
        final args = call.arguments as Map;
        sent.add(jsonDecode(args['live'] as String) as Map<String, dynamic>);
      }
      return null;
    });
    reporter = TunnelQualityReporter(
      shell: AndroidShellChannel(channel: channel),
      states: states.stream,
      currentState: () => state,
      latency: () => latency,
      failovers: failovers.stream,
      noticeText: (event) => 'Переключение на ${event.toProtocol.name}…',
      pollInterval: const Duration(milliseconds: 20),
    )..start();
  });

  tearDown(() async {
    await reporter.dispose();
    await states.close();
    await failovers.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> settle([int ms = 5]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  test('при подключённом туннеле сразу отправляет качество и задержку',
      () async {
    await settle();
    expect(sent, isNotEmpty);
    expect(sent.first['quality'], 'good');
    expect(sent.first['pingMs'], 80);
    expect(sent.first['notice'], '');
  });

  test('не повторяет одинаковые данные', () async {
    await settle(100);
    expect(sent.length, 1);
  });

  test('сообщает об ухудшении канала', () async {
    await settle();
    latency = 900;
    await settle(60);
    expect(sent.last['quality'], 'degraded');
    expect(sent.last['pingMs'], 900);
  });

  test('failover показывает сообщение, ручная смена — нет', () async {
    await settle();
    sent.clear();

    failovers.add(_event(FailoverReason.manual));
    await settle();
    expect(sent, isEmpty);

    failovers.add(_event(FailoverReason.timeout));
    await settle();
    expect(sent.single['notice'], 'Переключение на vlessReality…');
  });

  test('без туннеля ничего не отправляет', () async {
    state = ConnectionState.disconnected;
    states.add(state);
    await settle();
    sent.clear();
    failovers.add(_event(FailoverReason.timeout));
    await settle(60);
    expect(sent, isEmpty);
  });
}
