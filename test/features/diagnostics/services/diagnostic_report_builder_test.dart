import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_metrics.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_formatter.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/l10n/app_localizations_en.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DiagnosticSnapshot snapshot({
    String? providerName = 'Test VPN Pro',
    int? subscriptionNodeCount = 3,
    ConnectionError? connectionError,
    NetworkKind? networkKind = NetworkKind.wifi,
    bool hasCaptivePortal = false,
    String tunnelMode = 'real',
    ConnectionState connectionState = ConnectionState.connected,
    List<String> startupWarnings = const <String>[],
  }) =>
      DiagnosticSnapshot(
        tunnelMode: tunnelMode,
        connectionState: connectionState,
        platformLabel: 'Windows',
        protocol: ProtocolType.hysteria2,
        connectionError: connectionError,
        metrics: const ConnectionMetrics(
          downloadSpeed: 1024 * 1024,
          uploadSpeed: 4096,
          totalDownloaded: 10 * 1024 * 1024,
          totalUploaded: 1024,
          connectionDuration: 75,
          latency: 42,
        ),
        routingMode: RoutingMode.smart,
        activeSplitRules: 10,
        totalSplitRules: 12,
        networkKind: networkKind,
        hasCaptivePortal: hasCaptivePortal,
        providerName: providerName,
        subscriptionExpiresAt: DateTime.utc(2030, 1, 1),
        subscriptionNodeCount: subscriptionNodeCount,
        startupWarnings: startupWarnings,
      );

  String formatted(AppLocalizationsRu l10n, DiagnosticSnapshot snapshot) =>
      DiagnosticReportFormatter.format(
        l10n,
        DiagnosticReportBuilder(snapshotProvider: () => snapshot).build(),
      );

  group('DiagnosticReportBuilder', () {
    test('собирает отчёт из провайдера снимка', () {
      var calls = 0;
      final builder = DiagnosticReportBuilder(
        snapshotProvider: () {
          calls++;
          return snapshot();
        },
        appVersion: '9.9.9-test',
      );

      final report = builder.build(realDelayMs: 123);

      expect(calls, 1);
      expect(report.appVersion, '9.9.9-test');
      expect(report.realDelayMs, 123);
      expect(report.snapshot.connectionState, ConnectionState.connected);
      expect(report.snapshot.protocol, ProtocolType.hysteria2);
      expect(report.hasMetrics, isTrue);
      expect(report.generatedAt, isNotNull);
    });

    test('без измерения Real-Delay поле остаётся null', () {
      final builder = DiagnosticReportBuilder(snapshotProvider: snapshot);

      expect(builder.build().realDelayMs, isNull);
    });
  });

  group('DiagnosticReportFormatter (санитизация, правило 16)', () {
    test('в отчёте нет адресов серверов, URL и внутренних developer_meta', () {
      final report = DiagnosticReportBuilder(snapshotProvider: snapshot)
          .build(realDelayMs: 55);
      final text =
          DiagnosticReportFormatter.format(AppLocalizationsRu(), report);

      expect(text.contains('http://'), isFalse);
      expect(text.contains('https://'), isFalse);
      expect(text.contains('developer_meta'), isFalse);
      expect(text.contains('backend_node'), isFalse);
      expect(text.contains('реальный'), isFalse);
    });

    test(
        'ключевые строки отчёта для поддержки: платформа, сеть, подписка, ядро',
        () {
      final ru = AppLocalizationsRu();
      final text = DiagnosticReportFormatter.format(
        ru,
        DiagnosticReportBuilder(
          snapshotProvider: () => snapshot(
            providerName: 'https://private.example/sub/fake-token',
            connectionError: ConnectionError.connectFailed,
            hasCaptivePortal: true,
          ),
        ).build(realDelayMs: 55),
      );

      expect(text, contains(ru.reportLinePlatform('Windows')));
      expect(
        text,
        contains(
          ru.reportLineNetwork(
            ru.telemetryNetworkCaptive(ru.networkKindWifi),
          ),
        ),
      );
      expect(text, contains(ru.reportLineSubscriptionNodesOnly(3)));
      expect(text, isNot(contains('private.example')));
      expect(text, isNot(contains('2030-01-01')));
      expect(text, contains(ru.reportLineRealDelay(55)));
      expect(text, contains(ru.reportLineCore('sing-box')));
      expect(
        text,
        contains(ru.reportLineError(ru.connectionErrorConnectFailed)),
      );
    });

    test('coreLogLines и startupWarnings санитизируются на выходе', () {
      final ru = AppLocalizationsRu();
      final report = DiagnosticReportBuilder(
        snapshotProvider: () => snapshot(
          startupWarnings: const [
            'settingsController',
            'https://user:pass@private.example/sub?token=secret-token',
          ],
        ),
      ).build();
      final text = DiagnosticReportFormatter.format(
        ru,
        report,
        coreLogLines: const [
          '[native] error https://sub.example/link?token=abc123 203.0.113.9',
          'password=supersecret',
        ],
      );

      expect(text, contains('settingsController'));
      expect(text, isNot(contains('private.example')));
      expect(text, isNot(contains('secret-token')));
      expect(text, isNot(contains('sub.example')));
      expect(text, isNot(contains('abc123')));
      expect(text, isNot(contains('203.0.113.9')));
      expect(text, isNot(contains('supersecret')));
      expect(text, contains('[native]'));
    });

    test('без подписки — строка «не добавлена»', () {
      final ru = AppLocalizationsRu();
      final text = DiagnosticReportFormatter.format(
        ru,
        DiagnosticReportBuilder(
          snapshotProvider: () =>
              snapshot(providerName: null, subscriptionNodeCount: null),
        ).build(),
      );

      expect(text, contains(ru.reportLineNoSubscription));
    });

    test('безымянная подписка форматируется без висящей запятой', () {
      final ru = AppLocalizationsRu();
      final text = DiagnosticReportFormatter.format(
        ru,
        DiagnosticReportBuilder(
          snapshotProvider: () => snapshot(providerName: ''),
        ).build(),
      );

      expect(text, contains(ru.reportLineSubscriptionNodesOnly(3)));
      expect(text, isNot(contains(', серверов:')));
    });

    test('EN-формат локализован и содержит корректное склонение', () {
      final en = AppLocalizationsEn();
      final report =
          DiagnosticReportBuilder(snapshotProvider: snapshot).build();
      final text = DiagnosticReportFormatter.format(en, report);

      expect(text, contains(en.reportLineCore('sing-box')));
      expect(text, contains(en.reportLineSubscriptionNodesOnly(3)));
      expect(
        DiagnosticReportFormatter.subscriptionLabel(en, report.snapshot),
        'Test VPN Pro · 3 servers',
      );
      expect(
        DiagnosticReportFormatter.subscriptionLabel(
          AppLocalizationsRu(),
          report.snapshot,
        ),
        'Test VPN Pro · 3 сервера',
      );
    });
  });

  group('DiagnosticReportFormatter: единое ядро', () {
    final ru = AppLocalizationsRu();

    test('тестовый туннель помечен как mock, а не названием ядра', () {
      final text = formatted(ru, snapshot(tunnelMode: 'mock'));

      expect(text, contains(ru.reportLineCore(ru.tunnelModeMock)));
      expect(text, isNot(contains('sing-box')));
    });
  });
}
