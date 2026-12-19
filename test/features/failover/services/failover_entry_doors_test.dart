import 'dart:async';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/failover/models/failover_strategy.dart';
import 'package:fetu/features/failover/services/failover_channel_selector.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

const _hyA = ServerNode(
  id: 'nl-1',
  name: 'Netherlands',
  countryCode: 'NL',
  address: 'a.example',
  protocol: ProtocolType.hysteria2,
  config: {'port': 8448, 'password': 'pw'},
  entryId: 'a',
);

const _hyB = ServerNode(
  id: 'nl-1',
  name: 'Netherlands',
  countryCode: 'NL',
  address: 'b.example',
  protocol: ProtocolType.hysteria2,
  config: {'port': 9448, 'password': 'pw'},
  entryId: 'b',
);

const _vA = ServerNode(
  id: 'nl-1',
  name: 'Netherlands',
  countryCode: 'NL',
  address: 'a.example',
  protocol: ProtocolType.vlessReality,
  config: {
    'port': 8441,
    'uuid': 'u',
    'reality': {'public_key': 'k'},
  },
  channelKey: 'vlessReality:tcp',
  entryId: 'a',
);

const _vB = ServerNode(
  id: 'nl-1',
  name: 'Netherlands',
  countryCode: 'NL',
  address: 'b.example',
  protocol: ProtocolType.vlessReality,
  config: {
    'port': 9441,
    'uuid': 'u',
    'reality': {'public_key': 'k'},
  },
  channelKey: 'vlessReality:tcp',
  entryId: 'b',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('кандидаты различают двери с одинаковым каналом', () {
    expect(
      FailoverChannelSelector.findCandidate([_hyA, _hyB], _hyB.candidateKey)
          ?.address,
      'b.example',
    );
    expect(
      FailoverChannelSelector.findCandidate([_hyA, _hyB], 'hysteria2')?.address,
      'a.example',
    );
  });

  test('сначала пробуются протоколы текущей двери, затем следующая дверь', () {
    final next = FailoverChannelSelector.selectNext(
      fromProtocol: ProtocolType.hysteria2,
      currentChannelKey: _hyA.candidateKey,
      availableCandidates: const [_hyA, _vA, _hyB],
      availableProtocols: null,
      failedChannelKeys: {_hyA.candidateKey},
      failedProtocols: {},
      strategy: FailoverStrategy.defaultStrategy,
      canWrapAfterRelaySwitch: false,
      forceTcp: false,
    );
    expect(next?.protocol, ProtocolType.vlessReality);
    expect(next?.key, _vA.candidateKey);
  });

  test('после протоколов двери failover уходит на следующую дверь', () async {
    final switched = <String>[];
    final orchestrator = FailoverOrchestrator(
      healthMonitor: ProtocolHealthMonitor(
        checkInterval: const Duration(hours: 1),
        healthProbe: (_) async => true,
        canaryProbe: (_, __) async => true,
      ),
      onSwitchProtocol: (_) async {},
    );
    orchestrator.bindChannelSwitchHandler((key) async => switched.add(key));
    addTearDown(orchestrator.dispose);

    await orchestrator.start(
      _hyA,
      ProtocolType.hysteria2,
      availableCandidates: const [_hyA, _hyB],
      startHealthTimer: false,
    );
    expect(orchestrator.currentChannelKey, _hyA.candidateKey);

    await orchestrator.forceFailover();

    expect(switched, [_hyB.candidateKey]);
    expect(orchestrator.currentNode?.entryId, 'b');
    expect(orchestrator.currentNode?.address, 'b.example');
    expect(orchestrator.currentChannelKey, _hyB.candidateKey);

    await orchestrator.stop();
  });

  test('canary выбирает TCP-канал текущей двери', () {
    expect(
      FailoverChannelSelector.resolveCanaryTarget(
        const [_hyA, _vA, _hyB, _vB],
        entryId: 'b',
      ),
      _vB,
    );
    expect(
      FailoverChannelSelector.resolveCanaryTarget(
        const [_hyA, _vA, _hyB, _vB],
        entryId: 'a',
      ),
      _vA,
    );
  });

  test('обновление сессии не сбрасывает идущий failover', () async {
    final gate = Completer<void>();
    final monitor = ProtocolHealthMonitor(
      checkInterval: const Duration(hours: 1),
      healthProbe: (_) async => true,
      canaryProbe: (_, __) async => true,
    );
    final orchestrator = FailoverOrchestrator(
      healthMonitor: monitor,
      onSwitchProtocol: (_) async {},
    );
    orchestrator.bindChannelSwitchHandler((_) => gate.future);
    addTearDown(orchestrator.dispose);

    await orchestrator.start(
      _hyA,
      ProtocolType.hysteria2,
      availableCandidates: const [_hyA, _vA, _hyB, _vB],
      startHealthTimer: false,
    );
    final pending = orchestrator.forceFailover();
    await Future<void>.delayed(Duration.zero);
    expect(orchestrator.isFailoverInProgress, isTrue);

    final appliedWhileBusy = orchestrator.refreshSessionIfIdle(
      node: _hyB,
      availableProtocols: const [
        ProtocolType.hysteria2,
        ProtocolType.vlessReality,
      ],
      availableCandidates: const [_hyB, _vB],
    );
    expect(appliedWhileBusy, isFalse);
    expect(orchestrator.currentNode?.entryId, 'a');

    gate.complete();
    await pending;
    expect(orchestrator.isFailoverInProgress, isFalse);

    final appliedWhenIdle = orchestrator.refreshSessionIfIdle(
      node: _hyB,
      availableProtocols: const [
        ProtocolType.hysteria2,
        ProtocolType.vlessReality,
      ],
      availableCandidates: const [_hyB, _vB],
    );
    expect(appliedWhenIdle, isTrue);
    expect(orchestrator.currentNode?.entryId, 'b');
    expect(orchestrator.currentProtocol, ProtocolType.hysteria2);

    await orchestrator.stop();
  });

  test('canary после смены двери берёт адрес и порт новой двери', () async {
    final probes = <String>[];
    final monitor = ProtocolHealthMonitor(
      checkInterval: const Duration(hours: 1),
      healthProbe: (_) async => true,
      canaryProbe: (node, port) async {
        probes.add('${node.address}:$port');
        return true;
      },
    );
    final orchestrator = FailoverOrchestrator(
      healthMonitor: monitor,
      onSwitchProtocol: (_) async {},
    );
    orchestrator.bindChannelSwitchHandler((_) async {});
    addTearDown(orchestrator.dispose);

    await orchestrator.start(
      _hyA,
      ProtocolType.hysteria2,
      availableCandidates: const [_hyA, _vA, _hyB, _vB],
      canaryTcpPort: 9441,
      startHealthTimer: false,
    );
    await monitor.checkCanaryTcp(orchestrator.currentNode!);
    expect(probes, ['a.example:8441']);

    await orchestrator.forceFailover();
    await orchestrator.forceFailover();

    expect(orchestrator.currentNode?.entryId, 'b');
    probes.clear();
    await monitor.checkCanaryTcp(orchestrator.currentNode!);
    expect(probes, ['b.example:9441']);

    await orchestrator.stop();
  });

  test('смена сети не возвращает текущую дверь на первую', () {
    final target = FailoverChannelSelector.resolveNetworkTarget(
      currentProtocol: ProtocolType.hysteria2,
      currentChannelKey: _hyB.candidateKey,
      availableCandidates: const [_hyA, _vA, _hyB, _vB],
      availableProtocols: const [
        ProtocolType.hysteria2,
        ProtocolType.vlessReality,
      ],
      preferredProtocol: ProtocolType.hysteria2,
      preferredChannelKey: 'hysteria2',
      currentEntryId: 'b',
    );

    expect(target, isNull);
  });

  test('смена сети меняет протокол на текущей двери', () {
    final target = FailoverChannelSelector.resolveNetworkTarget(
      currentProtocol: ProtocolType.hysteria2,
      currentChannelKey: _hyB.candidateKey,
      availableCandidates: const [_hyA, _vA, _hyB, _vB],
      availableProtocols: const [
        ProtocolType.hysteria2,
        ProtocolType.vlessReality,
      ],
      preferredProtocol: ProtocolType.vlessReality,
      currentEntryId: 'b',
    );

    expect(target?.protocol, ProtocolType.vlessReality);
    expect(target?.channelKey, _vB.candidateKey);
  });
}
