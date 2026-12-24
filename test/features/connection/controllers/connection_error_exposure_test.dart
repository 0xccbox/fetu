import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/connection/widgets/connection_status_view.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../mocks/mock_vpn_method_channel.dart';

void main() {
  group('Отображение асинхронных ошибок подключения', () {
    late MockVpnMethodChannel channel;
    late VpnConnectionService service;
    late ConnectionController controller;

    const testNode = ServerNode(
      id: 'node-1',
      name: 'Test Server',
      countryCode: 'NL',
      address: '10.0.0.1',
      protocol: ProtocolType.vlessReality,
      config: {
        'port': 443,
        'uuid': '00000000-0000-0000-0000-000000000000',
        'reality': {'public_key': 'test-key', 'short_id': '12'},
      },
    );

    setUp(() {
      channel = MockVpnMethodChannel();
      service = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
      );
      controller = ConnectionController(service);
    });

    tearDown(() {
      controller.dispose();
      channel.dispose();
    });

    test('асинхронная ошибка ядра выставляет connectFailed вместо null',
        () async {
      await controller.connect(testNode);
      channel.simulateError('establish failed');
      await pumpEventQueue();

      expect(controller.state, ConnectionState.error);
      expect(controller.errorCode, ConnectionError.connectFailed);
    });

    test('код VPN_ELEVATION_REQUIRED из errorStream переносится в controller',
        () async {
      await controller.connect(testNode);
      channel.simulateError('VPN_ELEVATION_REQUIRED');
      await pumpEventQueue();

      expect(controller.state, ConnectionState.error);
      expect(controller.errorCode, ConnectionError.elevationRequired);
    });

    test('тихая смерть сервера даёт честный код channelsExhausted', () async {
      await controller.connect(testNode);
      channel.simulateError(DiagnosticsConstants.channelsExhaustedError);
      await pumpEventQueue();

      expect(controller.state, ConnectionState.error);
      expect(controller.errorCode, ConnectionError.channelsExhausted);
      // Перевод существует на обоих языках — страж l10n проверит паритет.
      expect(
        AppLocalizationsRu().connectionErrorChannelsExhausted,
        isNotEmpty,
      );
    });

    test('следующий connecting/connected очищает предыдущий errorCode',
        () async {
      channel.simulateError('establish failed');
      await pumpEventQueue();
      expect(controller.errorCode, ConnectionError.connectFailed);

      await controller.connect(testNode);
      await pumpEventQueue();
      expect(controller.state, ConnectionState.connected);
      expect(controller.errorCode, isNull);
    });

    test('повтор последней ошибки переподключает тот же узел без ошибки',
        () async {
      channel.failNextConnect();
      await expectLater(controller.connect(testNode), throwsA(anything));
      await pumpEventQueue();

      expect(controller.state, ConnectionState.error);
      expect(controller.errorCode, ConnectionError.connectFailed);
      expect(controller.canRetryLastConnection, isTrue);

      await controller.retryLastConnection();
      await pumpEventQueue();

      expect(controller.state, ConnectionState.connected);
      expect(controller.errorCode, isNull);
      expect(controller.currentNode?.id, testNode.id);
      expect(controller.canRetryLastConnection, isFalse);
    });

    test('Kill Switch ошибка не предлагает повтор последнего подключения',
        () async {
      await controller.connect(testNode);
      channel.simulateError('kill_switch_active');
      await pumpEventQueue();

      expect(controller.errorCode, ConnectionError.killSwitchActive);
      expect(controller.canRetryLastConnection, isFalse);
    });

    test(
        'сбой подключения с удержанием Kill Switch показывает killSwitchActive',
        () async {
      final ksChannel = MockVpnMethodChannel()
        ..killSwitchEnabled = true
        ..failNextConnect();
      final ksService = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: ksChannel,
        killSwitchEnabled: () => true,
      );
      final ksController = ConnectionController(ksService);
      addTearDown(() {
        ksController.dispose();
        ksChannel.dispose();
      });

      await expectLater(
        ksController.connect(testNode),
        throwsA(anything),
      );
      await pumpEventQueue();

      expect(ksController.isKillSwitchActive, isTrue);
      expect(ksController.errorCode, ConnectionError.killSwitchActive);
      expect(ksController.canRetryLastConnection, isFalse);
    });

    test('ConnectionStatusView показывает этапы подготовки и защиты', () {
      final l10n = AppLocalizationsRu();
      const preparing = ConnectionStatusView(
        state: ConnectionState.disconnected,
        error: null,
        switching: false,
        preparing: true,
        duration: 0,
        download: 0,
        upload: 0,
        ping: null,
      );
      const securing = ConnectionStatusView(
        state: ConnectionState.connecting,
        error: null,
        switching: false,
        duration: 0,
        download: 0,
        upload: 0,
        ping: null,
      );

      expect(preparing.title(l10n), l10n.connectionStagePreparing);
      expect(securing.title(l10n), l10n.connectionStageSecuring);
    });

    test('ConnectionStatusView при state=error показывает статус ошибки', () {
      final l10n = AppLocalizationsRu();
      const view = ConnectionStatusView(
        state: ConnectionState.error,
        error: null,
        switching: false,
        duration: 0,
        download: 0,
        upload: 0,
        ping: null,
      );

      expect(view.tone, StatusTone.error);
      expect(view.title(l10n), l10n.statusError);
      expect(view.subtitle(l10n), l10n.connectionErrorConnectFailed);
    });
  });
}
