import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/connection_controller.dart';
import '../models/connection_metrics.dart';

/// Две строки метрик VPN. До подключения значения заменяются прочерками.
class ConnectionStatusWidget extends StatelessWidget {
  /// Создаёт панель загрузки, отдачи, пинга и трафика.
  const ConnectionStatusWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final session = context.select((ConnectionController c) {
      if (!c.state.isActive) return null;
      final metrics = c.metrics;
      return (
        download: metrics.downloadSpeed,
        upload: metrics.uploadSpeed,
        ping: metrics.latency,
        traffic: metrics.totalDownloaded + metrics.totalUploaded,
      );
    });
    final none = l10n.telemetryNoValue;
    final ping = session?.ping;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _metric(
                  context,
                  l10n.homeDownload,
                  session == null
                      ? none
                      : ConnectionMetrics.formatSpeed(session.download),
                ),
                _metric(
                  context,
                  l10n.telemetryUpload,
                  session == null
                      ? none
                      : ConnectionMetrics.formatSpeed(session.upload),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _metric(
                  context,
                  l10n.metricPing,
                  ping == null ? none : l10n.telemetryLatencyValue(ping),
                ),
                _metric(
                  context,
                  l10n.metricTraffic,
                  session == null
                      ? none
                      : ConnectionMetrics.formatBytes(session.traffic),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(BuildContext context, String label, String value) => Expanded(
        child: Semantics(
          label: label,
          value: value,
          excludeSemantics: true,
          child: Column(
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.mono,
              ),
              Text(
                label,
                textAlign: TextAlign.center,
                style: AppTypography.caption.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
}
