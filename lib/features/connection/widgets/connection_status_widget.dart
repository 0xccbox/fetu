import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../settings/services/ux_terminology_translator.dart';
import '../controllers/connection_controller.dart';
import '../models/connection_metrics.dart';

/// Метрики сессии под кнопкой: всегда на месте, до подключения — прочерки.
class ConnectionStatusWidget extends StatelessWidget {
  /// Создаёт панель метрик и сообщение об ошибке подключения.
  const ConnectionStatusWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final error = context.select((ConnectionController c) => c.errorCode);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _SessionMetrics(),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                UxTerminologyTranslator.connectionErrorLabel(l10n, error),
                style: AppTypography.bodySmall
                    .copyWith(color: theme.colorScheme.error),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}

class _SessionMetrics extends StatelessWidget {
  const _SessionMetrics();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final (active, metrics) = context.select(
      (ConnectionController c) => (c.state.isActive, c.metrics),
    );
    final none = l10n.telemetryNoValue;
    final ping = metrics.latency;
    // Без активного туннеля показываем прочерки, а не устаревшие значения.
    final values = active
        ? (
            ping == null ? none : l10n.telemetryLatencyValue(ping),
            ConnectionMetrics.formatSpeed(metrics.downloadSpeed),
            ConnectionMetrics.formatSpeed(metrics.uploadSpeed),
            ConnectionMetrics.formatBytes(
              metrics.totalDownloaded + metrics.totalUploaded,
            ),
          )
        : (none, none, none, none);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _metric(context, l10n.metricPing, values.$1)),
              Expanded(child: _metric(context, l10n.homeDownload, values.$2)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _metric(context, l10n.telemetryUpload, values.$3),
              ),
              Expanded(child: _metric(context, l10n.metricTraffic, values.$4)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric(BuildContext context, String label, String value) => Column(
        children: [
          Text(
            value,
            style: AppTypography.mono,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            label,
            style: AppTypography.caption.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      );
}
