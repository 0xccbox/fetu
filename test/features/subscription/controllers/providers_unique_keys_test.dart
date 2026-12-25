import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';

void main() {
  test('добавление провайдеров в одну микросекунду даёт разные ключи хранения',
      () async {
    final storage = TestStorage();
    SubscriptionController makeController(String key) => SubscriptionController(
          storage: storage,
          storageKey: key,
          fetcher: (_) async => asJson(minimalSubscription()),
        );

    final providers = ProvidersController(
      primary: SubscriptionController(
        storage: storage,
        fetcher: (_) async => asJson(minimalSubscription()),
      ),
      storage: storage,
      createExtra: makeController,
      clock: () => DateTime.fromMicrosecondsSinceEpoch(123456),
    );
    addTearDown(providers.dispose);

    final first = await providers.addFromUrl('https://api.test-vpn.com/sub/a');
    expect(first, isNull);

    // Две параллельные вставки при неизменных часах (грубый таймер ОС / один тик).
    final results = await Future.wait([
      providers.addFromUrl('https://api.test-vpn.com/sub/b'),
      providers.addFromUrl('https://api.test-vpn.com/sub/c'),
    ]);
    expect(results, [isNull, isNull]);

    final keys = providers.all.map((p) => p.storageKey).toList();
    expect(providers.all, hasLength(3));
    expect(keys.toSet(), hasLength(3), reason: 'ключи провайдеров уникальны');
    expect(providers.all.every((p) => p.subscription != null), isTrue);
  });
}
