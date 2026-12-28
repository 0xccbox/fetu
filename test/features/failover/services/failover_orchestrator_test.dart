import 'dart:async';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/failover/models/failover_event.dart';
import 'package:fetu/features/failover/models/failover_strategy.dart';
import 'package:fetu/features/failover/models/protocol_health.dart';
import 'package:fetu/features/failover/services/failover_channel_selector.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FailoverOrchestrator', () {
    late FailoverOrchestrator orchestrator;
    late ProtocolHealthMonitor healthMonitor;
    late ServerNode testNode;

    setUp(() {
      healthMonitor = ProtocolHealthMonitor(
        healthProbe: (_) async => true,
        canaryProbe: (_, __) async => true,
      );

      orchestrator = FailoverOrchestrator(
        healthMonitor: healthMonitor,
        strategy: FailoverStrategy.defaultStrategy,
      );

      testNode = const ServerNode(
        id: 'test-node-1',
        name: 'Test Server NY',
        countryCode: 'US',
        address: '1.2.3.4:8080',
        protocol: ProtocolType.hysteria2,
        config: {},
      );
    });

    tearDown(() {
      orchestrator.dispose();
      healthMonitor.dispose();
    });

    test('должен стартовать с null протоколом', () {
      expect(orchestrator.currentProtocol, isNull);
      expect(orchestrator.currentNode, isNull);
    });

    test('должен запускать мониторинг', () async {
      await orchestrator.start(testNode, ProtocolType.hysteria2);

      expect(orchestrator.currentProtocol, ProtocolType.hysteria2);
      expect(orchestrator.currentNode, testNode);

      await orchestrator.stop();
    });

    test('должен эмитить события failover', () async {
      final events = <FailoverEvent>[];
      orchestrator.failoverEvents.listen(events.add);

      await orchestrator.start(testNode, ProtocolType.hysteria2);

      // Принудительный failover
      await orchestrator.forceFailover();

      expect(events, isNotEmpty);
      expect(events.first.fromProtocol, ProtocolType.hysteria2);
      expect(events.first.toProtocol, ProtocolType.amneziaWg);

      await orchestrator.stop();
    });

    test('должен переключаться на следующий протокол при failover', () async {
      await orchestrator.start(testNode, ProtocolType.hysteria2);
      expect(orchestrator.currentProtocol, ProtocolType.hysteria2);

      await orchestrator.forceFailover();
      expect(orchestrator.currentProtocol, ProtocolType.amneziaWg);

      await orchestrator.forceFailover();
      expect(orchestrator.currentProtocol, ProtocolType.vlessReality);

      await orchestrator.stop();
    });

    test('ручной failover снимает паузу после потери сети', () async {
      await orchestrator.start(
        testNode,
        ProtocolType.hysteria2,
        startHealthTimer: false,
      );
      orchestrator.onNetworkLost();

      await orchestrator.forceFailover();

      expect(orchestrator.currentProtocol, ProtocolType.amneziaWg);
      await orchestrator.stop();
    });

    test('ручной failover прерывает окно стабилизации сети', () async {
      await orchestrator.start(
        testNode,
        ProtocolType.hysteria2,
        startHealthTimer: false,
      );
      orchestrator.onNetworkRestored();

      await orchestrator.forceFailover();

      expect(orchestrator.currentProtocol, ProtocolType.amneziaWg);
      await orchestrator.stop();
    });

    test('должен использовать стратегию по умолчанию', () {
      expect(orchestrator.strategy, FailoverStrategy.defaultStrategy);
      expect(
        orchestrator.strategy.protocolOrder,
        [
          ProtocolType.hysteria2,
          ProtocolType.amneziaWg,
          ProtocolType.vlessReality,
          ProtocolType.anytls,
          ProtocolType.naive,
        ],
      );
      expect(
        FailoverStrategy.defaultStrategy.getNextProtocol(ProtocolType.naive),
        isNull,
      );
      expect(
        FailoverStrategy.defaultStrategy.protocolOrder,
        isNot(contains(ProtocolType.mieru)),
      );
    });

    test('селектор failover пропускает протоколы без поддержки ядра', () async {
      const reality = ServerNode(
        id: 'n',
        name: 'N',
        countryCode: 'NL',
        address: '203.0.113.10',
        protocol: ProtocolType.vlessReality,
        config: {'port': 443},
      );
      const mieru = ServerNode(
        id: 'n',
        name: 'N Mieru',
        countryCode: 'NL',
        address: '203.0.113.10',
        protocol: ProtocolType.mieru,
        channelKey: 'mieru-tcp',
        config: {'port': 8443},
      );
      const anytls = ServerNode(
        id: 'n',
        name: 'N AnyTLS',
        countryCode: 'NL',
        address: '203.0.113.10',
        protocol: ProtocolType.anytls,
        config: {'port': 443},
      );

      final byCandidates = FailoverChannelSelector.selectNext(
        fromProtocol: ProtocolType.vlessReality,
        currentChannelKey: reality.candidateKey,
        availableCandidates: const [reality, mieru, anytls],
        availableProtocols: null,
        failedChannelKeys: <String>{},
        failedProtocols: <ProtocolType>{},
        strategy: FailoverStrategy.defaultStrategy,
        canWrapAfterRelaySwitch: false,
        forceTcp: false,
      );
      expect(byCandidates?.protocol, ProtocolType.anytls);

      final byProtocols = FailoverChannelSelector.selectNext(
        fromProtocol: ProtocolType.vlessReality,
        currentChannelKey: null,
        availableCandidates: null,
        availableProtocols: const [
          ProtocolType.vlessReality,
          ProtocolType.mieru,
          ProtocolType.anytls,
        ],
        failedChannelKeys: <String>{},
        failedProtocols: <ProtocolType>{},
        strategy: FailoverStrategy.defaultStrategy,
        canWrapAfterRelaySwitch: false,
        forceTcp: false,
      );
      expect(byProtocols?.protocol, ProtocolType.anytls);

      expect(
        FailoverChannelSelector.resolveCanaryTarget(const [mieru]),
        isNull,
      );

      final switchedKeys = <String>[];
      final switched = await FailoverChannelSelector.switchFirstAlive(
        fromProtocol: ProtocolType.vlessReality,
        currentChannelKey: reality.candidateKey,
        availableCandidates: const [reality, mieru, anytls],
        availableProtocols: null,
        failedChannelKeys: <String>{},
        failedProtocols: <ProtocolType>{},
        strategy: FailoverStrategy.defaultStrategy,
        canWrapAfterRelaySwitch: false,
        forceTcp: false,
        isAborted: () => false,
        onApplied: (_, __) {},
        onSwitchChannel: (key) async => switchedKeys.add(key),
      );
      expect(switched, isTrue);
      expect(switchedKeys, isNot(contains('mieru-tcp')));
      expect(switchedKeys, isNot(contains('mieru')));
    });

    test('должен правильно определять UDP протоколы', () {
      expect(
        orchestrator.strategy.isUdpProtocol(ProtocolType.hysteria2),
        isTrue,
      );
      expect(
        orchestrator.strategy.isUdpProtocol(ProtocolType.amneziaWg),
        isTrue,
      );
      expect(
        orchestrator.strategy.isUdpProtocol(ProtocolType.vlessReality),
        isFalse,
      );
      expect(orchestrator.strategy.isUdpProtocol(ProtocolType.naive), isFalse);
    });

    test('должен получать первый TCP протокол для fallback', () {
      expect(
        orchestrator.strategy.firstTcpProtocol,
        ProtocolType.vlessReality,
      );
    });

    test('вызывает onSwitchProtocol и ограничивается availableProtocols',
        () async {
      final switched = <ProtocolType>[];
      final custom = FailoverOrchestrator(
        healthMonitor: healthMonitor,
        onSwitchProtocol: (target) async => switched.add(target),
      );
      addTearDown(custom.dispose);

      await custom.start(
        testNode,
        ProtocolType.hysteria2,
        availableProtocols: const [
          ProtocolType.hysteria2,
          ProtocolType.vlessReality,
        ],
      );
      await custom.forceFailover();

      expect(switched, [ProtocolType.vlessReality]);
      expect(custom.currentProtocol, ProtocolType.vlessReality);
      await custom.stop();
    });

    test('при ошибке переключения на протокол пробует следующий в цепочке',
        () async {
      final attempts = <ProtocolType>[];
      final custom = FailoverOrchestrator(
        healthMonitor: healthMonitor,
        onSwitchProtocol: (target) async {
          attempts.add(target);
          if (target == ProtocolType.amneziaWg) {
            throw StateError('unsupported');
          }
        },
      );
      addTearDown(custom.dispose);

      await custom.start(testNode, ProtocolType.hysteria2);
      await custom.forceFailover();

      expect(attempts, [ProtocolType.amneziaWg, ProtocolType.vlessReality]);
      expect(custom.currentProtocol, ProtocolType.vlessReality);
      await custom.stop();
    });

    test('учитывает порядок протоколов сервиса после выбора AnyTLS', () async {
      final switched = <ProtocolType>[];
      final custom = FailoverOrchestrator(
        healthMonitor: healthMonitor,
        onSwitchProtocol: (target) async => switched.add(target),
      );
      addTearDown(custom.dispose);

      await custom.start(
        testNode,
        ProtocolType.anytls,
        availableProtocols: const [
          ProtocolType.anytls,
          ProtocolType.hysteria2,
        ],
      );
      await custom.forceFailover();

      expect(switched, [ProtocolType.hysteria2]);
      expect(custom.currentProtocol, ProtocolType.hysteria2);
      await custom.stop();
    });

    test('при исчерпании протоколов вызывает onSwitchBackupRelay', () async {
      var relaySwitched = false;
      final events = <FailoverEvent>[];
      final custom = FailoverOrchestrator(
        healthMonitor: healthMonitor,
        onSwitchProtocol: (_) async => throw StateError('fail'),
        onSwitchBackupRelay: () async {
          relaySwitched = true;
          return true;
        },
      );
      custom.failoverEvents.listen(events.add);
      addTearDown(custom.dispose);

      await custom.start(
        testNode,
        ProtocolType.hysteria2,
        availableProtocols: const [ProtocolType.hysteria2],
      );
      await custom.forceFailover();
      await Future<void>.delayed(Duration.zero);

      expect(relaySwitched, isTrue);
      expect(events.single.errorDetails, 'cascade_relay_failover');
      await custom.stop();
    });

    test('после перехода на резервный каскад перебор протоколов продолжается',
        () async {
      final switchedProtocols = <ProtocolType>[];
      var relaySwitched = false;
      final custom = FailoverOrchestrator(
        healthMonitor: healthMonitor,
        onSwitchProtocol: (target) async {
          switchedProtocols.add(target);
        },
        onSwitchBackupRelay: () async {
          relaySwitched = true;
          return true;
        },
      );
      addTearDown(custom.dispose);

      // Стартуем на последнем доступном протоколе (vlessReality).
      await custom.start(
        testNode,
        ProtocolType.vlessReality,
        availableProtocols: const [
          ProtocolType.hysteria2,
          ProtocolType.vlessReality,
        ],
      );

      // 1-й failover: протоколы на текущем каскаде исчерпаны -> переход на резервный каскад.
      await custom.forceFailover();
      expect(relaySwitched, isTrue);

      // 2-й failover на новом каскаде: должен суметь вернуться к hysteria2.
      await custom.forceFailover();
      expect(switchedProtocols, [ProtocolType.hysteria2]);
      expect(custom.currentProtocol, ProtocolType.hysteria2);
      await custom.stop();
    });

    test(
        'при пустом availableProtocols не подставляет отсутствующие протоколы (VLESS Reality)',
        () async {
      final switched = <ProtocolType>[];
      final custom = FailoverOrchestrator(
        healthMonitor: healthMonitor,
        onSwitchProtocol: (target) async => switched.add(target),
      );
      addTearDown(custom.dispose);

      await custom.start(
        testNode,
        ProtocolType.hysteria2,
        availableProtocols: const <ProtocolType>[],
      );
      await custom.forceFailover();

      expect(switched, isEmpty);
      expect(custom.currentProtocol, ProtocolType.hysteria2);
      await custom.stop();
    });
  });

  group('FailoverOrchestrator — каналы одного протокола', () {
    late ProtocolHealthMonitor monitor;

    setUp(() {
      monitor = ProtocolHealthMonitor(
        healthProbe: (_) async => true,
        canaryProbe: (_, __) async => true,
      );
    });

    tearDown(() {
      monitor.dispose();
    });

    test('переключает VLESS Reality XHTTP на TCP по списку каналов', () async {
      final switchedChannels = <String>[];
      final custom = FailoverOrchestrator(healthMonitor: monitor);
      custom.bindChannelSwitchHandler(
        (key) async => switchedChannels.add(key),
      );
      addTearDown(custom.dispose);

      const xhttp = ServerNode(
        id: 'channel-node',
        name: 'Germany',
        countryCode: 'DE',
        address: '1.2.3.4',
        protocol: ProtocolType.vlessReality,
        config: {},
        channelKey: 'vlessReality:xhttp',
      );
      final tcp = xhttp.copyWith(channelKey: 'vlessReality:tcp');

      await custom.start(
        xhttp,
        ProtocolType.vlessReality,
        availableProtocols: const [ProtocolType.vlessReality],
        availableCandidates: [xhttp, tcp],
      );
      await custom.forceFailover();

      expect(switchedChannels, ['vlessReality:tcp']);
      expect(custom.currentChannelKey, 'vlessReality:tcp');
      await custom.stop();
    });

    test('не зацикливается, когда оба канала одного протокола мертвы',
        () async {
      final switchedChannels = <String>[];
      final custom = FailoverOrchestrator(healthMonitor: monitor);
      custom.bindChannelSwitchHandler(
        (key) async => switchedChannels.add(key),
      );
      addTearDown(custom.dispose);

      const xhttp = ServerNode(
        id: 'channel-node',
        name: 'Germany',
        countryCode: 'DE',
        address: '1.2.3.4',
        protocol: ProtocolType.vlessReality,
        config: {},
        channelKey: 'vlessReality:xhttp',
      );
      final tcp = xhttp.copyWith(channelKey: 'vlessReality:tcp');

      await custom.start(
        xhttp,
        ProtocolType.vlessReality,
        availableProtocols: const [ProtocolType.vlessReality],
        availableCandidates: [xhttp, tcp],
      );
      await custom.forceFailover();
      await custom.forceFailover();

      expect(switchedChannels, ['vlessReality:tcp']);
      expect(custom.currentChannelKey, 'vlessReality:tcp');
      await custom.stop();
    });

    test(
        'handleNetworkChange по preferredProtocol без channelKey сохраняет точный ключ канала',
        () async {
      final switchedChannels = <String>[];
      final custom = FailoverOrchestrator(healthMonitor: monitor);
      custom.bindChannelSwitchHandler(
        (key) async => switchedChannels.add(key),
      );
      addTearDown(custom.dispose);

      const hy2 = ServerNode(
        id: 'channel-node',
        name: 'Germany',
        countryCode: 'DE',
        address: '1.2.3.4',
        protocol: ProtocolType.hysteria2,
        config: {},
        channelKey: 'hysteria2',
      );
      final xhttp = hy2.copyWith(
        protocol: ProtocolType.vlessReality,
        channelKey: 'vlessReality:xhttp',
      );
      final tcp = hy2.copyWith(
        protocol: ProtocolType.vlessReality,
        channelKey: 'vlessReality:tcp',
      );

      await custom.start(
        hy2,
        ProtocolType.hysteria2,
        availableProtocols: const [
          ProtocolType.hysteria2,
          ProtocolType.vlessReality,
        ],
        availableCandidates: [hy2, xhttp, tcp],
      );
      await custom.handleNetworkChange(
        preferredProtocol: ProtocolType.vlessReality,
      );

      expect(switchedChannels, ['vlessReality:xhttp']);
      expect(custom.currentChannelKey, 'vlessReality:xhttp');
      await custom.stop();
    });

    test('forceTcp находит TCP-канал, стоящий раньше текущего UDP', () async {
      final switchedChannels = <String>[];
      final custom = FailoverOrchestrator(healthMonitor: monitor);
      custom.bindChannelSwitchHandler(
        (key) async => switchedChannels.add(key),
      );
      addTearDown(custom.dispose);

      const tcp = ServerNode(
        id: 'channel-node',
        name: 'Germany',
        countryCode: 'DE',
        address: '1.2.3.4',
        protocol: ProtocolType.vlessReality,
        config: {},
        channelKey: 'vlessReality:tcp',
      );
      const udp = ServerNode(
        id: 'channel-node',
        name: 'Germany',
        countryCode: 'DE',
        address: '1.2.3.4',
        protocol: ProtocolType.hysteria2,
        config: {},
        channelKey: 'hysteria2',
      );

      // Текущий UDP-канал последний в порядке провайдера, TCP — раньше.
      await custom.start(
        udp,
        ProtocolType.hysteria2,
        availableProtocols: const [
          ProtocolType.vlessReality,
          ProtocolType.hysteria2,
        ],
        availableCandidates: const [tcp, udp],
        startHealthTimer: false,
      );
      await custom.handleNetworkChange(forceTcp: true);

      expect(switchedChannels, ['vlessReality:tcp']);
      expect(custom.currentProtocol, ProtocolType.vlessReality);
      expect(custom.currentChannelKey, 'vlessReality:tcp');
      await custom.stop();
    });

    test('forceTcp без списка кандидатов заворачивает на TCP из протоколов',
        () async {
      final switched = <ProtocolType>[];
      final custom = FailoverOrchestrator(
        healthMonitor: monitor,
        onSwitchProtocol: (target) async => switched.add(target),
      );
      addTearDown(custom.dispose);

      const udpNode = ServerNode(
        id: 'channel-node',
        name: 'Germany',
        countryCode: 'DE',
        address: '1.2.3.4',
        protocol: ProtocolType.hysteria2,
        config: {},
      );
      await custom.start(
        udpNode,
        ProtocolType.hysteria2,
        availableProtocols: const [
          ProtocolType.vlessReality,
          ProtocolType.hysteria2,
        ],
        startHealthTimer: false,
      );
      await custom.handleNetworkChange(forceTcp: true);

      expect(switched, [ProtocolType.vlessReality]);
      expect(custom.currentProtocol, ProtocolType.vlessReality);
      await custom.stop();
    });
  });

  group('FailoverOrchestrator — остановка во время асинхронных операций', () {
    late ProtocolHealthMonitor monitor;
    late FailoverOrchestrator orchestrator;
    const node = ServerNode(
      id: 'test-node-1',
      name: 'Test Server NY',
      countryCode: 'US',
      address: '1.2.3.4:8080',
      protocol: ProtocolType.hysteria2,
      config: {},
    );

    tearDown(() {
      orchestrator.dispose();
      monitor.dispose();
    });

    test('остановка во время canary-проверки не роняет оркестратор', () async {
      final canaryStarted = Completer<void>();
      final canaryGate = Completer<bool>();
      monitor = ProtocolHealthMonitor(
        healthProbe: (_) async => true,
        canaryProbe: (_, __) {
          if (!canaryStarted.isCompleted) canaryStarted.complete();
          return canaryGate.future;
        },
      );
      final switched = <ProtocolType>[];
      orchestrator = FailoverOrchestrator(
        healthMonitor: monitor,
        onSwitchProtocol: (target) async => switched.add(target),
      );

      await orchestrator.start(
        node,
        ProtocolType.hysteria2,
        startHealthTimer: false,
      );
      monitor.reportLogError('packet loss');
      await canaryStarted.future.timeout(const Duration(seconds: 1));
      await orchestrator.stop();

      canaryGate.complete(true);
      await pumpEventQueue();

      expect(orchestrator.currentProtocol, isNull);
      expect(switched, isEmpty);
    });

    test('новый старт во время canary не получает устаревший failover',
        () async {
      final canaryStarted = Completer<void>();
      final canaryGate = Completer<bool>();
      monitor = ProtocolHealthMonitor(
        healthProbe: (_) async => true,
        canaryProbe: (_, __) {
          if (!canaryStarted.isCompleted) canaryStarted.complete();
          return canaryGate.future;
        },
      );
      final switched = <ProtocolType>[];
      orchestrator = FailoverOrchestrator(
        healthMonitor: monitor,
        onSwitchProtocol: (target) async => switched.add(target),
      );

      await orchestrator.start(
        node,
        ProtocolType.hysteria2,
        startHealthTimer: false,
      );
      monitor.reportLogError('packet loss');
      await canaryStarted.future.timeout(const Duration(seconds: 1));
      await orchestrator.stop();
      await orchestrator.start(
        node,
        ProtocolType.hysteria2,
        startHealthTimer: false,
      );

      canaryGate.complete(true);
      await pumpEventQueue();

      expect(orchestrator.currentProtocol, ProtocolType.hysteria2);
      expect(switched, isEmpty);
    });

    test('устаревший failover не перетирает новую сессию после перезапуска',
        () async {
      final gate = Completer<void>();
      final attempted = <ProtocolType>[];
      final events = <FailoverEvent>[];
      monitor = ProtocolHealthMonitor(
        healthProbe: (_) async => true,
        canaryProbe: (_, __) async => true,
      );
      orchestrator = FailoverOrchestrator(
        healthMonitor: monitor,
        onSwitchProtocol: (target) async {
          attempted.add(target);
          await gate.future;
        },
      );
      orchestrator.failoverEvents.listen(events.add);

      await orchestrator.start(
        node,
        ProtocolType.hysteria2,
        startHealthTimer: false,
      );
      final pending = orchestrator.forceFailover();
      await pumpEventQueue();
      expect(attempted, [ProtocolType.amneziaWg]);

      await orchestrator.stop();
      await orchestrator.start(
        node,
        ProtocolType.hysteria2,
        startHealthTimer: false,
      );
      gate.complete();
      await pending;
      await pumpEventQueue();

      expect(orchestrator.currentProtocol, ProtocolType.hysteria2);
      expect(events, isEmpty);
    });
  });

  group('FailoverOrchestrator — предупреждения ядра', () {
    const udpNode = ServerNode(
      id: 'core-warn-node',
      name: 'Core Warn Node',
      countryCode: 'NL',
      address: '198.51.100.40',
      protocol: ProtocolType.hysteria2,
      config: {'password': 'p', 'port': 443},
    );
    const tcpNode = ServerNode(
      id: 'core-warn-node',
      name: 'Core Warn Node',
      countryCode: 'NL',
      address: '198.51.100.40',
      protocol: ProtocolType.vlessReality,
      config: {
        'port': 443,
        'uuid': '00000000-0000-0000-0000-000000000000',
        'reality': {'public_key': 'pub', 'short_id': '12'},
      },
    );

    Future<
        ({
          FailoverOrchestrator orchestrator,
          ProtocolHealthMonitor monitor,
          List<ProtocolType> switched
        })> build({required bool probeOk}) async {
      final switched = <ProtocolType>[];
      final monitor = ProtocolHealthMonitor(
        checkInterval: const Duration(hours: 1),
        healthProbe: (_) async => probeOk,
        canaryProbe: (_, __) async => true,
      );
      final orchestrator = FailoverOrchestrator(
        healthMonitor: monitor,
        onSwitchProtocol: (target) async => switched.add(target),
      );
      addTearDown(orchestrator.dispose);
      await orchestrator.start(
        udpNode,
        ProtocolType.hysteria2,
        availableProtocols: const [
          ProtocolType.hysteria2,
          ProtocolType.vlessReality,
        ],
        availableCandidates: const [udpNode, tcpNode],
        startHealthTimer: false,
      );
      return (orchestrator: orchestrator, monitor: monitor, switched: switched);
    }

    test('одиночный core_warn не переключает UDP на TCP', () async {
      final rig = await build(probeOk: true);
      rig.monitor.reportLogError('core_warn:handshake_timeout');
      await pumpEventQueue();

      expect(rig.switched, isEmpty);
      expect(rig.orchestrator.currentProtocol, ProtocolType.hysteria2);
      await rig.orchestrator.stop();
    });

    test('два core_warn при живой пробе не вызывают failover', () async {
      final rig = await build(probeOk: true);
      rig.monitor.reportLogError('core_warn:handshake_timeout');
      rig.monitor.reportLogError('core_warn:handshake_timeout');
      await pumpEventQueue();

      expect(rig.switched, isEmpty);
      expect(rig.monitor.currentHealth, ProtocolHealth.healthy);
      await rig.orchestrator.stop();
    });

    test('два core_warn при провале пробы вызывают failover', () async {
      final rig = await build(probeOk: false);
      rig.monitor.reportLogError('core_warn:handshake_timeout');
      rig.monitor.reportLogError('core_warn:handshake_timeout');
      await pumpEventQueue();

      expect(rig.switched, [ProtocolType.vlessReality]);
      expect(rig.orchestrator.currentProtocol, ProtocolType.vlessReality);
      await rig.orchestrator.stop();
    });
  });

  group('ProtocolType', () {
    test('должен иметь правильный порядок приоритетов', () {
      expect(ProtocolType.hysteria2.priority, 1);
      expect(ProtocolType.amneziaWg.priority, 2);
      expect(ProtocolType.vlessReality.priority, 3);
      expect(ProtocolType.anytls.priority, 4);
      expect(ProtocolType.naive.priority, 5);
      expect(ProtocolType.mieru.priority, 6);
    });

    test('должен правильно определять UDP/TCP', () {
      expect(ProtocolType.hysteria2.isUdp, isTrue);
      expect(ProtocolType.amneziaWg.isUdp, isTrue);
      expect(ProtocolType.vlessReality.isUdp, isFalse);
      expect(ProtocolType.anytls.isTcp, isTrue);
      expect(ProtocolType.naive.isTcp, isTrue);
    });

    test('должен возвращать следующий протокол', () {
      expect(ProtocolType.hysteria2.nextProtocol, ProtocolType.amneziaWg);
      expect(ProtocolType.amneziaWg.nextProtocol, ProtocolType.vlessReality);
      expect(ProtocolType.vlessReality.nextProtocol, ProtocolType.anytls);
      expect(ProtocolType.anytls.nextProtocol, ProtocolType.naive);
      expect(ProtocolType.mieru.nextProtocol, ProtocolType.shadowsocks);
    });
  });

  group('ProtocolHealth', () {
    test('должен правильно определять необходимость failover', () {
      expect(ProtocolHealth.healthy.requiresFailover, isFalse);
      expect(ProtocolHealth.degraded.requiresFailover, isFalse);
      expect(ProtocolHealth.failed.requiresFailover, isTrue);
      expect(ProtocolHealth.blocked.requiresFailover, isTrue);
    });

    test('должен правильно определять необходимость TCP fallback', () {
      expect(ProtocolHealth.degraded.requiresTcpFallback, isTrue);
      expect(ProtocolHealth.healthy.requiresTcpFallback, isFalse);
      expect(ProtocolHealth.failed.requiresTcpFallback, isFalse);
    });
  });
}
