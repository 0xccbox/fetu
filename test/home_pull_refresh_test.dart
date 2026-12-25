import 'dart:async';

import 'package:fetu/core/constants/server_constants.dart';
import 'package:fetu/features/servers/controllers/server_health_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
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
    final health = GetIt.instance<ServerHealthController>();
    expect(health.reportFor(providers.primary.storageKey), isNotNull);
    expect(health.reportFor(providers.extras.single.storageKey), isNotNull);
    expect(find.text('Updated · 2 of 2'), findsOneWidget);
    expect(find.text('Subscriptions updated'), findsNothing);

    // Статус обновления гаснет по таймеру; даём ему завершиться до конца теста.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'выключенная настройка отключает проверку серверов при обновлении',
      (tester) async {
    var requested = false;
    final responses = {_alphaUrl: asJson(_alpha())};
    await GetIt.instance.reset();
    await setUpHomeDependencies(
      fetcher: (url) async {
        requested = true;
        return responses[url] ?? 'broken';
      },
    );
    await GetIt.instance<SettingsController>().setCheckServersOnRefresh(false);
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: _alpha(),
    );
    final providers = GetIt.instance<ProvidersController>();
    final health = GetIt.instance<ServerHealthController>();

    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 500),
      1000,
    );
    await tester.pump();
    for (var i = 0; i < 100; i++) {
      if (requested && !providers.primary.isLoading) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();

    expect(requested, isTrue);
    expect(health.reportFor(providers.primary.storageKey), isNull);
    expect(find.text('Subscriptions updated'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('долгая проверка серверов показывает прогресс, затем итог',
      (tester) async {
    final probeGate = Completer<Duration?>();
    var requested = false;
    final responses = {_alphaUrl: asJson(_alpha())};
    await GetIt.instance.reset();
    await setUpHomeDependencies(
      tcpProbe: (_, __, ___) => probeGate.future,
      fetcher: (url) async {
        requested = true;
        return responses[url] ?? 'broken';
      },
    );
    await bootHome(
      tester,
      const Size(390, 820),
      subscription: _alpha(),
    );
    final providers = GetIt.instance<ProvidersController>();

    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 500),
      1000,
    );
    await tester.pump();
    for (var i = 0; i < 100; i++) {
      if (requested && !providers.primary.isLoading) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(milliseconds: 300));
    // Пока идёт задержка перед прогрессом — нет двойного уведомления.
    expect(find.text('Subscriptions updated'), findsNothing);
    expect(find.text('Checking: 1'), findsNothing);

    await tester.pump(ServerConstants.slowHealthNoticeDelay);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Checking: 1'), findsOneWidget);

    probeGate.complete(const Duration(milliseconds: 25));
    await tester.pumpAndSettle();
    expect(find.text('Updated · 1 of 1'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('частичный сбой обновления не маскируется под общий успех',
      (tester) async {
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

    responses[_betaUrl] = 'broken';
    requests.clear();

    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 500),
      1000,
    );
    await tester.pump();
    for (var i = 0; i < 100; i++) {
      final done = requests.toSet().containsAll({_alphaUrl, _betaUrl}) &&
          providers.all.every((c) => !c.isLoading);
      if (done) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(milliseconds: 200));
    // При частичном сбое предупреждение не перетирается ни общим успехом,
    // ни зелёным счётчиком ответивших серверов.
    expect(find.text('1 of 2 updated'), findsOneWidget);
    expect(find.text('Updated · 2 of 2'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 updated'), findsOneWidget);
    expect(find.text('Updated · 2 of 2'), findsNothing);
    expect(find.text('Answering: 2'), findsNothing);
    final health = GetIt.instance<ServerHealthController>();
    expect(health.reportFor(providers.primary.storageKey), isNotNull);
    expect(health.reportFor(providers.extras.single.storageKey), isNotNull);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}
