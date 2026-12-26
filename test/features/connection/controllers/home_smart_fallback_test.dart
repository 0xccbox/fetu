import 'dart:async';
import 'dart:convert';

import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/home_selection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart'
    show ProtocolType;
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/models/smart_select_api.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/servers/services/smart_select_api_client.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';
import '../../../mocks/mock_vpn_method_channel.dart';

const _hosts = ['lv1.vpn.com', 'us1.vpn.com', 'nl1.vpn.com'];

/// Канал со сценарием: для выбранных адресов запуск падает или зависает.
class _ScriptedChannel extends MockVpnMethodChannel {
  final Set<String> failConnectFor = <String>{};
  final Set<String> failReloadFor = <String>{};
  final Set<String> hangConnectFor = <String>{};
  final Completer<void> hang = Completer<void>();
  final List<String> connectAttempts = <String>[];
  final List<String> reloadAttempts = <String>[];

  /// Адрес узла, на котором сейчас работает (или стартует) туннель.
  String lastHost = '?';

  static String _host(String config) =>
      _hosts.firstWhere(config.contains, orElse: () => '?');

  @override
  Future<void> connect(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    final host = _host(configJson);
    lastHost = host;
    connectAttempts.add(host);
    if (hangConnectFor.contains(host)) await hang.future;
    if (failConnectFor.contains(host)) {
      throw PlatformException(code: 'CONNECT_FAILED', message: 'scripted');
    }
    await super.connect(configJson, killSwitchEnabled: killSwitchEnabled);
  }

  @override
  Future<void> reloadConfig(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    final host = _host(configJson);
    lastHost = host;
    reloadAttempts.add(host);
    if (failReloadFor.contains(host)) {
      throw PlatformException(code: 'RELOAD_FAILED', message: 'scripted');
    }
    await super.reloadConfig(configJson, killSwitchEnabled: killSwitchEnabled);
  }
}

Map<String, dynamic> _node(String id, String host, double load) => {
      ...udpOnlyNode(id: id),
      'name': id,
      'load_percent': load,
      'domains': [
        {'address': host, 'priority': 1, 'type': 'domain', 'status': 'active'},
      ],
    };

class _Rig {
  late final _ScriptedChannel channel;
  late final VpnConnectionService service;
  late final ConnectionController connection;
  late final ServerListController servers;
  late final HomeSelectionController home;
  late final SubscriptionController subController;

  SubscriptionNode node(String id) =>
      subController.subscription!.nodes.firstWhere((n) => n.id == id);

  static Future<_Rig> create({
    Duration attemptTimeout = const Duration(seconds: 25),
    TunnelConnectivityVerifier? verifier,
  }) async {
    final rig = _Rig();
    final storage = TestStorage();
    await storage.init();
    final memory = NetworkProfileMemory(
      storage: storage,
      fingerprintProvider: () async => 'wifi:home',
    );
    final ping = PingService(
      tcpProbe: (_, __, ___) async => const Duration(milliseconds: 20),
    );
    final scorer = SmartNodeScorer(
      pingService: ping,
      networkMemory: memory,
      apiClient: SmartSelectApiClient(handler: (_) async => null),
    );
    rig.subController = SubscriptionController(
      storage: storage,
      fetcher: (_) async => '',
    );
    await rig.subController.initialize();
    // Лучший по рейтингу — Латвия, затем США, затем Нидерланды.
    await rig.subController.addFromRaw(
      jsonEncode({
        ...minimalSubscription(
          nodes: [
            _node('lv', 'lv1.vpn.com', 10),
            _node('us', 'us1.vpn.com', 30),
            _node('nl', 'nl1.vpn.com', 60),
          ],
        ),
        'features': {
          'smart_selection': {'enabled': true},
        },
      }),
    );
    final providers = ProvidersController(
      primary: rig.subController,
      storage: storage,
      createExtra: (key) => SubscriptionController(
        storage: storage,
        fetcher: (_) async => '',
        storageKey: key,
      ),
    );
    rig.servers = ServerListController(
      pingService: ping,
      scorer: scorer,
      networkMemory: memory,
      subscriptionProvider: () => rig.subController.subscription,
    )..syncWithSubscription(rig.subController.subscription);
    final prefs = NodeProtocolPreferenceController(storage: storage);
    await prefs.initialize();
    rig.channel = _ScriptedChannel();
    rig.service = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: rig.channel,
      connectivityVerifier: verifier,
      latencyFirstDelay: const Duration(hours: 1),
    );
    rig.connection = ConnectionController(rig.service);
    rig.home = HomeSelectionController(
      providers: providers,
      servers: rig.servers,
      protocolPreferences: prefs,
      connection: rig.connection,
      smartAttemptTimeout: attemptTimeout,
    );
    return rig;
  }

  Future<void> dispose() async {
    if (!channel.hang.isCompleted) channel.hang.complete();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    home.dispose();
    connection.dispose();
    servers.dispose();
    subController.dispose();
    channel.dispose();
  }
}

