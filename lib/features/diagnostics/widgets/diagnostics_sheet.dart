import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../connection/models/connection_metrics.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../../subscription/models/provider_cabinet.dart';
import '../controllers/diagnostics_controller.dart';
import '../services/diagnostic_report_formatter.dart';
import 'telemetry_tile.dart';

/// Открывает полноразмерную нижнюю шторку диагностики сети.
Future<void> showDiagnosticsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const DiagnosticsSheet(),
  );
}

/// Содержимое шторки диагностики: Real-Delay, телеметрия туннеля и отчёт.
class DiagnosticsSheet extends StatelessWidget {
  /// Создаёт шторку диагностики.
  const DiagnosticsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10n.diagnosticsTitle,
                    style: AppTypography.h3.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              indent: 20,
              endIndent: 20,
              color: theme.dividerColor.withOpacity(0.3),
            ),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.only(bottom: 32),
                children: const [
                  _SheetRealDelaySection(),
                  _SheetTelemetrySection(),
                  _SheetReportSection(),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SheetRealDelaySection extends StatelessWidget {
  const _SheetRealDelaySection();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<DiagnosticsController>();

    final valueText = controller.realDelayMs == null
        ? l10n.telemetryNoValue
        : l10n.realDelayValue(controller.realDelayMs!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(l10n.realDelayTitle),
        TelemetryTile(label: l10n.realDelayTitle, value: valueText),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            children: [
              FilledButton.tonalIcon(
                onPressed:
                    controller.isProbing ? null : controller.measureRealDelay,
                icon: controller.isProbing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.speed, size: 18),
                label: Text(l10n.realDelayMeasure),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SheetTelemetrySection extends StatelessWidget {
  const _SheetTelemetrySection();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<DiagnosticsController>();
    final report = controller.report;
    if (report == null) return const SizedBox.shrink();

    final snapshot = report.snapshot;
    final metrics = snapshot.metrics;
    final isAdvanced = snapshot.uiMode == UiExperienceMode.advanced;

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
        _SectionHeader(l10n.telemetrySection),
        TelemetryTile(
          label: l10n.telemetryState,
          value: UxTerminologyTranslator.connectionStateLabel(
            l10n,
            snapshot.connectionState,
          ),
        ),
        TelemetryTile(label: l10n.telemetryProtocol, value: protocolLabel),
        TelemetryTile(
          label: l10n.telemetryTunnelMode,
          value: snapshot.tunnelMode == 'real'
              ? l10n.tunnelModeReal
              : l10n.tunnelModeMock,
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
            value: ConnectionMetrics.formatDuration(
              metrics.connectionDuration,
            ),
          ),
        ],
        TelemetryTile(
          label: l10n.telemetrySplitRules,
          value: l10n.telemetrySplitRulesValue(
            snapshot.activeSplitRules,
            snapshot.totalSplitRules,
          ),
        ),
        TelemetryTile(
          label: l10n.telemetrySubscription,
          value: snapshot.providerName == null
              ? l10n.telemetryNoValue
              : l10n.telemetrySubscriptionValue(
                  snapshot.providerName!,
                  snapshot.subscriptionNodeCount ?? 0,
                ),
        ),
        if (isAdvanced) _DeveloperMetaBlock(meta: snapshot.developerMeta),
      ],
    );
  }
}

class _DeveloperMetaBlock extends StatelessWidget {
  const _DeveloperMetaBlock({required this.meta});

  final DeveloperMeta? meta;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (meta == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Text(
          l10n.telemetryNoValue,
          style: AppTypography.caption.copyWith(
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(l10n.devMetaTitle),
        if (meta!.configGeneratedMs != null)
          TelemetryTile(
            label: 'config_generated_ms',
            value: l10n.devMetaGenerated(meta!.configGeneratedMs!),
          ),
        if (meta!.backendNode != null)
          TelemetryTile(
            label: 'backend_node',
            value: l10n.devMetaBackend(meta!.backendNode!),
          ),
        if (meta!.abTestGroup != null)
          TelemetryTile(
            label: 'ab_test_group',
            value: l10n.devMetaAbGroup(meta!.abTestGroup!),
          ),
        if (meta!.recommendedUiMode != null)
          TelemetryTile(
            label: 'recommended_ui_mode',
            value: l10n.devMetaRecommendedMode(meta!.recommendedUiMode!),
          ),
        if (meta!.diagnosticWebhook != null)
          TelemetryTile(
            label: 'diagnostic_webhook',
            value: l10n.devMetaWebhook,
          ),
      ],
    );
  }
}

class _SheetReportSection extends StatelessWidget {
  const _SheetReportSection();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<DiagnosticsController>();
    final report = controller.report;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final reportText =
        report == null ? '' : DiagnosticReportFormatter.format(l10n, report);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(l10n.reportSection),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceVariant.withOpacity(0.3)
                      : AppColors.lightSurfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                        isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
                child: SelectableText(
                  reportText,
                  style: AppTypography.monoSmall.copyWith(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.reportNote,
                style: AppTypography.caption.copyWith(color: textSecondary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: report == null
                        ? null
                        : () async {
                            await Clipboard.setData(
                              ClipboardData(text: reportText),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(l10n.reportCopied),
                                  ),
                                );
                            }
                          },
                    icon: const Icon(Icons.copy, size: 18),
                    label: Text(l10n.reportCopy),
                  ),
                  FilledButton.icon(
                    onPressed:
                        report == null ? null : () => Share.share(reportText),
                    icon: const Icon(Icons.share, size: 18),
                    label: Text(l10n.reportShare),
                  ),
                  OutlinedButton.icon(
                    onPressed: controller.refresh,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: Text(l10n.reportRefresh),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
      child: Text(
        title.toUpperCase(),
        style: AppTypography.overline.copyWith(
          color: isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary,
        ),
      ),
    );
  }
}
