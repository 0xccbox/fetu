import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/core/di/modules/probe_urls_resolver.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/models/probe_point.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';
import '../../../helpers/test_storage.dart';

void main() {
  late TestStorage storage;
  SubscriptionController? controller;

  Future<void> register({
    required String url,
    List<String> healthCheckUrls = const <String>[],
    List<String> updateFallbackUrls = const <String>[],
  }) async {
    controller = SubscriptionController(
      storage: storage,
      fetcher: (_) async => asJson({
        ...minimalSubscription(),
        if (updateFallbackUrls.isNotEmpty)
          'update': {
            'url': url,
            'fallback_urls': updateFallbackUrls,
          },
        if (healthCheckUrls.isNotEmpty)
          'features': {'health_check_urls': healthCheckUrls},
      }),
    );
    await controller!.addFromUrl(url);
    sl.registerSingleton<SubscriptionController>(controller!);
    sl.registerSingleton<VpnConnectionService>(
      VpnConnectionService(mode: VpnServiceMode.mock),
    );
  }

  setUp(() async {
    storage = TestStorage();
    await storage.init();
    await sl.reset();
  });

  tearDown(() async {
    controller?.dispose();
    await sl.reset();
  });

  group('resolveProviderProbePoints', () {
    test('без подписки и сервиса — пустой список', () {
      expect(resolveProviderProbePoints(), isEmpty);
    });

    test('своя точка из health_check_urls идёт первой', () async {
      await register(
        url: 'https://panel.example.com/sub/token',
        healthCheckUrls: const ['https://probe.example.net/204'],
      );

      expect(resolveProviderProbePoints(), const <ProbePoint>[
        (host: 'probe.example.net', port: 443),
        (host: 'panel.example.com', port: 443),
      ]);
    });

    test('порт берётся из адреса проверки', () async {
      await register(
        url: 'https://panel.example.com/sub/token',
        healthCheckUrls: const [
          'http://probe.example.net:8080/204',
          'https://probe.example.net:8443/204',
        ],
      );

      expect(resolveProviderProbePoints(), const <ProbePoint>[
        (host: 'probe.example.net', port: 8443),
        (host: 'panel.example.com', port: 443),
      ]);
      expect(
        resolveActiveHealthCheckUrls().first,
        Uri.parse('https://probe.example.net:8443/204'),
      );
    });

    test('без health_check_urls берутся домены подписки и её зеркал', () async {
      await register(
        url: 'https://panel.example.com/sub/token',
        updateFallbackUrls: const ['https://mirror.example.org/sub/token'],
      );

      expect(resolveProviderProbePoints(), const <ProbePoint>[
        (host: 'panel.example.com', port: 443),
        (host: 'mirror.example.org', port: 443),
      ]);
    });

    test('порт домена подписки берётся из ссылки', () async {
      await register(url: 'https://panel.example.com:8443/sub/token');

      expect(resolveProviderProbePoints(), const <ProbePoint>[
        (host: 'panel.example.com', port: 8443),
      ]);
    });

    test('http-ссылка подписки проверяется на порту 80', () async {
      await register(url: 'http://panel.example.com/sub/token');

      expect(resolveProviderProbePoints(), const <ProbePoint>[
        (host: 'panel.example.com', port: 80),
      ]);
    });

    test('дубли доменов не повторяются', () async {
      await register(
        url: 'https://panel.example.com/sub/token',
        healthCheckUrls: const ['https://panel.example.com/204'],
      );

      expect(resolveProviderProbePoints(), const <ProbePoint>[
        (host: 'panel.example.com', port: 443),
      ]);
    });

    test('число точек ограничено константой', () async {
      await register(
        url: 'https://panel.example.com/sub/token',
        healthCheckUrls: const [
          'https://a.example.net/204',
          'https://b.example.net/204',
          'https://c.example.net/204',
          'https://d.example.net/204',
        ],
      );

      expect(
        resolveProviderProbePoints(),
        hasLength(FailoverConstants.maxProviderProbePoints),
      );
    });
  });
}
