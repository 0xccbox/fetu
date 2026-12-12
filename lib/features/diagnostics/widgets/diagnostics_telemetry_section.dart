import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../connection/models/connection_metrics.dart';
import '../../connection/models/connection_state.dart' as vpn;
import '../../settings/services/ux_terminology_translator.dart';
import '../../split_tunnel/widgets/rule_l10n.dart';
import '../controllers/diagnostics_controller.dart';
import '../services/diagnostic_report_formatter.dart';
import 'diagnostics_card.dart';
import 'telemetry_tile.dart';

/// Секция состояния туннеля и сетевого окружения в диагностике.
class DiagnosticsTelemetrySection extends StatelessWidget {
  /// Создаёт секцию состояния туннеля.
  const DiagnosticsTelemetrySection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final controller = context.watch<DiagnosticsController>();
    final report = controller.report;
    if (report == null) return const SizedBox.shrink();

    final snapshot = report.snapshot;
    final metrics = snapshot.metrics;
    final errorColor = theme.brightness == Brightness.dark
        ? AppColors.statusError
        : AppColors.lightErrorText;
    final divider = Divider(
      height: 1,
      indent: 16,
      endIndent: 16,
      color: theme.dividerColor.withOpacity(0.3),
    );

    final protocolLabel = snapshot.protocol == null
        ? l10n.telemetryNoValue
        : UxTerminologyTranslator.protocolLabel(
            l10n,
            snapshot.uiMode,
            snapshot.protocol!,
          );
    final networkText = DiagnosticReportFormatter.networkLabel(l10n, snapshot);

    final rows = <Widget>[
      TelemetryTile(
        label: l10n.telemetryState,
        value: UxTerminologyTranslator.connectionStateLabel(
          l10n,
          snapshot.connectionState,
        ),
        valueColor: _stateColor(theme, snapshot.connectionState, errorColor),
      ),
      if (snapshot.connectionError != null)
        TelemetryTile(
          label: l10n.telemetryLastError,
          value: UxTerminologyTranslator.connectionErrorLabel(
            l10n,
            snapshot.connectionError!,
          ),
          valueColor: errorColor,
        ),
      TelemetryTile(
        label: l10n.telemetryProtocol,
        value: protocolLabel,
      ),
      TelemetryTile(
        label: l10n.telemetryTunnelMode,
        value: DiagnosticReportFormatter.coreLabel(l10n, snapshot),
      ),
      if (DiagnosticReportFormatter.coreJournalLabel(snapshot)
          case final coreChoices?)
        TelemetryTile(
          label: l10n.telemetryCoreChoices,
          value: coreChoices,
        ),
      if (metrics != null) ...[
        TelemetryTile(
          label: l10n.telemetryLatency,
          value: metrics.latency == null
              ? l10n.telemetryNoValue
              : l10n.telemetryLatencyValue(metrics.latency!),
        ),
        TelemetryTile(
          label: l10n.telemetryDownload,
          value: ConnectionMetrics.formatSpeed(metrics.downloadSpeed),
        ),
        TelemetryTile(
          label: l10n.telemetryUpload,
          value: ConnectionMetrics.formatSpeed(metrics.uploadSpeed),
        ),
        TelemetryTile(
          label: l10n.telemetryDuration,
          value: ConnectionMetrics.formatDuration(metrics.connectionDuration),
        ),
      ],
      if (snapshot.routingMode != null)
        TelemetryTile(
          label: l10n.telemetryRoutingMode,
          value: snapshot.routingMode!.shortLabel(l10n),
        ),
      TelemetryTile(
        label: l10n.telemetrySplitRules,
        value: l10n.telemetrySplitRulesValue(
          snapshot.activeSplitRules,
          snapshot.totalSplitRules,
        ),
      ),
      if (networkText != null)
        TelemetryTile(
          label: l10n.telemetryNetwork,
          value: networkText,
          valueColor:
              snapshot.hasCaptivePortal ? AppColors.statusWarning : null,
        ),
      TelemetryTile(
        label: l10n.telemetrySubscription,
        value: DiagnosticReportFormatter.subscriptionLabel(l10n, snapshot),
      ),
      if (snapshot.platformLabel != null)
        TelemetryTile(
          label: l10n.telemetryPlatform,
          value: snapshot.platformLabel!,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DiagnosticsSectionHeader(l10n.telemetrySection),
        DiagnosticsCard(
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) divider,
                rows[i],
              ],
            ],
          ),
        ),
      ],
    );
  }

  static Color? _stateColor(
    ThemeData theme,
    vpn.ConnectionState state,
    Color errorColor,
  ) {
    return switch (state) {
      vpn.ConnectionState.connected ||
      vpn.ConnectionState.connecting =>
        AppColors.brandFor(theme.brightness),
      vpn.ConnectionState.error => errorColor,
      vpn.ConnectionState.disconnected ||
      vpn.ConnectionState.disconnecting =>
        null,
    };
  }
}
