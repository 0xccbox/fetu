import 'dart:async';

import 'package:fetu/core/constants/notification_constants.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/home_selection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/controllers/quick_action_coordinator.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_session_memory.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_setup.dart';
import '../../../mocks/mock_vpn_method_channel.dart';

/// Имитирует Android MainActivity: `connect()` возвращает null сразу,
/// а итоговый статус сервиса (`connected` / `error`) приходит асинхронно.
class _AsyncStatusVpnChannel extends MockVpnMethodChannel {
  _AsyncStatusVpnChannel({
    required this.outcome,
    bool runningInitially = false,
    this.statusGate,
  }) : _running = runningInitially;

  final NativeVpnStatus outcome;
  final Completer<void>? statusGate;
  final _statusController = StreamController<NativeVpnStatus>.broadcast();
  final _errorController = StreamController<String>.broadcast();
  bool _running;

  @override
  Stream<NativeVpnStatus> get statusStream => _statusController.stream;

  @override
  Stream<String> get errorStream => _errorController.stream;

  @override
  Future<void> connect(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    _statusController.add(NativeVpnStatus.connecting);
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 40), () {
        if (_statusController.isClosed) return;
        if (outcome == NativeVpnStatus.error) {
          _errorController.add('tun_failed');
          _statusController.add(NativeVpnStatus.error);
          return;
        }
        _running = true;
        _statusController.add(outcome);
      }),
    );
  }

  @override
  Future<NativeVpnStatus> getStatus() async {
    final gate = statusGate;
    if (gate != null && !gate.isCompleted) await gate.future;
    return _running ? NativeVpnStatus.connected : NativeVpnStatus.disconnected;
  }

  @override
  Future<void> reloadConfig(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    if (!_running) {
      throw PlatformException(
        code: 'NOT_CONNECTED',
        message: 'VPN not connected, nothing to reload',
      );
    }
    reloadCalls++;
  }

  @override
  void dispose() {
    unawaited(_statusController.close());
    unawaited(_errorController.close());
    super.dispose();
  }
}

class _SpyShellChannel extends AndroidShellChannel {
  int finishCalls = 0;
  bool? lastFinishSuccess;

  @override
  Future<String?> consumePendingQuickAction() async => null;

  @override
  Future<void> finishQuickAction({bool success = true}) async {
    finishCalls++;
    lastFinishSuccess = success;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomeSelectionController.quickConnect + QuickActionCoordinator', () {
    tearDown(() async {
      await GetIt.instance.reset();
    });

    Future<
        ({
          HomeSelectionController home,
          _SpyShellChannel shell,
          QuickActionCoordinator coordinator
        })> buildHarness(NativeVpnStatus outcome) async {
      await setupTestDependencies();
      final sub = GetIt.instance<SubscriptionController>();
      await sub.addFromRaw(asJson(minimalSubscription()));

      final channel = _AsyncStatusVpnChannel(outcome: outcome);
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
      );
      final connection = ConnectionController(service);
      final home = HomeSelectionController(
        providers: GetIt.instance<ProvidersController>(),
        servers: GetIt.instance<ServerListController>(),
        protocolPreferences: GetIt.instance<NodeProtocolPreferenceController>(),
        connection: connection,
      );
      final shell = _SpyShellChannel();
      final coordinator = QuickActionCoordinator(
        shell: shell,
        selection: home,
        providers: GetIt.instance<ProvidersController>(),
      );
      addTearDown(() async {
        await coordinator.dispose();
        shell.dispose();
        home.dispose();
        connection.dispose();
        channel.dispose();
      });
      return (home: home, shell: shell, coordinator: coordinator);
    }

    test('быстрое подключение продолжает работу только после подтверждения',
        () async {
      final h = await buildHarness(NativeVpnStatus.connected);
      expect(
        await h.home.quickConnect(confirmConnection: () async => false),
        isFalse,
      );
      expect(h.home.connection.state, ConnectionState.disconnected);

      expect(
        await h.home.quickConnect(confirmConnection: () async => true),
        isTrue,
      );
      expect(h.home.connection.state, ConnectionState.connected);
    });

    test('ждёт асинхронного connected и сворачивает окно после успеха',
        () async {
      final h = await buildHarness(NativeVpnStatus.connected);

      await h.coordinator.handle(NotificationConstants.quickActionConnect);

      expect(h.home.connection.state, ConnectionState.connected);
      expect(h.shell.finishCalls, 1);
    });

    test('не сворачивает окно, если асинхронный старт завершился error',
        () async {
      final h = await buildHarness(NativeVpnStatus.error);

      await h.coordinator.handle(NotificationConstants.quickActionConnect);

      expect(h.home.connection.state, ConnectionState.error);
      expect(h.shell.finishCalls, 1);
      expect(h.shell.lastFinishSuccess, isFalse);
    });

