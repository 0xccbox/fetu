import 'dart:async';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/bootstrap_dns_selector.dart';
import 'package:fetu/features/connection/services/singbox_routing_builder.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/subscription/models/subscription_network_hints.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BootstrapDnsSelector', () {
    test('выбирает первый достижимый резолвер по приоритету', () async {
      final selector = BootstrapDnsSelector(
        probe: (endpoint, _) async => endpoint.rawAddress.contains('quad9.net'),
        timeout: const Duration(milliseconds: 50),
      );
      final selected = await selector.refresh([
        DnsEndpoint.defaultPrimary,
        DnsEndpoint.defaultFallback,
      ]);
      expect(selected, DnsEndpoint.defaultFallback);
    });

    test('если не ответил никто — возвращает null для локального fallback',
        () async {
      final selector = BootstrapDnsSelector(
        probe: (_, __) async => false,
        timeout: const Duration(milliseconds: 50),
      );
      final selected = await selector.refresh([
        DnsEndpoint.defaultPrimary,
        DnsEndpoint.defaultFallback,
      ]);
      expect(selected, isNull);
    });

    test('кэширует результат для той же сети и кандидатов', () async {
      var calls = 0;
      final selector = BootstrapDnsSelector(
        probe: (_, __) async {
          calls++;
          return true;
        },
        timeout: const Duration(milliseconds: 50),
      );
      await selector.refresh([DnsEndpoint.defaultPrimary], cacheKey: 'wifi:1');
      await selector.refresh([DnsEndpoint.defaultPrimary], cacheKey: 'wifi:1');
      expect(calls, 1);
    });
  });

  group('BootstrapDnsSelector — параллельные обновления', () {
    test('одновременные вызовы одной сети делят один зонд и его результат',
        () async {
      final gate = Completer<bool>();
      var calls = 0;
      final selector = BootstrapDnsSelector(
        probe: (_, __) {
          calls++;
          return gate.future;
        },
        timeout: const Duration(milliseconds: 50),
      );

      final first = selector.refresh(
        [DnsEndpoint.defaultPrimary],
        cacheKey: 'wifi:1',
      );
      final second = selector.refresh(
        [DnsEndpoint.defaultPrimary],
        cacheKey: 'wifi:1',
      );
      await Future<void>.delayed(Duration.zero);
      expect(calls, 1);

      gate.complete(true);
      expect(await first, DnsEndpoint.defaultPrimary);
      expect(await second, DnsEndpoint.defaultPrimary);
      expect(calls, 1);
    });

    test('устаревший результат другой сети не перетирает свежий выбор',
        () async {
      final oldStarted = Completer<void>();
      final oldGate = Completer<bool>();
      final selector = BootstrapDnsSelector(
        probe: (endpoint, _) {
          if (endpoint.rawAddress == DnsEndpoint.defaultPrimary.rawAddress) {
            if (!oldStarted.isCompleted) oldStarted.complete();
            return oldGate.future;
          }
          return Future<bool>.value(true);
        },
        timeout: const Duration(milliseconds: 50),
      );

      final stale = selector.refresh(
        [DnsEndpoint.defaultPrimary],
        cacheKey: 'wifi:old',
      );
      await oldStarted.future;

      final fresh = await selector.refresh(
        [DnsEndpoint.defaultFallback],
        cacheKey: 'cellular:new',
      );
      expect(fresh, DnsEndpoint.defaultFallback);
      expect(selector.selected, DnsEndpoint.defaultFallback);

      oldGate.complete(true);
      await stale;
      expect(selector.selected, DnsEndpoint.defaultFallback);
      expect(
        await selector.refresh(
          [DnsEndpoint.defaultFallback],
          cacheKey: 'cellular:new',
        ),
        DnsEndpoint.defaultFallback,
      );
    });
  });

  group('BootstrapDnsSelector — возврат к закэшированной сети', () {
    test('отменяет незавершённое обновление другой сети', () async {
      final bStarted = Completer<void>();
      final bGate = Completer<bool>();
      final selector = BootstrapDnsSelector(
        probe: (endpoint, _) {
          if (endpoint.rawAddress == DnsEndpoint.defaultPrimary.rawAddress) {
            return Future<bool>.value(true);
          }
          if (!bStarted.isCompleted) bStarted.complete();
          return bGate.future;
        },
        timeout: const Duration(milliseconds: 50),
      );

      expect(
        await selector.refresh(
          [DnsEndpoint.defaultPrimary],
          cacheKey: 'wifi:a',
        ),
        DnsEndpoint.defaultPrimary,
      );

      final pendingB = selector.refresh(
        [DnsEndpoint.defaultFallback],
        cacheKey: 'cellular:b',
      );
      await bStarted.future;

      expect(
        await selector.refresh(
          [DnsEndpoint.defaultPrimary],
          cacheKey: 'wifi:a',
        ),
        DnsEndpoint.defaultPrimary,
      );

      bGate.complete(true);
      expect(await pendingB, DnsEndpoint.defaultPrimary);
      expect(selector.selected, DnsEndpoint.defaultPrimary);
      expect(
        await selector.refresh(
          [DnsEndpoint.defaultPrimary],
          cacheKey: 'wifi:a',
        ),
        DnsEndpoint.defaultPrimary,
      );
    });
  });

  group('SingBoxBootstrapResolver в конфиге', () {
    test('без проверенного резолвера остаётся локальный bootstrap-dns', () {
      const routing = RoutingSnapshot();
      final dns = SingBoxRoutingBuilder.buildDnsConfig(routing: routing);
      final servers = (dns['servers'] as List).cast<Map<String, dynamic>>();
      expect(servers.any((s) => s['tag'] == 'bootstrap-doh'), isFalse);
      final route = SingBoxRoutingBuilder.buildRouteConfig(routing: routing);
      expect(route['default_domain_resolver'], 'bootstrap-dns');
    });

    test('проверенный резолвер становится прямым bootstrap-doh', () {
      const routing = RoutingSnapshot(
        bootstrapDns: DnsEndpoint(
          rawAddress: 'https://dns.quad9.net/dns-query',
          bootstrapIp: '9.9.9.9',
        ),
      );
      final dns = SingBoxRoutingBuilder.buildDnsConfig(routing: routing);
      final servers = (dns['servers'] as List).cast<Map<String, dynamic>>();
      final bootstrap = servers.firstWhere((s) => s['tag'] == 'bootstrap-doh');
      expect(bootstrap['server'], '9.9.9.9');
      expect(bootstrap.containsKey('detour'), isFalse);
      final route = SingBoxRoutingBuilder.buildRouteConfig(routing: routing);
      expect(route['default_domain_resolver'], 'bootstrap-doh');
    });
  });

  group('NetworkHintRule не мутирует исходный узел', () {
    test('после снятия подсказки порт возвращается к исходному', () {
      const hint = NetworkHintRule(recommendedPort: 8443, tlsFragment: true);
      const base = ServerNode(
        id: 'n1',
        name: 'NL',
        countryCode: 'NL',
        address: 'nl.example.com',
        protocol: ProtocolType.vless,
        config: {'port': 443, 'uuid': 'u'},
      );
      final applied = hint.applyToNode(base);
      expect(applied.config['port'], 8443);
      expect(base.config['port'], 443);
      expect(base.config['tls_fragment'], isNull);
    });
  });
}
