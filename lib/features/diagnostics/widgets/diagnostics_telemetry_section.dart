import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../connection/models/connection_metrics.dart';
import '../../connection/models/connection_state.dart' as vpn;
import '../../settings/models/ui_experience_mode.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../../subscription/models/provider_cabinet.dart';
import '../controllers/diagnostics_controller.dart';
import '../models/diagnostic_report.dart';
import 'diagnostics_card.dart';
import 'telemetry_tile.dart';

/// Секция состояния туннеля и опциональной developer_meta в диагностике.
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
    final isAdvanced = snapshot.uiMode == UiExperienceMode.advanced;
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DiagnosticsSectionHeader(l10n.telemetrySection),
        DiagnosticsCard(
          child: Column(
            children: [
              TelemetryTile(
                label: l10n.telemetryState,
                value: UxTerminologyTranslator.connectionStateLabel(
                  l10n,
                  snapshot.connectionState,
                ),
                valueColor: _stateColor(theme, snapshot.connectionState),
              ),
              divider,
              TelemetryTile(
                label: l10n.telemetryProtocol,
                value: protocolLabel,
              ),
              divider,
              TelemetryTile(
                label: l10n.telemetryTunnelMode,
                value: snapshot.tunnelMode == 'real'
                    ? l10n.tunnelModeReal
                    : l10n.tunnelModeMock,
              ),
              if (metrics != null) ...[
                divider,
                TelemetryTile(
                  label: l10n.telemetryLatency,
                  value: metrics.latency == null
                      ? l10n.telemetryNoValue
                      : l10n.telemetryLatencyValue(metrics.latency!),
                ),
                divider,
                TelemetryTile(
                  label: l10n.telemetryDownload,
                  value: ConnectionMetrics.formatSpeed(metrics.downloadSpeed),
                ),
                divider,
                TelemetryTile(
                  label: l10n.telemetryUpload,
                  value: ConnectionMetrics.formatSpeed(metrics.uploadSpeed),
                ),
                divider,
                TelemetryTile(
                  label: l10n.telemetryDuration,
                  value: ConnectionMetrics.formatDuration(
                    metrics.connectionDuration,
                  ),
                ),
              ],
              divider,
              TelemetryTile(
                label: l10n.telemetrySplitRules,
                value: l10n.telemetrySplitRulesValue(
                  snapshot.activeSplitRules,
                  snapshot.totalSplitRules,
                ),
              ),
              divider,
              TelemetryTile(
                label: l10n.telemetrySubscription,
                value: _subscriptionLabel(l10n, snapshot),
              ),
            ],
          ),
        ),
        if (isAdvanced && snapshot.developerMeta != null)
          _DeveloperMetaCard(meta: snapshot.developerMeta!, divider: divider),
      ],
    );
  }

  static Color? _stateColor(ThemeData theme, vpn.ConnectionState state) {
    return switch (state) {
      vpn.ConnectionState.connected => AppColors.brandFor(theme.brightness),
      vpn.ConnectionState.connecting => AppColors.statusConnecting,
      vpn.ConnectionState.error => theme.brightness == Brightness.dark
          ? AppColors.statusError
          : AppColors.lightErrorText,
      vpn.ConnectionState.disconnected ||
      vpn.ConnectionState.disconnecting =>
        null,
    };
  }

  static String _subscriptionLabel(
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
}

class _DeveloperMetaCard extends StatelessWidget {
  const _DeveloperMetaCard({required this.meta, required this.divider});

  final DeveloperMeta meta;
  final Widget divider;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rows = <Widget>[
      if (meta.configGeneratedMs != null)
        TelemetryTile(
          label: 'config_generated_ms',
          value: l10n.devMetaGenerated(meta.configGeneratedMs!),
        ),
      if (meta.backendNode != null)
        TelemetryTile(
          label: 'backend_node',
          value: l10n.devMetaBackend(meta.backendNode!),
        ),
      if (meta.abTestGroup != null)
        TelemetryTile(
          label: 'ab_test_group',
          value: l10n.devMetaAbGroup(meta.abTestGroup!),
        ),
      if (meta.recommendedUiMode != null)
        TelemetryTile(
          label: 'recommended_ui_mode',
          value: l10n.devMetaRecommendedMode(meta.recommendedUiMode!),
        ),
      if (meta.diagnosticWebhook != null)
        TelemetryTile(
          label: 'diagnostic_webhook',
          value: l10n.devMetaWebhook,
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DiagnosticsSectionHeader(l10n.devMetaTitle),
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
}
