import 'dart:async';

import 'package:fetu/core/platform/service/service_event_stream.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/tunnel_session_memory.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../mocks/mock_vpn_method_channel.dart';

const _node = ServerNode(
  id: 'node-a',
  name: 'A',
  countryCode: 'DE',
  address: '127.0.0.1',
  protocol: ProtocolType.hysteria2,
  config: {'port': 443, 'password': 'hy2-password'},
);

const _relay = ServerNode(
  id: 'relay-1',
  name: 'Relay',
  countryCode: 'RU',
  address: '127.0.0.9',
  protocol: ProtocolType.hysteria2,
  config: {'port': 443, 'password': 'relay-password'},
);

/// Простое in-memory KeyValueStorage для тестов персистентности.
class _FakeStorage implements KeyValueStorage {
  final Map<String, String> _map = {};

  @override
  Future<void> write({required String key, required String value}) async {
    _map[key] = value;
  }

  @override
  Future<String?> read({required String key}) async => _map[key];

  @override
  Future<void> delete({required String key}) async {
    _map.remove(key);
  }
}

/// Расширенный mock-канал для симуляции состояний `connecting` и внешнего отключения.
class _LifecycleVpnChannel extends MockVpnMethodChannel {
  NativeVpnStatus overrideStatus = NativeVpnStatus.disconnected;
  NativeVpnMetrics? overrideMetrics;
  bool useOverride = false;
  final _extraStatus = StreamController<NativeVpnStatus>.broadcast();

  @override
  Stream<NativeVpnStatus> get statusStream => _extraStatus.stream;

  @override
  Future<NativeVpnStatus> getStatus() async =>
      useOverride ? overrideStatus : await super.getStatus();

  @override
  Future<NativeVpnMetrics?> getMetrics() async =>
      overrideMetrics ?? await super.getMetrics();

  void emitStatus(NativeVpnStatus status) {
    overrideStatus = status;
    useOverride = true;
    _extraStatus.add(status);
  }

