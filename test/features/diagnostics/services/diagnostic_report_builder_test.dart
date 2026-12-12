import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_metrics.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/models/tunnel_core.dart';
import 'package:fetu/features/connection/models/tunnel_core_choice.dart';
import 'package:fetu/features/connection/models/tunnel_core_journal_summary.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_formatter.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/settings/models/ui_experience_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/l10n/app_localizations_en.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Ключ карты переопределяет равенство, поэтому карта — не константа.
  final journal = TunnelCoreJournalSummary(
    counts: {
      const TunnelCoreChoice(
        TunnelCore.shoes,
        TunnelCoreChoiceReason.preferred,
      ): 3,
      const TunnelCoreChoice.fallback(
        TunnelCoreChoiceReason.realityCamouflage,
      ): 2,
      const TunnelCoreChoice(
        TunnelCore.singBox,
        TunnelCoreChoiceReason.platformDefault,
      ): 7,
    },
  );

  DiagnosticSnapshot snapshot({
    UiExperienceMode mode = UiExperienceMode.advanced,
    String? providerName = 'Test VPN Pro',
    int? subscriptionNodeCount = 3,
    ConnectionError? connectionError,
    NetworkKind? networkKind = NetworkKind.wifi,
    bool hasCaptivePortal = false,
    String tunnelMode = 'real',
    ConnectionState connectionState = ConnectionState.connected,
    TunnelCore? tunnelCore,
    TunnelCoreChoiceReason? tunnelCoreReason,
    TunnelCoreJournalSummary? coreJournal,
  }) =>
      DiagnosticSnapshot(
        uiMode: mode,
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
        tunnelCore: tunnelCore,
        tunnelCoreReason: tunnelCoreReason,
        coreJournal: coreJournal,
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
      // Ядро в снимок не передано — отчёт честно пишет «—», а не угадывает.
      expect(text, contains(ru.reportLineCore(ru.telemetryNoValue)));
      expect(text, isNot(contains('sing-box')));
      expect(
        text,
        contains(ru.reportLineError(ru.connectionErrorConnectFailed)),
      );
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

      expect(text, contains(en.reportLineCore(en.telemetryNoValue)));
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

  group('DiagnosticReportFormatter: ядро и журнал выбора', () {
    final ru = AppLocalizationsRu();

    test('отказ shoes объяснён одной причиной рядом с ядром', () {
      final text = formatted(
        ru,
        snapshot(
          tunnelCore: TunnelCore.singBox,
          tunnelCoreReason: TunnelCoreChoiceReason.unsupportedRouting,
        ),
      );

      expect(
        text,
        contains(
          ru.reportLineCore(
            ru.telemetryTunnelCoreValue(
              'sing-box',
              ru.coreReasonUnsupportedRouting,
            ),
          ),
        ),
      );
    });

    test('норма, ручной выбор и умолчание платформы идут без пояснений', () {
      const plain = [
        TunnelCoreChoiceReason.preferred,
        TunnelCoreChoiceReason.userChoice,
        TunnelCoreChoiceReason.platformDefault,
      ];
      for (final reason in plain) {
        final text = formatted(
          ru,
          snapshot(tunnelCore: TunnelCore.shoes, tunnelCoreReason: reason),
        );
        // Строка ядра в отчёте последняя: перевод строки после неё не нужен.
        expect(
          text.split('\n').last,
          ru.reportLineCore('shoes'),
          reason: '$reason',
        );
      }
    });

    test('сессия без известной причины показывает только ядро', () {
      final text = formatted(ru, snapshot(tunnelCore: TunnelCore.shoes));

      expect(text.split('\n').last, ru.reportLineCore('shoes'));
    });

    test('без сессии строка «Ядро» говорит, что это выбор на будущее', () {
      // Настройка «shoes» ещё не факт: при «умном» режиме подключение может
      // уйти на sing-box, и это станет видно только после подключения.
      for (final state in [
        ConnectionState.disconnected,
        ConnectionState.error,
      ]) {
        final text = formatted(
          ru,
          snapshot(
            connectionState: state,
            tunnelCore: TunnelCore.shoes,
          ),
        );

        expect(
          text.split('\n').last,
          ru.reportLineCore(ru.telemetryTunnelCoreNext('shoes')),
          reason: '$state',
        );
      }
    });

    test('сводка журнала складывает причины по ядрам без списка имён', () {
      // 7 + 2 подключений на sing-box и 3 на shoes: имена ядер в сводке
      // берутся из журнала, а не перечислены в коде.
      expect(
        DiagnosticReportFormatter.coreJournalLabel(
          snapshot(coreJournal: journal),
        ),
        'sing-box: 9 · shoes: 3',
      );
    });

    test('каждая причина отказа имеет своё пояснение', () {
      final explained = TunnelCoreChoiceReason.values
          .where((reason) => reason.isFallback)
          .map(
            (reason) => DiagnosticReportFormatter.coreReasonLabel(ru, reason),
          )
          .toSet();

      expect(explained, hasLength(6));
      expect(explained, isNot(contains(ru.telemetryNoValue)));
    });

    test('журнал выбора ядра идёт в отчёт по ядрам и причинам', () {
      final text = formatted(
        ru,
        snapshot(
          tunnelCore: TunnelCore.shoes,
          tunnelCoreReason: TunnelCoreChoiceReason.preferred,
          coreJournal: journal,
        ),
      );

      expect(
        text,
        contains(
          ru.reportLineCoreChoices(
            [
              ru.coreJournalEntry('sing-box', ru.coreReasonPlatformDefault, 7),
              ru.coreJournalEntry(
                'sing-box',
                ru.coreReasonRealityCamouflage,
                2,
              ),
              ru.coreJournalEntry('shoes', ru.coreReasonPreferred, 3),
            ].join('; '),
          ),
        ),
      );
    });

    test('без подключений строка журнала не печатается', () {
      final text = formatted(
        ru,
        snapshot(coreJournal: TunnelCoreJournalSummary.empty),
      );

      expect(text, isNot(contains(ru.telemetryCoreChoices)));
      expect(
        DiagnosticReportFormatter.coreJournalLine(
          ru,
          snapshot(coreJournal: null),
        ),
        isNull,
      );
    });

    test('тестовый туннель помечен как mock, а не названием ядра', () {
      final text = formatted(
        ru,
        snapshot(tunnelMode: 'mock', tunnelCore: TunnelCore.shoes),
      );

      expect(text, contains(ru.reportLineCore(ru.tunnelModeMock)));
      expect(text, isNot(contains('shoes')));
    });
  });
}