Future<void> _waitFor(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 6),
}) async {
  final end = DateTime.now().add(timeout);
  while (!condition() && DateTime.now().isBefore(end)) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

/// Регрессия: при смерти лучшего узла «Умный выбор» берёт следующего,
/// а не откатывается молча на прежний сервер (США).
void main() {
  group('ранжированный список кандидатов', () {
    test('локальный выбор отдаёт всех пригодных от лучшего к худшему',
        () async {
      final storage = TestStorage();
      await storage.init();
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (_, __, ___) async => const Duration(milliseconds: 20),
        ),
        networkMemory: NetworkProfileMemory(
          storage: storage,
          fingerprintProvider: () async => 'wifi:home',
        ),
      );
      final nodes = [
        SubscriptionNode.fromJson(_node('nl', 'nl1.vpn.com', 60)),
        SubscriptionNode.fromJson(_node('lv', 'lv1.vpn.com', 10)),
        SubscriptionNode.fromJson(_node('us', 'us1.vpn.com', 30)),
      ];

      final result = await scorer.selectBestNode(nodes);

      expect(result?.rankedServers.map((s) => s.id), ['lv', 'us', 'nl']);
      expect(result?.server.id, 'lv');
    });

    test('ответ API ставит свой узел первым без дублей в списке', () async {
      final storage = TestStorage();
      await storage.init();
      final scorer = SmartNodeScorer(
        pingService: PingService(
          tcpProbe: (_, __, ___) async => const Duration(milliseconds: 20),
        ),
        networkMemory: NetworkProfileMemory(
          storage: storage,
          fingerprintProvider: () async => 'wifi:home',
        ),
        apiClient: SmartSelectApiClient(
          handler: (_) async => const SmartSelectApiResponse(serverId: 'us'),
        ),
      );
      final nodes = [
        SubscriptionNode.fromJson(_node('lv', 'lv1.vpn.com', 10)),
        SubscriptionNode.fromJson(_node('us', 'us1.vpn.com', 30)),
        SubscriptionNode.fromJson(_node('nl', 'nl1.vpn.com', 60)),
      ];

      final result = await scorer.selectBestNode(
        nodes,
        smartSelectionUrl: 'https://api.example/pick',
      );

      expect(result?.fromProviderApi, isTrue);
      expect(result?.rankedServers.map((s) => s.id), ['us', 'lv', 'nl']);
    });
  });

  group('перебор серверов при выключенном VPN', () {
    test('лучший узел не подключился — подключается следующий', () async {
      final rig = await _Rig.create();
      addTearDown(rig.dispose);
      rig.channel.failConnectFor.add('lv1.vpn.com');

      final outcome =
          await rig.home.smartSelect(rig.subController.subscription!);
      await _waitFor(() => rig.connection.state.isActive);

      expect(outcome, SmartSelectOutcome.applied);
      expect(rig.connection.state, ConnectionState.connected);
      expect(rig.service.currentNode?.id, 'us');
      expect(rig.channel.connectAttempts, ['lv1.vpn.com', 'us1.vpn.com']);
      expect(rig.connection.errorCode, isNull);
    });

    test('все узлы недоступны — остаётся ошибка и можно повторить', () async {
      final rig = await _Rig.create();
      addTearDown(rig.dispose);
      rig.channel.failConnectFor.addAll(_hosts);

      await rig.home.smartSelect(rig.subController.subscription!);
      await _waitFor(() => rig.channel.connectAttempts.length >= 3);
      await _waitFor(() => !rig.connection.isPreparing);

      expect(rig.channel.connectAttempts, _hosts);
      expect(rig.connection.state, ConnectionState.error);
      expect(rig.connection.errorCode, isNotNull);
      expect(rig.connection.canRetryLastConnection, isTrue);
    });

    test('«Отмена» посреди ожидания первого узла не запускает следующий',
        () async {
      final rig = await _Rig.create();
      addTearDown(rig.dispose);
      rig.channel.hangConnectFor.add('lv1.vpn.com');

      await rig.home.smartSelect(rig.subController.subscription!);
      await _waitFor(() => rig.channel.connectAttempts.isNotEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await rig.connection.cancelConnecting();
      rig.channel.hang.complete();
      await Future<void>.delayed(const Duration(milliseconds: 600));

      expect(rig.channel.connectAttempts, ['lv1.vpn.com']);
      expect(rig.connection.state, ConnectionState.disconnected);
      expect(rig.connection.errorCode, isNull);
      expect(rig.connection.isPreparing, isFalse);
    });
  });

  group('перебор серверов при включённом VPN', () {
    test('лучший узел откатился — переключаемся на следующий лучший', () async {
      final rig = await _Rig.create();
      addTearDown(rig.dispose);
      await rig.connection.connect(rig.node('nl').toServerNode());
      expect(rig.service.currentNode?.id, 'nl');
      rig.channel.failReloadFor.add('lv1.vpn.com');

      final outcome =
          await rig.home.smartSelect(rig.subController.subscription!);
      await _waitFor(() => rig.service.currentNode?.id == 'us');

      expect(outcome, SmartSelectOutcome.applied);
      expect(rig.service.currentNode?.id, 'us');
      expect(rig.connection.state, ConnectionState.connected);
      expect(rig.channel.reloadAttempts.first, 'lv1.vpn.com');
      expect(rig.channel.reloadAttempts, contains('us1.vpn.com'));
    });

    test('все кандидаты откатились — туннель остаётся на прежнем узле',
        () async {
      final rig = await _Rig.create();
      addTearDown(rig.dispose);
      await rig.connection.connect(rig.node('nl').toServerNode());
      rig.channel.failReloadFor
        ..add('lv1.vpn.com')
        ..add('us1.vpn.com');

      await rig.home.smartSelect(rig.subController.subscription!);
      await _waitFor(
        () => rig.channel.reloadAttempts.toSet().length >= 2,
        timeout: const Duration(seconds: 3),
      );
      await Future<void>.delayed(const Duration(milliseconds: 500));

      expect(rig.connection.state, ConnectionState.connected);
      expect(rig.service.currentNode?.id, 'nl');
    });
  });
  group('зависший узел и провал проверки трафика (регрессии ревью)', () {
    /// Проверка трафика: узел `lv` «молчит» вечно, остальные отвечают.
    TunnelConnectivityVerifier verifierFor(_Rig Function() rig) =>
        TunnelConnectivityVerifier(
          probe: (_) {
            final host = rig().channel.lastHost;
            if (host == 'lv1.vpn.com') return Completer<bool>().future;
            return Future<bool>.value(true);
          },
          timeout: const Duration(milliseconds: 100),
          attempts: 1,
          retryDelay: Duration.zero,
        );

    test('узел завис в «Подключаемся» — по таймауту берётся следующий',
        () async {
      late final _Rig rig;
      rig = await _Rig.create(
        attemptTimeout: const Duration(milliseconds: 500),
        verifier: verifierFor(() => rig),
      );
      addTearDown(rig.dispose);

      await rig.home.smartSelect(rig.subController.subscription!);
      await _waitFor(
        () =>
            rig.service.currentNode?.id == 'us' &&
            rig.connection.state.isActive,
      );

      // Своя отмена зависшего узла не должна останавливать цепочку целиком.
      expect(rig.channel.connectAttempts, ['lv1.vpn.com', 'us1.vpn.com']);
      expect(rig.connection.state, ConnectionState.connected);
      expect(rig.service.currentNode?.id, 'us');
      expect(rig.connection.errorCode, isNull);
    });

    test(
        'провал проверки трафика при включённом VPN: ждём возврат и идём дальше',
        () async {
      late final _Rig rig;
      rig = await _Rig.create(
        attemptTimeout: const Duration(seconds: 6),
        verifier: TunnelConnectivityVerifier(
          // Латвия не пропускает трафик, остальные узлы работают.
          probe: (_) async => rig.channel.lastHost != 'lv1.vpn.com',
          timeout: const Duration(milliseconds: 100),
          attempts: 1,
          retryDelay: Duration.zero,
        ),
      );
      addTearDown(rig.dispose);
      // Штатное восстановление: после ошибки проверки возвращает рабочий канал.
      rig.service.coreErrorStream.listen((code) {
        if (code == 'traffic_verification_failed') {
          unawaited(
            rig.service.runFailoverBatch(() async {
              await rig.service.switchForFailover(ProtocolType.hysteria2);
              return true;
            }),
          );
        }
      });
      await rig.connection.connect(rig.node('nl').toServerNode());
      await _waitFor(() => rig.connection.state.isActive);
      expect(rig.service.currentNode?.id, 'nl');

      await rig.home.smartSelect(rig.subController.subscription!);
      await _waitFor(
        () =>
            rig.service.currentNode?.id == 'us' &&
            rig.connection.state.isActive,
      );

      expect(rig.channel.reloadAttempts.first, 'lv1.vpn.com');
      expect(rig.channel.reloadAttempts, contains('us1.vpn.com'));
      expect(rig.service.currentNode?.id, 'us');
      expect(rig.connection.state, ConnectionState.connected);
    });

    test('ручной выбор другого сервера останавливает цепочку', () async {
      late final _Rig rig;
      rig = await _Rig.create(
        attemptTimeout: const Duration(seconds: 3),
        verifier: verifierFor(() => rig),
      );
      addTearDown(rig.dispose);

      await rig.home.smartSelect(rig.subController.subscription!);
      await _waitFor(() => rig.channel.connectAttempts.isNotEmpty);
      // Пользователь сам тапает Нидерланды, пока Латвия ещё «подключается».
      rig.home.onServerTap(rig.node('nl'));
      await Future<void>.delayed(const Duration(seconds: 4));

      expect(
        rig.channel.connectAttempts.contains('us1.vpn.com'),
        isFalse,
        reason: 'цепочка не должна идти к США после ручного выбора',
      );
    });
  });
}
