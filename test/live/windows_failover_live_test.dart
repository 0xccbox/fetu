@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fetu/core/platform/windows/windows_vpn_channel.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:fetu/features/subscription/services/uri_subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Живая проверка failover UDP → TCP на Windows.
///
/// Узел Hysteria 2 портится (неверный пароль), рядом лежит рабочий VLESS
/// Reality. Приложение должно само перейти на Reality, и трафик должен пойти.
/// Переменные: `FETU_LIVE_SUB_URL` (подписка с HY2), `FETU_LIVE_VLESS_URL`
/// (ссылка vless://…), `FETU_LIVE_OUT` (файл отчёта), `FETU_SINGBOX_PATH`.
/// Нужны права администратора. Секреты в отчёт не пишутся.
void main() {
  final env = Platform.environment;
  final subUrl = env['FETU_LIVE_SUB_URL'];
  final vlessUrl = env['FETU_LIVE_VLESS_URL'];
  final outPath = env['FETU_LIVE_OUT'];
  final enabled = Platform.isWindows &&
      subUrl != null &&
      vlessUrl != null &&
      outPath != null;

  test(
    'Windows: Hysteria 2 не работает → failover на Reality',
    () async {
      final report = <String, Object?>{};
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
          persistentConnection: false,
          headers: {'Connection': 'close'},
        ),
      );
      Future<String?> externalIp() async {
        try {
          return ((await dio.get<String>('https://api.ipify.org')).data ?? '')
              .trim();
        } on DioException {
          return null;
        }
      }

      final directIp = await externalIp();
      final raw = (await dio.get<String>(subUrl!)).data!;
      final hy2 =
          UriSubscriptionParser.tryParse(raw)!.nodes.first.toServerNode();
      final brokenHy2 = hy2.copyWith(
        config: {...hy2.config, 'password': 'wrong-password'},
      );
      final reality =
          UriSubscriptionParser.tryParse(vlessUrl!)!.nodes.first.toServerNode();
      report['protocols'] = [brokenHy2.protocol.name, reality.protocol.name];

      final channel = WindowsVpnChannel();
      final service = VpnConnectionService(channel: channel);
      final failover = FailoverOrchestrator(
        healthMonitor: ProtocolHealthMonitor(
          checkInterval: const Duration(seconds: 3),
        ),
      )..bindSwitchHandler(service.switchProtocol);
      final events = <String>[];
      failover.failoverEvents.listen(
        (e) => events.add('${e.fromProtocol.name}->${e.toProtocol.name}'),
      );
      final candidates = [brokenHy2, reality];

      try {
        await service.connect(brokenHy2, fallbackNodes: candidates);
        // Статус «connected» приходит из канала отдельным событием.
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(service.currentState, ConnectionState.connected);
        report['connectedOnFirstProtocol'] = service.currentNode?.protocol.name;
        await failover.start(
          brokenHy2,
          brokenHy2.protocol,
          availableProtocols: service.availableProtocols,
          canaryTcpPort: service.canaryTcpPort,
        );

        final deadline = DateTime.now().add(const Duration(seconds: 90));
        while (DateTime.now().isBefore(deadline) &&
            service.currentNode?.protocol == brokenHy2.protocol) {
          await Future<void>.delayed(const Duration(seconds: 1));
        }
        report['protocolAfter'] = service.currentNode?.protocol.name;
        report['events'] = events;

        await Future<void>.delayed(const Duration(seconds: 4));
        final tunnelIp = await externalIp();
        report['trafficWorksAfterFailover'] = tunnelIp != null;
        report['ipChanged'] = tunnelIp != null && tunnelIp != directIp;
      } finally {
        await failover.stop();
        await service.disconnect();
        await Future<void>.delayed(const Duration(seconds: 1));
        report['ipRestored'] = (await externalIp()) == directIp;
        failover.dispose();
        service.dispose();
        File(outPath!).writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(report),
        );
      }

      expect(report['protocolAfter'], reality.protocol.name);
      expect(report['ipChanged'], isTrue);
      expect(report['ipRestored'], isTrue);
    },
    skip: enabled
        ? false
        : 'нужны FETU_LIVE_SUB_URL, FETU_LIVE_VLESS_URL, FETU_LIVE_OUT (Windows)',
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
