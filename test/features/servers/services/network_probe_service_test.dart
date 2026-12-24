import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/servers/services/network_probe_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NetworkProbeService', () {
    test(
        'список wifi + none во время перехода считается Wi-Fi, а не потерей сети',
        () async {
      final service = NetworkProbeService(
        connectivityChecker: () async => const [
          ConnectivityResult.wifi,
          ConnectivityResult.none,
        ],
        interfacesProvider: () async => const [],
      );

      final snapshot = await service.probeCurrentNetwork();

      expect(snapshot.kind, NetworkKind.wifi);
      expect(snapshot.kind.isConnected, isTrue);
    });

    test('сеть отсутствует только когда других результатов нет', () async {
      final service = NetworkProbeService(
        connectivityChecker: () async => const [ConnectivityResult.none],
        interfacesProvider: () async => const [],
      );

      final snapshot = await service.probeCurrentNetwork();

      expect(snapshot.kind, NetworkKind.none);
    });

    test('captive portal проверяет точки параллельно, не складывая таймауты',
        () async {
      final stops = Stopwatch()..start();
      final service = NetworkProbeService(
        connectivityChecker: () async => const [ConnectivityResult.wifi],
        interfacesProvider: () async => const [],
        captiveUrlsProvider: () => const [
          'http://one.test/generate_204',
          'http://two.test/hotspot-detect.html',
          'http://three.test/success.txt',
        ],
        portalProbe: (url, timeout) async {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          return url.contains('three') ? 302 : null;
        },
      );

      final snapshot = await service.probeCurrentNetwork(checkCaptive: true);

      expect(snapshot.kind, NetworkKind.wifi);
      expect(snapshot.isCaptivePortal, isTrue);
      expect(stops.elapsedMilliseconds, lessThan(330));
    });
  });
}
