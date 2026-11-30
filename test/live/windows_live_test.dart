@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fetu/core/platform/windows/windows_vpn_channel.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/subscription/services/uri_subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Живая проверка Windows-адаптера на реальном `sing-box.exe` и Wintun.
///
/// Запуск (из консоли администратора):
/// `FETU_LIVE_SUB_URL=<url> FETU_SINGBOX_PATH=<sing-box.exe> FETU_LIVE_OUT=<файл>
/// flutter test test/live/windows_live_test.dart`.
/// Без переменных тест пропускается. Секреты и адреса в отчёт не пишутся.
void main() {
  final subUrl = Platform.environment['FETU_LIVE_SUB_URL'];
  final outPath = Platform.environment['FETU_LIVE_OUT'];
  final enabled = Platform.isWindows && subUrl != null && outPath != null;

  test(
    'Windows: подключение, смена узла без disconnected, отключение',
    () async {
      final report = <String, Object?>{};
      void save() => File(outPath!).writeAsStringSync(
            const JsonEncoder.withIndent('  ').convert(report),
          );

      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
          // Без keep-alive: старое соединение, открытое до туннеля, исказило бы замер.
          persistentConnection: false,
          headers: {'Connection': 'close'},
        ),
      );
      Future<String> externalIp() async =>
          ((await dio.get<String>('https://api.ipify.org')).data ?? '').trim();

      final raw = (await dio.get<String>(subUrl!)).data!;
      final subscription = UriSubscriptionParser.tryParse(raw)!;
      final nodes = subscription.nodes.map((n) => n.toServerNode()).toList();
      report['nodes'] = nodes.length;

      final directIp = await externalIp();
      final channel = WindowsVpnChannel();
      final statuses = <String>[];
      channel.statusStream.listen((s) => statuses.add(s.name));
      addTearDown(channel.dispose);

      try {
        await channel.connect(SingBoxConfigGenerator.generate(nodes[0]));
        report['connected'] = true;
        final tunnelIp = await externalIp();
        report['ipChanged'] = tunnelIp != directIp;

        final adapter = await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          '(Get-NetAdapter -Name FetuVPN -ErrorAction SilentlyContinue).Status',
        ]);
        report['adapterStatus'] = (adapter.stdout as String).trim();

        await Future<void>.delayed(const Duration(seconds: 3));
        final metrics = await channel.getMetrics();
        report['metricsBytes'] =
            (metrics?.downloadBytes ?? 0) + (metrics?.uploadBytes ?? 0);

        statuses.clear();
        await channel.reloadConfig(SingBoxConfigGenerator.generate(nodes[1]));
        report['reloadStatuses'] = List<String>.of(statuses);
        report['ipAfterReloadChanged'] = (await externalIp()) != directIp;
      } finally {
        await channel.disconnect();
        report['finalStatus'] = (await channel.getStatus()).name;
        report['ipRestored'] = (await externalIp()) == directIp;
        final gone = await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          '[bool](Get-NetAdapter -Name FetuVPN -ErrorAction SilentlyContinue)',
        ]);
        report['adapterRemoved'] = (gone.stdout as String).trim() == 'False';
        save();
      }

      expect(report['ipChanged'], isTrue);
      expect(report['ipAfterReloadChanged'], isTrue);
      expect(report['ipRestored'], isTrue);
      expect(report['adapterRemoved'], isTrue);
    },
    skip: enabled ? false : 'нужны FETU_LIVE_SUB_URL и FETU_LIVE_OUT (Windows)',
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