  @override
  void dispose() {
    unawaited(_extraStatus.close());
    super.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TunnelConnectivityVerifier', () {
    test('успешный зонд с первой попытки', () async {
      final verifier = TunnelConnectivityVerifier(
        probe: (timeout) async => true,
        retryDelay: Duration.zero,
      );
      expect(await verifier.verify(), isTrue);
    });

    test('зонд с повторной попытки после паузы', () async {
      var calls = 0;
      final verifier = TunnelConnectivityVerifier(
        probe: (timeout) async => ++calls > 1,
        retryDelay: Duration.zero,
      );
      expect(await verifier.verify(), isTrue);
      expect(calls, 2);
    });

    test('все попытки провалились', () async {
      final verifier = TunnelConnectivityVerifier(
        probe: (timeout) async => false,
        retryDelay: Duration.zero,
      );
      expect(await verifier.verify(), isFalse);
    });
  });

  group('TunnelSessionMemory', () {
    test('save/load/clear roundtrip с релеем и кандидатами', () async {
      final storage = _FakeStorage();
      final memory = TunnelSessionMemory(storage: storage);

      await memory.save(
        const TunnelSessionRecord(
          node: _node,
          candidates: [_node],
          relay: _relay,
          relayCandidates: [_relay],
        ),
      );
      final record = await memory.load();

      expect(record, isNotNull);
      expect(record!.node.id, _node.id);
      expect(record.candidates, hasLength(1));
      expect(record.relay?.id, _relay.id);
      expect(record.relayCandidates, hasLength(1));
      expect(record.isSmart, isFalse);
      expect(record.smartReason, isNull);

      await memory.clear();
      expect(await memory.load(), isNull);
    });

    test('слишком большой снимок сессии не пишется (C41)', () async {
      final storage = _FakeStorage();
      final memory = TunnelSessionMemory(storage: storage);
      const huge = ServerNode(
        id: 'node-b',
        name: 'B',
        countryCode: 'DE',
        address: '127.0.0.1',
        protocol: ProtocolType.hysteria2,
        config: {'port': 443, 'password': 'x'},
      );
      final record = TunnelSessionRecord(
        node: huge,
        candidates: List<ServerNode>.filled(
          12000,
          huge,
        ),
      );

      await memory.save(record);

      expect(await storage.read(key: 'connection.active_session'), isNull);
    });

    test('save/load сохраняет entryId двери', () async {
      final storage = _FakeStorage();
      final memory = TunnelSessionMemory(storage: storage);
      const door = ServerNode(
        id: 'node-a',
        name: 'A',
        countryCode: 'DE',
        address: 'door.example',
        protocol: ProtocolType.hysteria2,
        config: {'port': 9448, 'password': 'pw'},
        entryId: 'cascade-b',
      );

      await memory.save(
        const TunnelSessionRecord(node: door, candidates: [door]),
      );
      final record = await memory.load();

      expect(record?.node.entryId, 'cascade-b');
      expect(record?.candidates.single.entryId, 'cascade-b');
    });

    test('save/load сохраняет isSmart и smartReason', () async {
      final storage = _FakeStorage();
      final memory = TunnelSessionMemory(storage: storage);

      await memory.save(
        const TunnelSessionRecord(
          node: _node,
          candidates: [_node],
          isSmart: true,
          smartReason: 'Свободнее на 40%',
        ),
      );
      final record = await memory.load();

      expect(record?.isSmart, isTrue);
      expect(record?.smartReason, 'Свободнее на 40%');
    });

    test('clearIfMatches удаляет сессию только с удалённым узлом', () async {
      final storage = _FakeStorage();
      final memory = TunnelSessionMemory(storage: storage);
      await memory.save(
        const TunnelSessionRecord(
          node: _node,
          candidates: [_node],
          relay: _relay,
          relayCandidates: [_relay],
        ),
      );

      await memory.clearIfMatches({'other-node'});
      expect(await memory.load(), isNotNull);

      await memory.clearIfMatches({_relay.id});
      expect(await memory.load(), isNull);
    });

    test('битая запись не ломает восстановление', () async {
      final storage = _FakeStorage();
      await storage.write(
        key: 'connection.active_session',
        value: '{not valid json',
      );
      final memory = TunnelSessionMemory(storage: storage);
      expect(await memory.load(), isNull);
    });
  });

  group('VpnConnectionService — верификация трафика', () {
    late MockVpnMethodChannel channel;

    setUp(() => channel = MockVpnMethodChannel());
    tearDown(() => channel.dispose());

    test('connected публикуется только после успешного зонда', () async {
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (timeout) async => true,
          retryDelay: Duration.zero,
        ),
      );

      await service.connect(_node);
      await pumpEventQueue();

      expect(service.currentState, ConnectionState.connected);
      service.dispose();
    });

    test('если трафик не идёт — статус error вместо «Подключено»', () async {
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (timeout) async => false,
          retryDelay: Duration.zero,
        ),
      );
      final errors = <String>[];
      service.coreErrorStream.listen(errors.add);

      await service.connect(_node);
      await pumpEventQueue();

      expect(service.currentState, ConnectionState.error);
      expect(errors, contains('traffic_verification_failed'));
      service.dispose();
    });

    test(
        'восстановление из error через switchProtocol не пропускает проверку трафика',
        () async {
      var probePasses = false;
      var probeCalls = 0;
      const reality = ServerNode(
        id: 'node-a',
        name: 'A-Reality',
        countryCode: 'DE',
        address: '127.0.0.1',
        protocol: ProtocolType.vlessReality,
        config: {
          'port': 443,
          'uuid': 'uuid-1',
          'reality': {'public_key': 'pub', 'short_id': '12'},
        },
      );
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async {
            probeCalls++;
            return probePasses;
          },
          retryDelay: Duration.zero,
        ),
      );
      addTearDown(service.dispose);

      // Подключение провалило зонд → состояние error.
      await service.connect(_node, fallbackNodes: const [_node, reality]);
      await pumpEventQueue();
      expect(service.currentState, ConnectionState.error);
      expect(probeCalls, greaterThan(0));

      // Пока трафик через новый канал не пошёл — switchProtocol не должен ставить connected.
      final callsBefore = probeCalls;
      await expectLater(
        service.switchProtocol(ProtocolType.vlessReality),
        throwsStateError,
      );
      expect(probeCalls, greaterThan(callsBefore));
      expect(service.currentState, ConnectionState.error);

      // Когда трафик пошёл — повторное восстановление переходит в connected.
      probePasses = true;
      await service.switchProtocol(ProtocolType.hysteria2);
      expect(service.currentState, ConnectionState.connected);
    });
  });

  group('VpnConnectionService — восстановление после рестарта приложения', () {
    late MockVpnMethodChannel channel;
    late TunnelSessionMemory memory;

    setUp(() {
      channel = MockVpnMethodChannel();
      memory = TunnelSessionMemory(storage: _FakeStorage());
    });
    tearDown(() => channel.dispose());

    test('узел и релей восстанавливаются при живом VPN, reload работает',
        () async {
      final first = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        sessionMemory: memory,
      );
      await first.connect(_node);
      await pumpEventQueue();
      expect(first.currentState, ConnectionState.connected);
      first.dispose();

      // Перезапуск приложения: туннель жив, Dart стартует с нуля.
      final second = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        sessionMemory: memory,
      );
      await pumpEventQueue();

      expect(second.currentState, ConnectionState.connected);
      expect(second.currentNode?.id, _node.id);
      expect(second.availableProtocols, contains(ProtocolType.hysteria2));

      // Изменение правил применяется: reload ушёл с восстановленным узлом.
      await second.applySplitRules();
      expect(channel.reloadCalls, 1);
      second.dispose();
    });

    test('после явного disconnect сессия не восстанавливается', () async {
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        sessionMemory: memory,
      );
      await service.connect(_node);
      await pumpEventQueue();
      await service.disconnect();
      await pumpEventQueue();

      expect(await memory.load(), isNull);
      service.dispose();
    });

    test('умный режим и причина переживают рестарт и live switch', () async {
      const secondNode = ServerNode(
        id: 'node-b',
        name: 'B',
        countryCode: 'FI',
        address: '127.0.0.2',
        protocol: ProtocolType.hysteria2,
        config: {'port': 443, 'password': 'hy2-password'},
      );
      final first = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        sessionMemory: memory,
      );
      await first.connect(
        _node,
        isSmart: true,
        smartReason: 'Меньше загрузка',
      );
      await pumpEventQueue();
      await first.switchNode(
        secondNode,
        isSmart: true,
        smartReason: 'Свободнее на 40%',
      );
      await pumpEventQueue();
      first.dispose();

      final second = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        sessionMemory: memory,
      );
      final controller = ConnectionController(second);
      await pumpEventQueue();

      expect(controller.state, ConnectionState.connected);
      expect(controller.currentNode?.id, secondNode.id);
      expect(controller.isCurrentNodeSmart, isTrue);
      expect(controller.currentSmartReason, 'Свободнее на 40%');
      controller.dispose();
    });

    test(
        'восстанавливает узел и умный режим, если нативный сервис в connecting',
        () async {
      await memory.save(
        const TunnelSessionRecord(
          node: _node,
          candidates: [_node],
          isSmart: true,
          smartReason: 'Автовыбор',
        ),
      );
      final lifecycleChannel = _LifecycleVpnChannel()
        ..overrideStatus = NativeVpnStatus.connecting
        ..useOverride = true;
      addTearDown(lifecycleChannel.dispose);

      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: lifecycleChannel,
        sessionMemory: memory,
      );
      await pumpEventQueue();

      expect(service.currentState, ConnectionState.connecting);
      expect(service.currentNode?.id, _node.id);
      expect(service.isSmartSession, isTrue);

      lifecycleChannel.emitStatus(NativeVpnStatus.connected);
      await pumpEventQueue();

      expect(service.currentState, ConnectionState.connected);
      expect(service.currentNode?.id, _node.id);
      expect(service.isSmartSession, isTrue);
      expect(service.smartReason, 'Автовыбор');
      service.dispose();
    });

    test('syncWithNativeState подтягивает отключение и восстановление',
        () async {
      final lifecycleChannel = _LifecycleVpnChannel();
      addTearDown(lifecycleChannel.dispose);
      await memory.save(
        const TunnelSessionRecord(
          node: _node,
          candidates: [_node],
          isSmart: true,
        ),
      );

      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: lifecycleChannel,
        sessionMemory: memory,
      );
      await pumpEventQueue();
      expect(service.currentState, ConnectionState.disconnected);

      // Имитируем подключение в фоне (например, из плитки/сервиса),
      // когда UI не получил событие.
      lifecycleChannel
        ..overrideStatus = NativeVpnStatus.connected
        ..useOverride = true;
      final syncedConnect = await service.syncWithNativeState();
      expect(syncedConnect, isTrue);
      expect(service.currentState, ConnectionState.connected);
      expect(service.currentNode?.id, _node.id);
      expect(service.isSmartSession, isTrue);

      // Имитируем внешнее отключение из шторки без события.
      lifecycleChannel.overrideStatus = NativeVpnStatus.disconnected;
      final syncedDisconnect = await service.syncWithNativeState();
      expect(syncedDisconnect, isTrue);
      expect(service.currentState, ConnectionState.disconnected);
      service.dispose();
    });

    test('устаревший нативный статус error на старте не даёт ложную ошибку',
        () async {
      final lifecycleChannel = _LifecycleVpnChannel()
        ..overrideStatus = NativeVpnStatus.error
        ..useOverride = true;
      addTearDown(lifecycleChannel.dispose);

      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: lifecycleChannel,
        sessionMemory: memory,
      );
      final controller = ConnectionController(service);
      await pumpEventQueue();

      expect(controller.state, ConnectionState.disconnected);
      expect(controller.errorCode, isNull);
      controller.dispose();
      service.dispose();
    });

    test(
        'syncWithNativeState игнорирует error из disconnected, но ловит при активном туннеле',
        () async {
      final lifecycleChannel = _LifecycleVpnChannel()
        ..overrideStatus = NativeVpnStatus.error
        ..useOverride = true;
      addTearDown(lifecycleChannel.dispose);

      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: lifecycleChannel,
        sessionMemory: memory,
      );
      await pumpEventQueue();
      expect(await service.syncWithNativeState(), isFalse);
      expect(service.currentState, ConnectionState.disconnected);

      // При активном туннеле сбой в фоне должен отразиться в состоянии.
      lifecycleChannel.overrideStatus = NativeVpnStatus.connected;
      expect(await service.syncWithNativeState(), isTrue);
      expect(service.currentState, ConnectionState.connected);

      lifecycleChannel.overrideStatus = NativeVpnStatus.error;
      expect(await service.syncWithNativeState(), isTrue);
      expect(service.currentState, ConnectionState.error);
      service.dispose();
    });

    test(
        'восстанавливает длительность сессии (durationSeconds) из нативного сервиса при рестарте и после фона',
        () async {
      final lifecycleChannel = _LifecycleVpnChannel()
        ..overrideStatus = NativeVpnStatus.connected
        ..useOverride = true
        ..overrideMetrics = NativeVpnMetrics(
          uploadBytes: 1024,
          downloadBytes: 2048,
          uploadSpeed: 100,
          downloadSpeed: 500,
          ping: 42,
          durationSeconds: 325,
          timestamp: DateTime.now(),
        );
      addTearDown(lifecycleChannel.dispose);

      await memory.save(
        const TunnelSessionRecord(
          node: _node,
          candidates: [_node],
        ),
      );

      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: lifecycleChannel,
        sessionMemory: memory,
      );
      await pumpEventQueue();

      expect(service.currentState, ConnectionState.connected);
      expect(
        service.currentMetrics.connectionDuration,
        inInclusiveRange(325, 327),
      );
      expect(service.currentMetrics.totalDownloaded, 2048);

      // Возврат из длительного сна/фона подтягивает свежий аптайм нативного сервиса.
      lifecycleChannel.overrideMetrics = NativeVpnMetrics(
        uploadBytes: 4096,
        downloadBytes: 8192,
        uploadSpeed: 0,
        downloadSpeed: 0,
        ping: 0,
        durationSeconds: 610,
        timestamp: DateTime.now(),
      );
      await service.syncWithNativeState();
      expect(
        service.currentMetrics.connectionDuration,
        inInclusiveRange(610, 612),
      );
      expect(service.currentMetrics.totalDownloaded, 8192);
      service.dispose();
    });

    test(
        'сохраняет и восстанавливает connectedAt из TunnelSessionRecord, не сбрасывая при live reload',
        () async {
      final startedEarlier =
          DateTime.now().subtract(const Duration(minutes: 4));
      await memory.save(
        TunnelSessionRecord(
          node: _node,
          candidates: const [_node],
          connectedAt: startedEarlier,
        ),
      );
      final lifecycleChannel = _LifecycleVpnChannel()
        ..overrideStatus = NativeVpnStatus.connected
        ..useOverride = true;
      addTearDown(lifecycleChannel.dispose);

      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: lifecycleChannel,
        sessionMemory: memory,
      );
      await pumpEventQueue();

      expect(service.currentState, ConnectionState.connected);
      expect(
        service.currentMetrics.connectionDuration,
        greaterThanOrEqualTo(239),
      );

      // Повторное событие connected (после reload/фона) не обнуляет таймер сессии.
      lifecycleChannel.emitStatus(NativeVpnStatus.connected);
      await pumpEventQueue();
      expect(
        service.currentMetrics.connectionDuration,
        greaterThanOrEqualTo(239),
      );

      // ServiceSnapshotTracker читает durationSeconds из снимка службы.
      final tracker = ServiceSnapshotTracker();
      final snapMetrics = tracker.recordMetrics({
        'downloadBytes': 100,
        'uploadBytes': 50,
        'durationSeconds': 185,
      });
      expect(snapMetrics.durationSeconds, 185);
      service.dispose();
    });
  });
}
