import 'dart:async';

import 'package:fetu/features/connection/controllers/protection_route_controller.dart';
import 'package:fetu/features/connection/services/exit_ip_probe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProtectionRouteController', () {
    test('успешная проверка сохраняет адрес для текущего соединения', () async {
      final gate = Completer<String?>();
      final controller = ProtectionRouteController(
        exitProbe: ExitIpProbe(traceFetcher: (_, __) => gate.future),
      );
      addTearDown(controller.dispose);

      final future = controller.checkExit('de|hysteria2');
      expect(controller.isCheckingFor('de|hysteria2'), isTrue);
      expect(controller.failedFor('de|hysteria2'), isFalse);
      expect(controller.exitFor('de|hysteria2'), isNull);

      gate.complete('ip=203.0.113.9\nloc=DE\n');
      await future;

      expect(controller.isCheckingFor('de|hysteria2'), isFalse);
      expect(controller.failedFor('de|hysteria2'), isFalse);
      final exit = controller.exitFor('de|hysteria2')!;
      expect(exit.ip, '203.0.113.9');
      expect(exit.countryCode, 'DE');
      expect(controller.checkedAtFor('de|hysteria2'), isNotNull);
      expect(controller.exitFor('nl|anytls'), isNull);
    });

    test('неудачная проверка помечает ошибку и не оставляет старый адрес',
        () async {
      final controller = ProtectionRouteController(
        exitProbe: ExitIpProbe(traceFetcher: (_, __) async => null),
      );
      addTearDown(controller.dispose);

      await controller.checkExit('de|hysteria2');

      expect(controller.isCheckingFor('de|hysteria2'), isFalse);
      expect(controller.failedFor('de|hysteria2'), isTrue);
      expect(controller.exitFor('de|hysteria2'), isNull);
      expect(controller.checkedAtFor('de|hysteria2'), isNotNull);
    });

    test('результат устаревшей проверки игнорируется', () async {
      final gates = [Completer<String?>(), Completer<String?>()];
      var calls = 0;
      final controller = ProtectionRouteController(
        exitProbe: ExitIpProbe(traceFetcher: (_, __) => gates[calls++].future),
      );
      addTearDown(controller.dispose);

      final first = controller.checkExit('de|hysteria2');
      final second = controller.checkExit('nl|anytls');

      gates[0].complete('ip=203.0.113.1\nloc=DE\n');
      await first;
      expect(controller.exitFor('de|hysteria2'), isNull);
      expect(controller.isCheckingFor('nl|anytls'), isTrue);

      gates[1].complete('ip=203.0.113.2\nloc=NL\n');
      await second;

      final exit = controller.exitFor('nl|anytls')!;
      expect(exit.ip, '203.0.113.2');
      expect(exit.countryCode, 'NL');
      expect(controller.exitFor('de|hysteria2'), isNull);
      expect(controller.failedFor('nl|anytls'), isFalse);
    });

    test('повторная проверка заменяет прежний результат', () async {
      final responses = [
        'ip=203.0.113.1\nloc=DE\n',
        'ip=203.0.113.2\nloc=DE\n',
      ];
      var calls = 0;
      final controller = ProtectionRouteController(
        exitProbe: ExitIpProbe(
          traceFetcher: (_, __) async => responses[calls++],
        ),
      );
      addTearDown(controller.dispose);

      await controller.checkExit('de|hysteria2');
      expect(controller.exitFor('de|hysteria2')?.ip, '203.0.113.1');

      await controller.checkExit('de|hysteria2');
      expect(controller.exitFor('de|hysteria2')?.ip, '203.0.113.2');
      expect(calls, 2);
    });
  });
}
