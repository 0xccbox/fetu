import 'package:fetu/core/constants/server_constants.dart';
import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/core/di/modules/protected_storage_recovery.dart';
import 'package:fetu/core/network/device_identity.dart';
import 'package:fetu/core/storage/secure_subscription_storage.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_session_memory.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_secure_storage.dart';
import '../../helpers/subscription_fixtures.dart';
import '../../helpers/test_storage.dart';

class _FailingResetStorage extends FakeSecureStorage {
  @override
  Future<void> deleteAll({
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      throw StateError('secure reset failed');
}

void main() {
  const node = ServerNode(
    id: 'srv-1',
    name: 'Berlin',
    countryCode: 'DE',
    address: '198.51.100.1',
    protocol: ProtocolType.hysteria2,
    config: {'port': 443, 'password': 'secret'},
  );

  test('reset стирает повреждённое хранилище, провайдеров, HWID и сессию',
      () async {
    final legacy = TestStorage();
    final backend = ThrowingSecureStorage();
    await backend.write(key: SubscriptionConstants.storageKey, value: 'old');
    await legacy.write(
      key: SubscriptionConstants.storageKey,
      value: 'legacy-sub',
    );
    await legacy.write(
      key: SubscriptionConstants.deviceIdStorageKey,
      value: 'legacy-hwid',
    );
    await legacy.write(
      key: SubscriptionConstants.extraIndexKey,
      value: '["subscription.extra.1"]',
    );

    final secure = SerializedSecureStorage(backend);
    final storage = SecureSubscriptionStorage(legacy: legacy, secure: secure);
    final primary = SubscriptionController(
      storage: storage,
      fetcher: (_) async => asJson(minimalSubscription()),
    );
    await primary.initialize();
    expect(primary.restoreFailed, isTrue);

    final providers = ProvidersController(
      primary: primary,
      storage: storage,
      createExtra: (key) => SubscriptionController(
        storage: storage,
        storageKey: key,
        fetcher: (_) async => asJson(minimalSubscription()),
      ),
    );
    final deviceIdentity = DeviceIdentity(storage: storage);
    final sessionMemory = TunnelSessionMemory(storage: storage);
    await sessionMemory.save(
      const TunnelSessionRecord(node: node, candidates: [node]),
    );

    final recovery = ProtectedStorageRecovery(
      secureStorage: secure,
      providers: providers,
      deviceIdentity: deviceIdentity,
      sessionMemory: sessionMemory,
    );

    expect(await recovery.reset(), isTrue);
    expect(backend.deleteAllCalls, 1);
    expect(primary.restoreFailed, isFalse);
    expect(primary.subscription, isNull);
    expect(await legacy.read(key: SubscriptionConstants.storageKey), isNull);
    expect(
      await legacy.read(key: SubscriptionConstants.deviceIdStorageKey),
      isNull,
    );
    expect(await legacy.read(key: SubscriptionConstants.extraIndexKey), isNull);
    expect(await legacy.read(key: 'subscription.extra.1'), isNull);
    expect(await sessionMemory.load(), isNull);
    expect(
      await legacy.read(key: ServerConstants.lastServerStorageKey),
      isNull,
    );
    providers.dispose();
  });

  test('reset возвращает false и не трогает провайдеров при сбое сброса',
      () async {
    final primary = SubscriptionController(
      fetcher: (_) async => asJson(minimalSubscription()),
    );
    await primary.addFromUrl('https://provider.example/sub');
    final providers = ProvidersController(
      primary: primary,
      createExtra: (_) => SubscriptionController(),
    );
    final recovery = ProtectedStorageRecovery(
      secureStorage: SerializedSecureStorage(_FailingResetStorage()),
      providers: providers,
    );

    expect(await recovery.reset(), isFalse);
    expect(primary.subscription, isNotNull);
    providers.dispose();
  });
}
