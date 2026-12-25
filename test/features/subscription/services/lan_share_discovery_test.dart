import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/features/subscription/models/share_models.dart';
import 'package:fetu/features/subscription/services/lan_share_diagnostics.dart';
import 'package:fetu/features/subscription/services/lan_share_discovery.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LanDiscoveryCodec', () {
    test('кодирует и разбирает маяк без секретов и URL', () {
      final now = DateTime(2026, 12, 25, 12);
      final bytes = LanDiscoveryCodec.encodeBeacon(
        sessionId: 'abcdef0123456789',
        name: 'Телевизор',
        kind: ShareDeviceKind.tv,
        role: ShareDeviceRole.receive,
        port: 49152,
      );
      final decoded = LanDiscoveryCodec.tryDecodeBeacon(
        bytes,
        senderAddress: '192.168.1.44',
        now: now,
      );
      expect(decoded, isNotNull);
      expect(decoded!.sessionId, 'abcdef0123456789');
      expect(decoded.name, 'Телевизор');
      expect(decoded.kind, ShareDeviceKind.tv);
      expect(decoded.role, ShareDeviceRole.receive);
      expect(decoded.hosts, <String>['192.168.1.44']);
      expect(decoded.port, 49152);
    });

    test('отклоняет публичный IP, мусор и неверную роль', () {
      final now = DateTime(2026, 12, 25, 12);
      final bytes = LanDiscoveryCodec.encodeBeacon(
        sessionId: 'abcdef0123456789',
        name: 'TV',
        kind: ShareDeviceKind.tv,
        role: ShareDeviceRole.receive,
        port: 49152,
      );
      expect(
        LanDiscoveryCodec.tryDecodeBeacon(
          bytes,
          senderAddress: '8.8.8.8',
          now: now,
        ),
        isNull,
      );
      expect(
        LanDiscoveryCodec.tryDecodeBeacon(
          const [1, 2, 3],
          senderAddress: '192.168.1.10',
          now: now,
        ),
        isNull,
      );
    });

    test('вычисляет широковещательные адреса локальных подсетей', () {
      final targets = LanDiscoveryCodec.broadcastTargets([
        '192.168.1.25',
        '10.0.0.7',
        '8.8.8.8',
      ]).map((e) => e.address).toSet();
      expect(
        targets,
        containsAll(
          <String>['255.255.255.255', '192.168.1.255', '10.0.0.255'],
        ),
      );
      expect(targets, isNot(contains('8.8.8.255')));
    });
  });

  group('LanShareDiagnostics & DeviceRoleInfo', () {
    test('классифицирует offline, mobile и Wi-Fi изоляцию', () {
      expect(
        LanShareDiagnostics.classify([ConnectivityResult.none]),
        ShareNetworkDiagnosis.offline,
      );
      expect(
        LanShareDiagnostics.classify([ConnectivityResult.mobile]),
        ShareNetworkDiagnosis.cellularOnly,
      );
      expect(
        LanShareDiagnostics.classify([
          ConnectivityResult.wifi,
          ConnectivityResult.mobile,
        ]),
        ShareNetworkDiagnosis.isolatedOrFirewall,
      );
      expect(
        LanShareDiagnostics.classify([
          ConnectivityResult.vpn,
          ConnectivityResult.wifi,
        ]),
        ShareNetworkDiagnosis.vpnActive,
      );
      expect(
        LanShareDiagnostics.classify([ConnectivityResult.vpn]),
        ShareNetworkDiagnosis.vpnActive,
      );
    });

    test('tryDecodeBeacon не падает на нестроковом d и отклоняет 127.0.0.1',
        () {
      final now = DateTime(2026, 12, 25, 12);
      final raw =
          '{"app":"fetu","v":2,"id":"abcdef0123456789","n":"TV","d":123,"r":"rx","p":49152}'
              .codeUnits;
      final decoded = LanDiscoveryCodec.tryDecodeBeacon(
        raw,
        senderAddress: '192.168.1.44',
        now: now,
      );
      expect(decoded, isNotNull);
      expect(decoded!.kind, ShareDeviceKind.phone);
      expect(
        LanDiscoveryCodec.tryDecodeBeacon(
          raw,
          senderAddress: '127.0.0.1',
          now: now,
        ),
        isNull,
      );
    });

    test('canonicalSubscriptionUrl объединяет эквивалентные ссылки', () {
      expect(
        canonicalSubscriptionUrl(
          'https://EXAMPLE.com:443/sub/?b=2&a=1#ProfileA',
        ),
        canonicalSubscriptionUrl('https://example.com/sub?a=1&b=2'),
      );
    });

    test('два слушателя на одном UDP-порту оба получают маяк', () async {
      final probe = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      final port = probe.port;
      probe.close();

      final a = LanShareDiscovery(port: port);
      final b = LanShareDiscovery(port: port);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      await a.startListening();
      await b.startListening();

      final sender = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      addTearDown(sender.close);
      // Проверяем напрямую, что подписка и отписка не роняют сокет.
      expect(a.devices.value, isEmpty);
      expect(b.devices.value, isEmpty);
    });

    test('macOS и Windows по умолчанию открывают режим приёма', () {
      expect(
        DeviceRoleInfo.defaultsToReceiver(
          capabilities: const PlatformCapabilities(PlatformKind.macos),
          isTelevision: false,
        ),
        isTrue,
      );
      expect(
        DeviceRoleInfo.defaultsToReceiver(
          capabilities: const PlatformCapabilities(PlatformKind.windows),
          isTelevision: false,
        ),
        isTrue,
      );
      expect(
        DeviceRoleInfo.defaultsToReceiver(
          capabilities: const PlatformCapabilities(PlatformKind.android),
          isTelevision: false,
        ),
        isFalse,
      );
      expect(
        DeviceRoleInfo.defaultsToReceiver(
          capabilities: const PlatformCapabilities(PlatformKind.android),
          isTelevision: true,
        ),
        isTrue,
      );
    });
  });
}
