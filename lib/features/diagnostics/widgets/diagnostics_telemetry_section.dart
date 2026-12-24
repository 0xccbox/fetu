import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../connection/models/connection_metrics.dart';
import '../../connection/models/connection_state.dart' as vpn;
import '../../settings/services/ux_terminology_translator.dart';
import '../../split_tunnel/widgets/rule_l10n.dart';
import '../controllers/diagnostics_controller.dart';
import '../services/diagnostic_report_formatter.dart';
import 'diagnostics_section.dart';
import 'telemetry_tile.dart';

/// Состояние туннеля: сначала главное (статус, протокол, живые метрики),
/// технические параметры — по кнопке «Все параметры».
class DiagnosticsTelemetrySection extends StatelessWidget {
  /// Создаёт секцию состояния туннеля.
  const DiagnosticsTelemetrySection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final palette = context.palette;
    final controller = context.watch<DiagnosticsController>();
    final report = controller.report;
    if (report == null) return const SizedBox.shrink();

    final snapshot = report.snapshot;
    final metrics = snapshot.metrics;
    final brand = AppColors.brandFor(theme.brightness);
    final errorColor = AppColors.errorFor(theme.brightness);

    final (Color accent, Color statusTextColor) =
        switch (snapshot.connectionState) {
      vpn.ConnectionState.connected || vpn.ConnectionState.connecting => (
          brand,
          brand
        ),
      vpn.ConnectionState.error => (errorColor, errorColor),
      vpn.ConnectionState.disconnected || vpn.ConnectionState.disconnecting => (
          theme.colorScheme.onSurfaceVariant,
          palette.textPrimary
        ),
    };

    final statusLabel = UxTerminologyTranslator.connectionStateLabel(
      l10n,
      snapshot.connectionState,
    );
    final protocolLabel = snapshot.protocol == null
        ? l10n.telemetryNoValue
        : UxTerminologyTranslator.protocolLabelWithTech(
            l10n,
            snapshot.protocol!,
          );
    final networkText = DiagnosticReportFormatter.networkLabel(l10n, snapshot);
    final divider = Divider(
      height: 1,
      indent: 14,
      endIndent: 14,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
    );

    final detailRows = <Widget>[
      TelemetryTile(
        label: l10n.telemetryTunnelMode,
        value: DiagnosticReportFormatter.coreLabel(l10n, snapshot),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
      if (snapshot.platformLabel != null)
        TelemetryTile(
          label: l10n.telemetryPlatform,
          value: snapshot.platformLabel!,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
      if (snapshot.routingMode != null)
        TelemetryTile(
          label: l10n.telemetryRoutingMode,
          value: snapshot.routingMode!.shortLabel(l10n),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
      TelemetryTile(
        label: l10n.telemetrySplitRules,
        value: l10n.telemetrySplitRulesValue(
          snapshot.activeSplitRules,
          snapshot.totalSplitRules,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
      if (networkText != null)
        TelemetryTile(
          label: l10n.telemetryNetwork,
          value: networkText,
          valueColor: snapshot.hasCaptivePortal
              ? AppColors.warningFor(theme.brightness)
              : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
      TelemetryTile(
        label: l10n.telemetrySubscription,
        value: DiagnosticReportFormatter.subscriptionLabel(l10n, snapshot),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
      if (snapshot.connectionError != null)
        TelemetryTile(
          label: l10n.telemetryLastError,
          value: UxTerminologyTranslator.connectionErrorLabel(
            l10n,
            snapshot.connectionError!,
          ),
          valueColor: errorColor,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DiagnosticsSectionHeader(l10n.telemetrySection),
        DiagnosticsWell(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        _stateIcon(snapshot.connectionState),
                        color: accent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            statusLabel,
                            style: AppTypography.labelLarge.copyWith(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: statusTextColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            protocolLabel,
                            style: AppTypography.bodySmall.copyWith(
                              color: palette.textSecondary,
                            ),
                          ),
                          if (snapshot.connectionError != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              UxTerminologyTranslator.connectionErrorLabel(
                                l10n,
                                snapshot.connectionError!,
                              ),
                              style: AppTypography.caption.copyWith(
                                color: errorColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (metrics != null) ...[
                divider,
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: _MetricsGrid(metrics: metrics),
                ),
              ],
              divider,
              DiagnosticsDisclosure(
                label: l10n.telemetryDetailsShow,
                expandedLabel: l10n.telemetryDetailsHide,
                horizontalPadding: 16,
                child: Column(
                  children: [
                    divider,
                    for (var i = 0; i < detailRows.length; i++) ...[
                      if (i > 0) divider,
                      detailRows[i],
                    ],
                    const SizedBox(height: 2),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static IconData _stateIcon(vpn.ConnectionState state) => switch (state) {
        vpn.ConnectionState.connected => Icons.verified_user_rounded,
        vpn.ConnectionState.connecting => Icons.sync_rounded,
        vpn.ConnectionState.error => Icons.gpp_bad_rounded,
        vpn.ConnectionState.disconnected ||
        vpn.ConnectionState.disconnecting =>
          Icons.shield_outlined,
      };
}

class _MetricsGrid extends StatelessWidget {
  const _MetricsGrid({required this.metrics});

  final ConnectionMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final items = <_MetricData>[
      _MetricData(
        icon: Icons.arrow_downward_rounded,
        label: l10n.telemetryDownload,
        value: ConnectionMetrics.formatSpeed(metrics.downloadSpeed),
      ),
      _MetricData(
        icon: Icons.arrow_upward_rounded,
        label: l10n.telemetryUpload,
        value: ConnectionMetrics.formatSpeed(metrics.uploadSpeed),
      ),
      _MetricData(
        icon: Icons.timer_outlined,
        label: l10n.telemetryDuration,
        value: ConnectionMetrics.formatDuration(metrics.connectionDuration),
      ),
      _MetricData(
        icon: Icons.speed_rounded,
        label: l10n.telemetryLatency,
        value: metrics.latency == null
            ? l10n.telemetryNoValue
            : l10n.telemetryLatencyValue(metrics.latency!),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final oneColumn = constraints.maxWidth < 260;
        final tileWidth =
            oneColumn ? constraints.maxWidth : (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: 12,
          children: [
            for (final item in items)
              SizedBox(
                width: tileWidth,
                child: _MetricTile(data: item),
              ),
          ],
        );
      },
    );
  }
}

class _MetricData {
  const _MetricData({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.data});

  final _MetricData data;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(data.icon, size: 14, color: palette.textSecondary),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                data.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            data.value,
            maxLines: 1,
            style: AppTypography.tabularNums.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
