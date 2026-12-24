import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/home_test_harness.dart';
import 'helpers/subscription_fixtures.dart';

const _alphaUrl = 'https://alpha.example/sub';
const _betaUrl = 'https://beta.example/sub';

Map<String, dynamic> _alpha() => {
      ...minimalSubscription(nodes: [validNode(id: 'alpha-1')]),
      'name': 'Alpha VPN',
      'update': {'url': _alphaUrl, 'interval': 3600},
    };

Map<String, dynamic> _beta() => {
      ...minimalSubscription(nodes: [validNode(id: 'beta-1')]),
      'name': 'Beta VPN',
      'update': {'url': _betaUrl, 'interval': 3600},
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => setUpHomeDependencies());

  testWidgets('потянуть вниз обновляет все подписки', (tester) async {
    final haptics = <Object?>[];
    final platformMessenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    platformMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => platformMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final responses = {
      _alphaUrl: asJson(_alpha()),
      _betaUrl: asJson(_beta()),
    };
    final requests = <String>[];
    await GetIt.instance.reset();
    await setUpHomeDependencies(
      fetcher: (url) async {
        requests.add(url);
        return responses[url] ?? 'broken';
      },
    );
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: _alpha(),
    );
    final providers = GetIt.instance<ProvidersController>();
    await tester.runAsync(() => providers.addFromUrl(_betaUrl));
    await tester.pumpAndSettle();
    expect(providers.all, hasLength(2));

    responses[_alphaUrl] = asJson({
      ..._alpha(),
      'name': 'Alpha VPN v2',
    });
    responses[_betaUrl] = asJson({
      ..._beta(),
      'name': 'Beta VPN v2',
    });
    requests.clear();

    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 500),
      1000,
    );
    await tester.pump();
    // Разбор подписки идёт в isolate: даём реальному циклу событий и
    // тестовым кадрам чередоваться, пока обновление не завершится.
    for (var i = 0; i < 100; i++) {
      final done = requests.toSet().containsAll({_alphaUrl, _betaUrl}) &&
          providers.all.every((c) => !c.isLoading);
      if (done) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();

    expect(requests.toSet(), {_alphaUrl, _betaUrl});
    expect(providers.primary.subscription?.name, 'Alpha VPN v2');
    expect(providers.extras.single.subscription?.name, 'Beta VPN v2');
    expect(tester.takeException(), isNull);
    expect(haptics, contains('HapticFeedbackType.lightImpact'));
    expect(find.text('Subscriptions updated'), findsOneWidget);

    // Статус обновления гаснет по таймеру; даём ему завершиться до конца теста.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}
