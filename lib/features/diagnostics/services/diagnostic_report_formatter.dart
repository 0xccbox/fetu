/// Форматирование диагностического отчёта в текст для техподдержки.
///
/// Правило 16: в текст НЕ попадают адреса серверов, внутренние узлы
/// бэкенда, URL и credentials.
library;

import 'package:fetu/l10n/app_localizations.dart';

import '../../connection/models/connection_metrics.dart';
import '../../connection/models/connection_state.dart';
import '../../servers/models/network_kind.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../../split_tunnel/widgets/rule_l10n.dart';
import '../models/diagnostic_report.dart';

/// Форматирует [DiagnosticReport] в многострочный текст для поддержки.
abstract final class DiagnosticReportFormatter {
  /// Собирает обезличенный текст отчёта на языке [l10n].
  static String format(
    AppLocalizations l10n,
    DiagnosticReport report, {
    List<String> coreLogLines = const <String>[],
  }) {
    final snapshot = report.snapshot;
    final routingLine = snapshot.routingMode == null
        ? l10n.reportLineRules(
            snapshot.activeSplitRules,
            snapshot.totalSplitRules,
          )
        : l10n.reportLineRoutingMode(
            snapshot.routingMode!.shortLabel(l10n),
            snapshot.activeSplitRules,
            snapshot.totalSplitRules,
          );
    final network = networkLabel(l10n, snapshot);

    final lines = <String>[
      l10n.reportLineGenerated(_formatDateTime(report.generatedAt)),
      l10n.reportLineApp(
        report.appVersion,
        switch (snapshot.uiMode) {
          UiExperienceMode.simple => l10n.uiModeSimpleLabel,
          UiExperienceMode.advanced => l10n.uiModeAdvancedLabel,
        },
      ),
      if (snapshot.platformLabel != null)
        l10n.reportLinePlatform(snapshot.platformLabel!),
      _tunnelLine(l10n, snapshot),
      if (snapshot.connectionError != null)
        l10n.reportLineError(
          UxTerminologyTranslator.connectionErrorLabel(
            l10n,
            snapshot.connectionError!,
          ),
        ),
      if (report.hasMetrics) _metricsLine(l10n, snapshot.metrics!),
      report.realDelayMs != null
          ? l10n.reportLineRealDelay(report.realDelayMs!)
          : l10n.reportLineRealDelayMissing,
      if (network != null) l10n.reportLineNetwork(network),
      routingLine,
      _subscriptionLine(l10n, snapshot),
      l10n.reportLineCore(
        snapshot.tunnelMode == 'real'
            ? l10n.tunnelModeReal
            : l10n.tunnelModeMock,
      ),
      if (snapshot.startupWarnings.isNotEmpty)
        l10n.reportLineStartupWarnings(snapshot.startupWarnings.join(', ')),
      if (coreLogLines.isNotEmpty) ...[
        '',
        l10n.reportSectionCoreLogs,
        ...coreLogLines,
      ],
    ];

    return lines.join('\n');
  }

  /// Человекочитаемое описание подписки для UI телеметрии.
  static String subscriptionLabel(
    AppLocalizations l10n,
    DiagnosticSnapshot s,
  ) {
    final name = s.providerName?.trim();
    final count = s.subscriptionNodeCount;
    if ((name == null || name.isEmpty) && count == null) {
      return l10n.telemetryNoValue;
    }
    if (name == null || name.isEmpty) {
      return l10n.telemetrySubscriptionNodesOnly(count ?? 0);
    }
    return l10n.telemetrySubscriptionValue(name, count ?? 0);
  }

  /// Обезличенное описание текущей сети (без IP и SSID) или null.
  static String? networkLabel(
    AppLocalizations l10n,
    DiagnosticSnapshot s,
  ) {
    final kind = s.networkKind;
    if (kind == null) return null;
    final base = switch (kind) {
      NetworkKind.wifi => l10n.networkKindWifi,
      NetworkKind.cellular => l10n.networkKindCellular,
      NetworkKind.ethernet => l10n.networkKindEthernet,
      NetworkKind.other => l10n.networkKindOther,
      NetworkKind.none => l10n.networkKindNone,
    };
    return s.hasCaptivePortal ? l10n.telemetryNetworkCaptive(base) : base;
  }

  static String _tunnelLine(AppLocalizations l10n, DiagnosticSnapshot s) {
    final state = _connectionStateLabel(l10n, s.connectionState);
    final protocol = s.protocol;
    if (protocol == null) return l10n.reportLineTunnelNoProtocol(state);
    return l10n.reportLineTunnel(state, protocol.displayName);
  }

  static String _connectionStateLabel(
    AppLocalizations l10n,
    ConnectionState state,
  ) =>
      switch (state) {
        ConnectionState.disconnected => l10n.statusDisconnected,
        ConnectionState.connecting => l10n.statusConnecting,
        ConnectionState.connected => l10n.statusConnected,
        ConnectionState.disconnecting => l10n.statusDisconnecting,
        ConnectionState.error => l10n.statusError,
      };

  static String _metricsLine(
    AppLocalizations l10n,
    ConnectionMetrics metrics,
  ) =>
      l10n.reportLineMetrics(
        ConnectionMetrics.formatSpeed(metrics.downloadSpeed),
        ConnectionMetrics.formatSpeed(metrics.uploadSpeed),
        metrics.latency?.toString() ?? l10n.telemetryNoValue,
      );

  static String _subscriptionLine(
    AppLocalizations l10n,
    DiagnosticSnapshot s,
  ) {
    final provider = s.providerName?.trim();
    if (provider == null) return l10n.reportLineNoSubscription;

    final nodes = s.subscriptionNodeCount ?? 0;
    final expires = s.subscriptionExpiresAt;
    final header = provider.isEmpty
        ? l10n.reportLineSubscriptionNodesOnly(nodes)
        : l10n.reportLineSubscription(provider, nodes);
    return [
      header,
      if (expires != null)
        l10n.reportLineSubscriptionExpires(_formatDateTime(expires)),
    ].join('\n');
  }

  static String _formatDateTime(DateTime dateTime) {
    // ISO-формат без локали: в отчёте важна однозначность для поддержки.
    return dateTime.toLocal().toIso8601String();
  }
}
