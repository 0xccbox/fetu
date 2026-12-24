import 'package:fetu/core/di/modules/connection_fix_actions.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/models/network_restriction.dart';
import 'package:fetu/features/failover/services/connection_fixer.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/settings/services/dns_catalog.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/subscription/models/node_entry.dart';
import 'package:fetu/features/subscription/models/node_protocol.dart';
import 'package:fetu/features/subscription/models/subscription_network_hints.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';
import '../../../mocks/mock_vpn_method_channel.dart';

const _nodeA = ServerNode(
  id: 'node-1',
  name: 'One',
  countryCode: 'DE',
  address: '127.0.0.1',
  protocol: ProtocolType.shadowsocks,
  config: {
    'server_port': 8388,
    'password': 'node-a-password',
    'method': 'chacha20-ietf-poly1305',
  },
);

const _nodeB = ServerNode(
  id: 'node-1',
  name: 'One',
  countryCode: 'DE',
  address: '127.0.0.1',
  protocol: ProtocolType.anytls,
  config: {'port': 443, 'password': 'node-b-password'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockVpnMethodChannel channel;
  late VpnConnectionService service;
  late ConnectionController connection;
  late SettingsController settings;
  late ConnectionFixActions actions;

  setUp(() {
    channel = MockVpnMethodChannel();
    service = VpnConnectionService(mode: VpnServiceMode.real, channel: channel);
    connection = ConnectionController(service);
    settings = SettingsController(
      service: SettingsService(storage: TestStorage()),
    );
    actions = ConnectionFixActions(
      connection: connection,
      service: service,
      settings: settings,
      assessRestriction: () async => NetworkRestriction.none,
    );
  });

  tearDown(() {
    settings.dispose();
    connection.dispose();
    channel.dispose();
  });

  Future<void> connectLive() async {
    await connection.connect(_nodeA, fallbackNodes: const [_nodeA, _nodeB]);
    await pumpEventQueue();
    expect(service.currentState, ConnectionState.connected);
  }

  Future<void> failInitialConnect() async {
    channel.failNextConnect();
    await expectLater(
      connection.connect(_nodeA, fallbackNodes: const [_nodeA, _nodeB]),
      throwsA(isA<PlatformException>()),
    );
    expect(connection.state, ConnectionState.error);
    expect(connection.lastConnectAttempt, isNotNull);
  }

  ConnectionFixCancellation freshToken() => ConnectionFixCancellation();

  group('ConnectionFixActions', () {
    test('на живом VPN меняет протокол через reloadConfig без disconnect',
        () async {
      await connectLive();

      final fixed = await actions.switchToNextProtocol(freshToken());

      expect(fixed, isTrue);
      expect(channel.disconnectCalls, 0);
      expect(channel.reloadCalls, 1);
      expect(service.currentNode?.effectiveChannelKey, 'anytls');
      expect(connection.state, ConnectionState.connected);
    });

    test('live-переключение не закрепляет порт из сетевой подсказки', () async {
      final localChannel = MockVpnMethodChannel();
      final hinted = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: localChannel,
        networkHintResolver: () async =>
            const NetworkHintRule(recommendedPort: 8443),
      );
      final localConnection = ConnectionController(hinted);
      final localActions = ConnectionFixActions(
        connection: localConnection,
        service: hinted,
        settings: settings,
        assessRestriction: () async => NetworkRestriction.none,
      );
      addTearDown(() {
        localConnection.dispose();
        hinted.dispose();
        localChannel.dispose();
      });

      await localConnection
          .connect(_nodeA, fallbackNodes: const [_nodeA, _nodeB]);
      await pumpEventQueue();
      expect(hinted.canaryTcpPort, 8443);

      final fixed = await localActions.switchToNextProtocol(freshToken());

      expect(fixed, isTrue);
      expect(hinted.currentNode?.config['port'], 443);
      expect(
        hinted.protocolCandidates.map(
          (node) => node.config['port'] ?? node.config['server_port'],
        ),
        isNot(contains(8443)),
      );
      hinted.setNetworkHint(null);
      expect(hinted.canaryTcpPort, isNot(8443));
    });

    test('при ошибке пробует следующий канал и не возвращается на сорвавшийся',
        () async {
      await failInitialConnect();

      final fixed = await actions.switchToNextProtocol(freshToken());

      expect(fixed, isTrue);
      expect(service.currentNode?.effectiveChannelKey, 'anytls');
      expect(connection.state, ConnectionState.connected);
      expect(channel.disconnectCalls, 0);
    });

    test('после live-переключения берёт текущий узел, а не старую попытку',
        () async {
      await connectLive();
      final switched = await connection.switchProtocol(
        ProtocolType.anytls,
        channelKey: 'anytls',
        candidates: const [_nodeA, _nodeB],
      );
      expect(switched, isTrue);
      expect(service.currentNode?.effectiveChannelKey, 'anytls');

      // Имитируем исчерпание каналов уже на другом узле сессии.
      channel.simulateError('channels_exhausted');
      await pumpEventQueue();
      expect(connection.state, ConnectionState.error);
      expect(connection.errorCode, ConnectionError.channelsExhausted);
      await service.abortDeadTunnel();
      await pumpEventQueue();
      expect(connection.state, ConnectionState.error);
      expect(service.currentNode?.effectiveChannelKey, 'anytls');
      // Снимок первой попытки всё ещё указывает на shadowsocks.
      expect(
        connection.lastConnectAttempt?.node.effectiveChannelKey,
        'shadowsocks',
      );

      final fixed = await actions.switchToNextProtocol(freshToken());

      expect(fixed, isTrue);
      expect(service.currentNode?.effectiveChannelKey, 'shadowsocks');
    });

    test('альтернативный DNS — только зашифрованный, с повтором подключения',
        () async {
      await failInitialConnect();

      final fixed = await actions.switchToAlternativeDns(freshToken());

      expect(fixed, isTrue);
      expect(settings.dnsSettings.presetId, 'quad9_recommended');
      expect(
        settings.dnsSettings.preferenceMode,
        DnsPreferenceMode.alwaysSelected,
      );
      expect(
        DnsCatalog.byId(settings.dnsSettings.presetId).primary.scheme,
        'https',
      );
      expect(connection.state, ConnectionState.connected);
    });

    test('неудачная починка DNS возвращает прежние настройки', () async {
      await failInitialConnect();
      channel.failNextConnect();

      final fixed = await actions.switchToAlternativeDns(freshToken());

      expect(fixed, isFalse);
      expect(settings.dnsSettings.presetId, DnsSettings.defaultPresetId);
      expect(
        settings.dnsSettings.preferenceMode,
        DnsPreferenceMode.subscriptionFirst,
      );
    });

    test('отменённая починка не меняет DNS', () async {
      await failInitialConnect();

      final token = ConnectionFixCancellation()..cancel();
      final fixed = await actions.switchToAlternativeDns(token);

      expect(fixed, isFalse);
      expect(settings.dnsSettings.presetId, DnsSettings.defaultPresetId);
      expect(connection.state, ConnectionState.error);
    });

    test('отмена во время подключения возвращает прежний DNS', () async {
      await failInitialConnect();
      final token = ConnectionFixCancellation();

      final pending = actions.switchToAlternativeDns(token);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      token.cancel();
      final fixed = await pending;

      expect(fixed, isFalse);
      expect(settings.dnsSettings.presetId, DnsSettings.defaultPresetId);
      // Даём фоновому connect завершиться до уборки теста.
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });

    test('Починить сначала перебирает протоколы текущей двери, потом другие',
        () async {
      const node = SubscriptionNode(
        id: 'node-1',
        name: 'One',
        country: 'DE',
        entries: [
          NodeEntry(
            id: 'a',
            address: 'a.example',
            ports: {
              'hysteria2': 8448,
              'vless': 8441,
              'anytls': 8443,
            },
          ),
          NodeEntry(
            id: 'b',
            address: 'b.example',
            priority: 2,
            status: NodeEntryStatus.backup,
            ports: {
              'hysteria2': 9448,
              'vless': 9441,
              'anytls': 9443,
            },
          ),
        ],
        protocols: [
          NodeProtocol(
            type: 'hysteria2',
            port: 8448,
            priority: 1,
            credentials: {'password': 'pw'},
          ),
          NodeProtocol(
            type: 'vless',
            port: 8441,
            priority: 2,
            credentials: {
              'uuid': '11111111-1111-1111-1111-111111111111',
              'transport': 'tcp',
              'sni': 'shared.example',
            },
            reality: {'public_key': 'pk', 'server_name': 'shared.example'},
          ),
          NodeProtocol(
            type: 'anytls',
            port: 8443,
            priority: 3,
            credentials: {'password': 'pw', 'sni': 'shared.example'},
          ),
        ],
      );
      final candidates = node.toProtocolCandidates();
      await connection.connect(candidates.first, fallbackNodes: candidates);
      await pumpEventQueue();
      expect(service.currentNode?.entryId, 'a');

      final fixed = await actions.switchToNextProtocol(freshToken());

      expect(fixed, isTrue);
      expect(service.currentNode?.entryId, 'a');
      expect(service.currentNode?.protocol, ProtocolType.vlessReality);

      final next = await actions.switchToNextProtocol(freshToken());

      expect(next, isTrue);
      expect(service.currentNode?.entryId, 'a');
      expect(service.currentNode?.protocol, ProtocolType.anytls);
    });

    test('без попытки подключения шаги честно ничего не делают', () async {
      expect(await actions.switchToNextProtocol(freshToken()), isFalse);
      expect(await actions.switchToAlternativeDns(freshToken()), isFalse);
      expect(settings.dnsSettings.presetId, DnsSettings.defaultPresetId);
    });
  });
}