    test('узлы и источник кэшируются и обновляются при смене подписки',
        () async {
      final h = await buildHarness(NativeVpnStatus.connected);
      final provider = h.home.providers.primary;
      final first = h.home.nodes;
      final providerNodes = provider.nodes;

      expect(first, isNotEmpty);
      expect(identical(h.home.nodes, first), isTrue);
      expect(identical(provider.nodes, providerNodes), isTrue);
      expect(identical(first.first, providerNodes.first), isTrue);
      expect(
        identical(h.home.sourceOf(first.first), provider.subscription),
        isTrue,
      );

      await provider.addFromRaw(
        asJson(minimalSubscription(nodes: [validNode(id: 'de-2')])),
      );
      final updated = h.home.nodes;
      expect(identical(updated, first), isFalse);
      expect(updated.single.id, 'de-2');
      expect(identical(provider.nodes.single, updated.single), isTrue);
      expect(
        identical(h.home.sourceOf(updated.single), provider.subscription),
        isTrue,
      );
      expect(h.home.sourceOf(first.first), isNull);
    });

    test('current находит активный узел по id после пересоздания UI', () async {
      final h = await buildHarness(NativeVpnStatus.connected);
      final node = h.home.nodes.first;

      await h.home.connection.connect(node.toServerNode());
      await h.home.quickConnect();
      // Имитируем пересоздание контроллера без origin (после возврата в Activity).
      expect(h.home.connection.currentNodeOrigin, isNull);
      expect(h.home.current?.id, node.id);
    });

    test('quickSetProtocol переключает протокол из шторки и возвращает «Авто»',
        () async {
      final h = await buildHarness(NativeVpnStatus.connected);

      await h.coordinator.handle(NotificationConstants.quickActionConnect);
      expect(h.home.connection.state, ConnectionState.connected);
      final nodeId = h.home.nodes.first.id;

      await h.coordinator.handle(
        '${NotificationConstants.quickActionProtocolPrefix}${ProtocolType.vlessReality.name}',
      );
      expect(
        h.home.protocolPreferences.preferenceFor(nodeId),
        ProtocolType.vlessReality,
      );
      expect(
        h.home.connection.currentNode?.protocol,
        ProtocolType.vlessReality,
      );

      await h.coordinator.handle(
        '${NotificationConstants.quickActionProtocolPrefix}auto',
      );
      expect(h.home.protocolPreferences.preferenceFor(nodeId), isNull);
    });

    test('ждёт синхронизацию с живым туннелем перед сменой канала', () async {
      await setupTestDependencies();
      final sub = GetIt.instance<SubscriptionController>();
      await sub.addFromRaw(asJson(minimalSubscription()));
      final sessionMemory = TunnelSessionMemory(
        storage: GetIt.instance<KeyValueStorage>(),
      );

      final firstChannel = _AsyncStatusVpnChannel(
        outcome: NativeVpnStatus.connected,
      );
      final firstService = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: firstChannel,
        sessionMemory: sessionMemory,
      );
      final firstConnection = ConnectionController(firstService);
      final firstHome = HomeSelectionController(
        providers: GetIt.instance<ProvidersController>(),
        servers: GetIt.instance<ServerListController>(),
        protocolPreferences: GetIt.instance<NodeProtocolPreferenceController>(),
        connection: firstConnection,
      );
      final firstShell = _SpyShellChannel();
      final firstCoordinator = QuickActionCoordinator(
        shell: firstShell,
        selection: firstHome,
        providers: GetIt.instance<ProvidersController>(),
      );
      await firstCoordinator.handle(NotificationConstants.quickActionConnect);
      expect(firstConnection.state, ConnectionState.connected);
      final nodeId = firstHome.nodes.first.id;
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await firstCoordinator.dispose();
      firstShell.dispose();
      firstHome.dispose();
      firstConnection.dispose();
      firstChannel.dispose();

      // Имитируем пересоздание Activity: движок Flutter новый, VPN ещё жив.
      final gate = Completer<void>();
      final channel = _AsyncStatusVpnChannel(
        outcome: NativeVpnStatus.connected,
        runningInitially: true,
        statusGate: gate,
      );
      final service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        sessionMemory: sessionMemory,
      );
      final connection = ConnectionController(service);
      final home = HomeSelectionController(
        providers: GetIt.instance<ProvidersController>(),
        servers: GetIt.instance<ServerListController>(),
        protocolPreferences: GetIt.instance<NodeProtocolPreferenceController>(),
        connection: connection,
      );
      final shell = _SpyShellChannel();
      final coordinator = QuickActionCoordinator(
        shell: shell,
        selection: home,
        providers: GetIt.instance<ProvidersController>(),
      );
      addTearDown(() async {
        await coordinator.dispose();
        shell.dispose();
        home.dispose();
        connection.dispose();
        channel.dispose();
      });

      final pending = coordinator.handle(
        '${NotificationConstants.quickActionProtocolPrefix}${ProtocolType.vlessReality.name}',
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(shell.finishCalls, 0);
      expect(connection.state, ConnectionState.disconnected);

      gate.complete();
      await pending;
      expect(shell.finishCalls, 1);
      expect(
        GetIt.instance<NodeProtocolPreferenceController>()
            .preferenceFor(nodeId),
        ProtocolType.vlessReality,
      );
    });
  });
}
