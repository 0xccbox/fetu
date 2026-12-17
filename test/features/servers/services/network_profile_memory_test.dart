import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  test('forgetRelayIds очищает ссылку на удалённый релей, сохраняя профиль',
      () async {
    final storage = TestStorage();
    final memory = NetworkProfileMemory(storage: storage);
    await memory.initialize();
    await memory.recordSuccess(
      protocol: ProtocolType.vlessReality,
      relayId: 'relay-old',
      fingerprint: 'wifi:home',
    );

    await memory.forgetRelayIds({'relay-other'});
    expect(
      (await memory.getProfile(fingerprint: 'wifi:home'))?.preferredRelayId,
      'relay-old',
    );

    await memory.forgetRelayIds({'relay-old'});
    final profile = await memory.getProfile(fingerprint: 'wifi:home');
    expect(profile?.preferredRelayId, isNull);
    expect(profile?.preferredProtocol, ProtocolType.vlessReality);

    final restored = NetworkProfileMemory(storage: storage);
    await restored.initialize();
    expect(
      (await restored.getProfile(fingerprint: 'wifi:home'))?.preferredRelayId,
      isNull,
    );
  });
}
