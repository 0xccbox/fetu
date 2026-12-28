import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fetu/features/settings/models/subscription_auto_update_interval.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/services/subscription_fetcher.dart';
import 'package:fetu/features/subscription/services/subscription_updater.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';

void main() {
  group('SubscriptionUpdater', () {
    test('планирует интервал по update.interval и сохраняет LKG при сбое',
        () async {
      final storage = TestStorage();
      await storage.init();
      var failFetch = false;
      var subName = 'Initial VPN';

      final controller = SubscriptionController(
        storage: storage,
        enableAutoUpdate: true,
        fetcher: (_) async {
          if (failFetch) {
            throw StateError('Network down');
          }
          return asJson({
            ...minimalSubscription(),
            'name': subName,
            'update': {
              'url': 'https://provider.example/sub',
              'interval': 600,
            },
          });
        },
      );
      addTearDown(controller.dispose);

      await controller.addFromUrl('https://provider.example/sub');
      expect(controller.subscription?.name, 'Initial VPN');
      expect(
        controller.updater?.activeInterval,
        const Duration(seconds: 600),
      );

      // Сбой обновления -> остаётся LKG-подписка.
      failFetch = true;
      final failedOk = await controller.updater!.triggerNow();
      expect(failedOk, isFalse);
      expect(controller.updater?.status, SubscriptionUpdateStatus.fallbackLkg);
      expect(controller.subscription?.name, 'Initial VPN');

      // Восстановление сети -> подписка обновляется.
      failFetch = false;
      subName = 'Updated VPN';
      final ok = await controller.updater!.triggerNow();
      expect(ok, isTrue);
      expect(controller.updater?.status, SubscriptionUpdateStatus.succeeded);
      expect(controller.subscription?.name, 'Updated VPN');
    });

    test('останавливает таймер при remove() и отсутствии update.url', () async {
      final updater = SubscriptionUpdater(onRefresh: () async {});
      addTearDown(updater.dispose);

      updater.configure(
        Subscription.fromJson({
          ...minimalSubscription(),
          'update': const {
            'url': 'https://provider.example/sub',
            'interval': 60,
          },
        }),
      );
      // Клэмпится к минимуму (300с).
      expect(updater.activeInterval, const Duration(seconds: 300));

      updater.configure(Subscription.fromJson(minimalSubscription()));
      expect(updater.activeInterval, isNull);
    });

    test(
        'remove() во время загрузки не даёт устаревшему fetch перезаписать состояние',
        () async {
      final storage = TestStorage();
      await storage.init();

      final controller = SubscriptionController(
        storage: storage,
        enableAutoUpdate: true,
        fetcher: (_) async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          return asJson({
            ...minimalSubscription(),
            'update': {
              'url': 'https://provider.example/sub',
              'interval': 600,
            },
          });
        },
      );
      addTearDown(controller.dispose);

      final future = controller.addFromUrl('https://provider.example/sub');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await controller.remove();
      await future;

      expect(controller.subscription, isNull);
      expect(controller.updater?.activeInterval, isNull);
    });

    test(
        'ручной выбор пользователя главнее интервала сервиса; off отключает таймер',
        () async {
      final updater = SubscriptionUpdater(onRefresh: () async {});
      addTearDown(updater.dispose);

      final sub = Subscription.fromJson({
        ...minimalSubscription(),
        'update': const {
          'url': 'https://provider.example/sub',
          'interval': 10800, // 3 часа от сервиса
        },
      });

      // В режиме «От сервиса» берётся 3 часа.
      updater.configure(
        sub,
        preference: SubscriptionAutoUpdateInterval.auto,
      );
      expect(updater.activeInterval, const Duration(hours: 3));

      // Пользователь выставил 1 час — приоритет у пользователя.
      updater.configure(
        sub,
        preference: SubscriptionAutoUpdateInterval.hours1,
      );
      expect(updater.activeInterval, const Duration(hours: 1));

      // Выкл — автообновление остановлено.
      updater.configure(
        sub,
        preference: SubscriptionAutoUpdateInterval.off,
      );
      expect(updater.activeInterval, isNull);
    });

    test(
        'URI-подписка использует Profile-Update-Interval из HTTP-заголовка и догоняет просроченное обновление',
        () async {
      final storage = TestStorage();
      await storage.init();
      var now = DateTime(2026, 12, 6, 10, 0);
      var fetchCount = 0;

      final httpFetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        httpGet: (url, _) async {
          fetchCount++;
          return Response<String>(
            requestOptions: RequestOptions(path: url),
            statusCode: 200,
            data:
                'vless://11111111-1111-1111-1111-111111111111@1.2.3.4:443#Node-$fetchCount',
            headers: Headers.fromMap({
              'profile-update-interval': ['2'],
            }),
          );
        },
      );

      final first = SubscriptionController(
        storage: storage,
        httpFetcher: httpFetcher,
        enableAutoUpdate: true,
        clock: () => now,
      );
      await first.addFromUrl('https://panel.example/sub');
      expect(first.updater?.activeInterval, const Duration(hours: 2));
      expect(fetchCount, 1);
      first.dispose();

      // Прошло 3 часа (> 2 ч): при запуске контроллера обновление должно догнаться.
      now = now.add(const Duration(hours: 3));
      final restored = SubscriptionController(
        storage: storage,
        httpFetcher: httpFetcher,
        enableAutoUpdate: true,
        clock: () => now,
      );
      addTearDown(restored.dispose);
      final refreshed = Completer<void>();
      restored.addListener(() {
        if (!refreshed.isCompleted &&
            !restored.isLoading &&
            restored.subscription?.nodes.first.name == 'Node-2') {
          refreshed.complete();
        }
      });
      await restored.initialize();
      await refreshed.future.timeout(const Duration(seconds: 5));

      expect(fetchCount, 2);
      expect(restored.subscription?.nodes.first.name, 'Node-2');

      // Через ещё 2 часа проверка на resume тоже сработает.
      now = now.add(const Duration(hours: 2, minutes: 1));
      final resumed = await restored.checkAutoUpdateIfDue();
      expect(resumed, isTrue);
      expect(fetchCount, 3);
    });

    test(
        'JSON update без interval сохраняет Profile-Update-Interval из заголовка после перезапуска',
        () async {
      final storage = TestStorage();
      await storage.init();

      final httpFetcher = SubscriptionHttpFetcher(
        sleep: (_) async {},
        httpGet: (url, _) async => Response<String>(
          requestOptions: RequestOptions(path: url),
          statusCode: 200,
          data: asJson({
            ...minimalSubscription(),
            'update': {'url': 'https://panel.example/sub'},
          }),
          headers: Headers.fromMap({
            'profile-update-interval': ['4'],
          }),
        ),
      );

      final first = SubscriptionController(
        storage: storage,
        httpFetcher: httpFetcher,
        enableAutoUpdate: true,
      );
      await first.addFromUrl('https://panel.example/sub');
      expect(first.updater?.activeInterval, const Duration(hours: 4));
      first.dispose();

      final restored = SubscriptionController(
        storage: storage,
        httpFetcher: httpFetcher,
        enableAutoUpdate: true,
      );
      addTearDown(restored.dispose);
      await restored.initialize();

      expect(restored.updater?.activeInterval, const Duration(hours: 4));
    });

    test(
        'backoff при сбое: не спамит в checkDueIfNeeded до истечения паузы и сбрасывается при успехе',
        () async {
      var now = DateTime(2026, 12, 6, 12, 0);
      var shouldFail = true;
      var busy = false;
      var calls = 0;

      final updater = SubscriptionUpdater(
        clock: () => now,
        onRefresh: () async {
          calls++;
          if (shouldFail) throw StateError('offline');
        },
      );
      updater.bindRefreshHandler(
        () async {
          calls++;
          if (shouldFail) throw StateError('offline');
        },
        isBusy: () => busy,
      );
      addTearDown(updater.dispose);

      updater.configure(
        Subscription.fromJson({
          ...minimalSubscription(),
          'update': const {
            'url': 'https://provider.example/sub',
            'interval': 3600,
          },
        }),
      );

      // Если контроллер занят ручным обновлением — пропуск без ошибки.
      busy = true;
      expect(await updater.triggerNow(), isFalse);
      expect(updater.consecutiveFailures, 0);
      expect(updater.status, SubscriptionUpdateStatus.idle);
      expect(calls, 0);

      // Первый сбой → backoff 2 минуты (120 с).
      busy = false;
      expect(await updater.triggerNow(), isFalse);
      expect(updater.consecutiveFailures, 1);
      expect(updater.status, SubscriptionUpdateStatus.fallbackLkg);
      expect(updater.nextDueAt, now.add(const Duration(minutes: 2)));

      // Через 30 секунд при resume не должно долбить сервер.
      now = now.add(const Duration(seconds: 30));
      expect(await updater.checkDueIfNeeded(), isFalse);
      expect(calls, 1);

      // Через ещё 2 минуты — повтор; снова сбой → backoff 5 минут (300 с).
      now = now.add(const Duration(minutes: 2));
      expect(await updater.checkDueIfNeeded(), isFalse);
      expect(calls, 2);
      expect(updater.consecutiveFailures, 2);
      expect(updater.nextDueAt, now.add(const Duration(minutes: 5)));

      // Сеть восстановилась → успех сбрасывает счётчик и ставит обычный интервал 1 ч.
      shouldFail = false;
      now = now.add(const Duration(minutes: 5));
      expect(await updater.checkDueIfNeeded(), isTrue);
      expect(calls, 3);
      expect(updater.consecutiveFailures, 0);
      expect(updater.status, SubscriptionUpdateStatus.succeeded);
      expect(updater.nextDueAt, now.add(const Duration(hours: 1)));
    });

    test('перенастройка во время backoff сохраняет паузу и не дёргает сервер',
        () async {
      var now = DateTime(2026, 12, 6, 12, 0);
      var calls = 0;
      final updater = SubscriptionUpdater(
        clock: () => now,
        onRefresh: () async {
          calls++;
          throw StateError('offline');
        },
      );
      addTearDown(updater.dispose);
      final subscription = Subscription.fromJson({
        ...minimalSubscription(),
        'update': const {
          'url': 'https://provider.example/sub',
          'interval': 3600,
        },
      });
      updater.configure(subscription);
      expect(await updater.triggerNow(), isFalse);
      final retryAt = now.add(const Duration(minutes: 2));
      expect(updater.nextDueAt, retryAt);
      expect(updater.consecutiveFailures, 1);

      now = now.add(const Duration(seconds: 30));
      updater.configure(subscription, lastUpdatedAt: DateTime(2020));

      expect(updater.consecutiveFailures, 1);
      expect(updater.nextDueAt, retryAt);
      expect(await updater.checkDueIfNeeded(), isFalse);
      expect(calls, 1);

      now = retryAt.add(const Duration(seconds: 1));
      expect(await updater.checkDueIfNeeded(), isFalse);
      expect(calls, 2);
      expect(updater.consecutiveFailures, 2);
    });

    test('повторный triggerNow во время обновления делит один запрос (B39)',
        () async {
      final gate = Completer<void>();
      var calls = 0;
      final updater = SubscriptionUpdater(
        onRefresh: () async {
          calls++;
          await gate.future;
        },
      );
      addTearDown(updater.dispose);
      updater.configure(
        Subscription.fromJson({
          ...minimalSubscription(),
          'update': const {
            'url': 'https://provider.example/sub',
            'interval': 3600,
          },
        }),
      );

      final first = updater.triggerNow();
      await Future<void>.delayed(Duration.zero);
      final second = updater.triggerNow();
      expect(updater.isUpdating, isTrue);
      expect(calls, 1);
      gate.complete();

      expect(await Future.wait([first, second]), [true, true]);
      expect(calls, 1);
      expect(updater.isUpdating, isFalse);
    });
  });
}
