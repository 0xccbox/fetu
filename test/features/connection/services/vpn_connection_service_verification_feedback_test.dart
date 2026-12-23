import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../mocks/mock_vpn_method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'Android-шторка получает «идёт проверка» на connecting и сброс после connected',
      () async {
    final channel = MockVpnMethodChannel();
    final service = VpnConnectionService(channel: channel);
    addTearDown(() {
      service.dispose();
      channel.dispose();
    });
    final pendingOnConnecting = <bool>[];
    service.stateStream.listen((state) {
      if (state == ConnectionState.connecting) {
        pendingOnConnecting.add(channel.trafficVerificationPending);
      }
    });

    await service.connect(
      SubscriptionNode.fromJson(validNode()).toServerNode(),
    );
    // Событие connected из мок-канала доставляется слушателю следующей
    // микрозадачей уже после возврата connect().
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(service.currentState, ConnectionState.connected);
    expect(pendingOnConnecting, [true]);
    expect(channel.trafficVerificationPending, isFalse);
    expect(channel.trafficVerificationCalls, greaterThanOrEqualTo(2));
  });
}
