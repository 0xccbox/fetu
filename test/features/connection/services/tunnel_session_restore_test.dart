import 'package:fetu/core/storage/key_value_storage.dart';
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

      await memory.clear();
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
  });
}
