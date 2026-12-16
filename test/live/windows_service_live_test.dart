import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fetu/core/platform/service/service_vpn_channel.dart';
import 'package:fetu/core/platform/windows/windows_core_locator.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/subscription/services/uri_subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Живая проверка: приложение БЕЗ прав администратора управляет туннелем
/// через установленную службу `FetuVpnService`.
/// Переменные: `FETU_LIVE_SUB_URL`, `FETU_LIVE_OUT`.
void main() {
  final env = Platform.environment;
  final subUrl = env['FETU_LIVE_SUB_URL'];
  final outPath = env['FETU_LIVE_OUT'];
  final enabled = Platform.isWindows && subUrl != null && outPath != null;

  test(
    'служба: подключение, замена узла и отключение без прав администратора',
    () async {
      final report = <String, Object?>{'elevated': isWindowsElevated()};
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
      final nodes = UriSubscriptionParser.tryParse(
        (await dio.get<String>(subUrl!)).data!,
      )!
          .nodes
          .map((n) => n.toServerNode())
          .toList();

      final channel = ServiceVpnChannel();
      final statuses = <String>[];
      channel.statusStream.listen((s) => statuses.add(s.name));
      try {
        report['serviceAvailable'] = await channel.isVpnAvailable();
        await channel.connect(SingBoxConfigGenerator.generate(nodes[0]));
        report['connected'] = true;
        report['ipChanged'] = (await externalIp()) != directIp;

        await Future<void>.delayed(const Duration(seconds: 3));
        final metrics = await channel.getMetrics();
        report['metricsBytes'] =
            (metrics?.downloadBytes ?? 0) + (metrics?.uploadBytes ?? 0);

        statuses.clear();
        await channel.reloadConfig(SingBoxConfigGenerator.generate(nodes[1]));
        await Future<void>.delayed(const Duration(milliseconds: 100));
        report['reloadStatuses'] = List<String>.of(statuses);
        report['ipAfterReloadChanged'] = (await externalIp()) != directIp;

        // Чужой клиент без токена не должен управлять службой.
        final raw = File(
          '${Platform.environment['ProgramData']}\\FetuVpnService\\service.json',
        ).readAsStringSync();
        final port = (jsonDecode(raw) as Map<String, dynamic>)['port'];
        final anonymous = await Dio().get<String>(
          'http://127.0.0.1:$port/v1/state',
          options: Options(validateStatus: (_) => true),
        );
        report['anonymousStatus'] = anonymous.statusCode;
      } finally {
        await channel.disconnect();
        await Future<void>.delayed(const Duration(seconds: 1));
        report['ipRestored'] = (await externalIp()) == directIp;
        final adapter = await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          '[bool](Get-NetAdapter -Name FetuVPN -ErrorAction SilentlyContinue)',
        ]);
        report['adapterRemoved'] = (adapter.stdout as String).trim() == 'False';
        channel.dispose();
        File(outPath!).writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(report),
        );
      }

      expect(report['elevated'], isFalse);
      expect(report['ipChanged'], isTrue);
      expect(report['ipAfterReloadChanged'], isTrue);
      expect(report['anonymousStatus'], 401);
      expect(report['ipRestored'], isTrue);
      expect(report['adapterRemoved'], isTrue);
    },
    skip: enabled ? false : 'нужны FETU_LIVE_SUB_URL и FETU_LIVE_OUT (Windows)',
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
