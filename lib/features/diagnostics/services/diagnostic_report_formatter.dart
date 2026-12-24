/// Форматирование диагностического отчёта в текст для техподдержки.
///
/// Правило 16: в текст НЕ попадают адреса серверов, внутренние узлы
/// бэкенда, URL и credentials.
library;

import '../../../core/constants/protocol_constants.dart';
import '../../../core/diagnostics/core_event_log.dart';
import '../../../l10n/app_localizations.dart';
import '../../connection/models/connection_metrics.dart';
import '../../connection/models/connection_state.dart';
import '../../servers/models/network_kind.dart';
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
    final platform = snapshot.platformLabel;
    final warnings = [
      for (final warning in snapshot.startupWarnings)
        CoreLogSanitizer.sanitize(warning),
    ].where((warning) => warning.isNotEmpty);
    final sanitizedLogs = [
      for (final line in coreLogLines) CoreLogSanitizer.sanitize(line),
    ].where((line) => line.isNotEmpty);

    final lines = <String>[
      l10n.reportLineGenerated(_formatDateTime(report.generatedAt)),
      l10n.reportLineApp(report.appVersion),
      if (platform != null)
        l10n.reportLinePlatform(CoreLogSanitizer.sanitize(platform)),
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
      l10n.reportLineCore(coreLabel(l10n, snapshot)),
      if (warnings.isNotEmpty)
        l10n.reportLineStartupWarnings(warnings.join(', ')),
      if (sanitizedLogs.isNotEmpty) ...[
        '',
        l10n.reportSectionCoreLogs,
        ...sanitizedLogs,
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

  /// Ядро для строки «Ядро».
  static String coreLabel(AppLocalizations l10n, DiagnosticSnapshot s) {
    if (s.tunnelMode != 'real') return l10n.tunnelModeMock;
    return ProtocolConstants.singBoxDisplayName;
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
    final nodes = s.subscriptionNodeCount;
    return nodes == null
        ? l10n.reportLineNoSubscription
        : l10n.reportLineSubscriptionNodesOnly(nodes);
  }

  static String _formatDateTime(DateTime dateTime) {
    // ISO-формат без локали: в отчёте важна однозначность для поддержки.
    return dateTime.toLocal().toIso8601String();
  }
}
