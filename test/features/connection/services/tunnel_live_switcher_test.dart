import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_config_composer.dart';
import 'package:fetu/features/connection/services/tunnel_live_switcher.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../mocks/mock_vpn_method_channel.dart';

const _firstNode = ServerNode(
  id: 'node-a',
  name: 'A',
  countryCode: 'DE',
  address: '127.0.0.1',
  protocol: ProtocolType.hysteria2,
  config: {'port': 443, 'password': 'hy2-password'},
);

const _secondNode = ServerNode(
  id: 'node-b',
  name: 'B',
  countryCode: 'NL',
  address: '127.0.0.2',
  protocol: ProtocolType.vlessReality,
  config: {
    'port': 443,
    'uuid': '550e8400-e29b-41d4-a716-446655440000',
    'reality': {'public_key': 'pub', 'short_id': '12'},
  },
);

const _normalRelay = ServerNode(
  id: 'relay-normal',
  name: 'Normal Relay',
  countryCode: 'NL',
  address: '127.0.0.3',
  protocol: ProtocolType.hysteria2,
  config: {'port': 443, 'password': 'hy2-password'},
);

const _moduleRelay = ServerNode(
  id: 'relay-module',
  name: 'Module Relay',
  countryCode: 'NL',
  address: '127.0.0.4',
  protocol: ProtocolType.olcrtc,
  config: {
    'provider': 'jitsi',
    'room_id': 'room',
    'key': '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FailingReloadChannel channel;
  late VpnConnectionService service;

  setUp(() {
    channel = _FailingReloadChannel();
    service = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
    );
  });

  tearDown(() {
    service.dispose();
    channel.dispose();
  });

  test('switchNode применяет узел через reloadConfig без disconnect', () async {
    await service.connect(_firstNode);
    await pumpEventQueue();

    await service.switchNode(_secondNode, fallbackNodes: const [_secondNode]);

    expect(channel.reloadCalls, 1);
    expect(channel.disconnectCalls, 0);
    expect(service.currentState, ConnectionState.connected);
    expect(service.currentNode?.id, _secondNode.id);
    expect(service.currentNode?.protocol, ProtocolType.vlessReality);
  });

  test('при сбое reload возвращает прежний узел и не рвёт туннель', () async {
    await service.connect(_firstNode);
    await pumpEventQueue();
    channel.failNextReload = true;

    await expectLater(
      service.switchNode(_secondNode),
      throwsA(isA<LiveSwitchFailure>()),
    );

    expect(service.currentState, ConnectionState.connected);
    expect(service.currentNode?.id, _firstNode.id);
    expect(channel.disconnectCalls, 0);
  });

  test('switchProtocol применяет канал через reloadConfig', () async {
    await service.connect(
      _firstNode,
      fallbackNodes: const [_firstNode, _secondNode],
    );
    await pumpEventQueue();

    await service.switchProtocol(ProtocolType.vlessReality);

    expect(channel.reloadCalls, 1);
    expect(service.currentState, ConnectionState.connected);
    expect(service.currentNode?.protocol, ProtocolType.vlessReality);
  });

  test('при сбое reload протокола возвращает прежний канал', () async {
    await service.connect(
      _firstNode,
      fallbackNodes: const [_firstNode, _secondNode],
    );
    await pumpEventQueue();
    channel.failNextReload = true;

    await expectLater(
      service.switchProtocol(ProtocolType.vlessReality),
      throwsA(isA<LiveSwitchFailure>()),
    );

    expect(service.currentState, ConnectionState.connected);
    expect(service.currentNode?.protocol, ProtocolType.hysteria2);
  });

  test(
      'RELOAD_RESTORED не делает второй reload отката (натив уже вернул конфиг)',
      () async {
    final restoredChannel = _RestoredByNativeChannel();
    addTearDown(restoredChannel.dispose);
    final localService = VpnConnectionService(channel: restoredChannel);
    addTearDown(localService.dispose);
    await localService.connect(
      _firstNode,
      fallbackNodes: const [_firstNode, _secondNode],
    );
    await pumpEventQueue();
    restoredChannel.failNextWithRestored = true;

    await expectLater(
      localService.switchProtocol(ProtocolType.vlessReality),
      throwsA(isA<LiveSwitchFailure>()),
    );

    expect(
      restoredChannel.reloadAttempts,
      1,
      reason: 'прежний конфиг уже вернул нативный сервис — второго reload нет',
    );
    expect(localService.currentNode?.protocol, ProtocolType.hysteria2);
  });

  test('«Авто» возвращает порядок провайдера, а не остаётся на текущем канале',
      () async {
    await service.connect(
      _firstNode,
      fallbackNodes: const [_firstNode, _secondNode],
    );
    await pumpEventQueue();
    await service.switchProtocol(ProtocolType.vlessReality);
    expect(service.currentNode?.protocol, ProtocolType.vlessReality);
    expect(channel.reloadCalls, 1);

    // Авто: актуальный список узла, первым — лучший канал (Hysteria 2).
    await service.switchProtocol(
      _firstNode.protocol,
      candidates: const [_firstNode, _secondNode],
    );

    expect(channel.reloadCalls, 2);
    expect(service.currentNode?.protocol, ProtocolType.hysteria2);
    expect(channel.disconnectCalls, 0);
  });

  test('переключение работает, даже если канала не было в старом списке',
      () async {
    await service.connect(_firstNode);
    await pumpEventQueue();

    await service.switchProtocol(
      ProtocolType.vlessReality,
      candidates: const [_firstNode, _secondNode],
    );

    expect(channel.reloadCalls, 1);
    expect(service.currentNode?.protocol, ProtocolType.vlessReality);
  });

  test('тот же канал с тем же конфигом не перезагружает ядро', () async {
    await service.connect(
      _firstNode,
      fallbackNodes: const [_firstNode, _secondNode],
    );
    await pumpEventQueue();

    await service.switchProtocol(
      ProtocolType.hysteria2,
      candidates: const [_firstNode, _secondNode],
    );

    expect(channel.reloadCalls, 0);
    expect(service.currentState, ConnectionState.connected);
    expect(service.currentNode?.protocol, ProtocolType.hysteria2);
  });

  test('switchProtocol различает XHTTP и TCP одного Reality', () async {
    const xhttp = ServerNode(
      id: 'node-x',
      name: 'X',
      countryCode: 'DE',
      address: '127.0.0.3',
      protocol: ProtocolType.vlessReality,
      config: {
        'port': 443,
        'uuid': '550e8400-e29b-41d4-a716-446655440000',
        'transport': 'xhttp',
        'path': '/x',
        'reality': {'public_key': 'pub', 'short_id': '12'},
      },
      channelKey: 'vlessReality:xhttp',
    );
    final tcp = xhttp.copyWith(
      config: {
        'port': 443,
        'uuid': '550e8400-e29b-41d4-a716-446655440000',
        'reality': {'public_key': 'pub', 'short_id': '12'},
      },
      channelKey: 'vlessReality:tcp',
    );

    await service.connect(xhttp, fallbackNodes: [xhttp, tcp]);
    await pumpEventQueue();

    await service.switchProtocol(
      ProtocolType.vlessReality,
      channelKey: 'vlessReality:tcp',
      candidates: [xhttp, tcp],
    );

    expect(channel.reloadCalls, 1);
    expect(channel.disconnectCalls, 0);
    expect(service.currentNode?.effectiveChannelKey, 'vlessReality:tcp');
  });

  test('если не удалось вернуть конфиг — состояние error', () async {
    await service.connect(_firstNode);
    await pumpEventQueue();
    channel.failAllReloads = true;

    await expectLater(
      service.switchNode(_secondNode),
      throwsA(isA<LiveSwitchFailure>()),
    );

    expect(service.currentState, ConnectionState.error);
    expect(service.currentNode?.id, _firstNode.id);
  });

  test('syncUpdatedNode не выбирает модульный релей без ручного выбора',
      () async {
    const switcher = TunnelLiveSwitcher();
    final config = TunnelConfigComposer();

    Future<ServerNode?> relayAfter({
      required List<ServerNode> updated,
      ServerNode? current,
    }) async {
      final result = await switcher.syncUpdatedNode(
        channel: null,
        isMock: true,
        updatedNode: _firstNode,
        updatedCandidates: const [_firstNode],
        updatedRelays: updated,
        currentNode: _firstNode,
        currentRelay: current,
        config: config,
        tunMtu: null,
      );
      return result.relay;
    }

    expect(
      await relayAfter(updated: const [_moduleRelay]),
      isNull,
    );
    expect(
      (await relayAfter(updated: const [_moduleRelay, _normalRelay]))?.id,
      _normalRelay.id,
    );
    expect(
      (await relayAfter(
        updated: const [_moduleRelay, _normalRelay],
        current: _moduleRelay,
      ))
          ?.id,
      _moduleRelay.id,
    );
  });
}

class _RestoredByNativeChannel extends MockVpnMethodChannel {
  bool failNextWithRestored = false;
  int reloadAttempts = 0;

  @override
  Future<void> reloadConfig(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    reloadAttempts++;
    if (failNextWithRestored) {
      failNextWithRestored = false;
      throw const VpnChannelException(
        'native restored',
        code: 'RELOAD_RESTORED',
      );
    }
    return super.reloadConfig(configJson, killSwitchEnabled: killSwitchEnabled);
  }
}

class _FailingReloadChannel extends MockVpnMethodChannel {
  bool failNextReload = false;
  bool failAllReloads = false;

  @override
  Future<void> reloadConfig(
    String configJson, {
    bool? killSwitchEnabled,
  }) {
    if (failAllReloads || failNextReload) {
      failNextReload = false;
      throw PlatformException(code: 'RELOAD_FAILED');
    }
    return super.reloadConfig(
      configJson,
      killSwitchEnabled: killSwitchEnabled,
    );
  }
}
