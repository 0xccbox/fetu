import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/connection_metrics.dart';
import 'connection_status_view.dart';

/// Таймер сессии в виде тонированной капсулы с цифрами одинаковой ширины.
class SessionTimerChip extends StatelessWidget {
  /// Создаёт капсулу; [compact] — уменьшенный вариант для свёрнутой шапки.
  const SessionTimerChip({
    super.key,
    required this.view,
    this.compact = false,
  });

  /// Снимок состояния туннеля.
  final ConnectionStatusView view;

  /// Мелкий вариант для компактной полосы.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = view.tone.color(Theme.of(context));
    return _Capsule(
      color: color,
      compact: compact,
      icon: Icons.timer_outlined,
      text: ConnectionMetrics.formatDuration(
        view.duration,
        alwaysShowHours: true,
      ),
    );
  }
}

/// Капсула с задержкой для компактной полосы.
class PingChip extends StatelessWidget {
  /// Создаёт капсулу; ничего не рисует, если задержка ещё неизвестна.
  const PingChip({super.key, required this.view});

  /// Снимок состояния туннеля.
  final ConnectionStatusView view;

  @override
  Widget build(BuildContext context) {
    final ping = view.ping;
    if (ping == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    return _Capsule(
      color: view.tone.color(Theme.of(context)),
      compact: true,
      icon: Icons.network_ping_rounded,
      text: l10n.telemetryLatencyValue(ping),
    );
  }
}

class _Capsule extends StatelessWidget {
  const _Capsule({
    required this.color,
    required this.compact,
    required this.icon,
    required this.text,
  });

  final Color color;
  final bool compact;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 10,
            vertical: compact ? 3 : 5,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: compact ? 13 : 15, color: color),
              const SizedBox(width: 4),
              Text(
                text,
                maxLines: 1,
                style: AppTypography.tabularNums.copyWith(
                  fontSize: compact ? 12 : 13,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      );
}

/// Дашборд сессии: загрузка, отдача и задержка тремя равными колонками.
///
/// Одна мягкая подложка с тонкими разделителями вместо трёх карточек:
/// цифры крупные и не обрезаются, подписи — над ними.
class ConnectionStatsStrip extends StatelessWidget {
  /// Создаёт дашборд по снимку состояния.
  const ConnectionStatsStrip({super.key, required this.view});

  /// Снимок состояния туннеля.
  final ConnectionStatusView view;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final ping = view.ping;
    final stats = [
      (
        icon: Icons.south_rounded,
        label: l10n.telemetryDownload,
        value: ConnectionMetrics.formatSpeed(view.download),
      ),
      (
        icon: Icons.north_rounded,
        label: l10n.telemetryUpload,
        value: ConnectionMetrics.formatSpeed(view.upload),
      ),
      (
        icon: Icons.network_ping_rounded,
        label: l10n.homeStatPing,
        value: ping == null
            ? l10n.telemetryNoValue
            : l10n.telemetryLatencyValue(ping),
      ),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: IntrinsicHeight(
          child: Row(
            children: [
              for (var i = 0; i < stats.length; i++) ...[
                if (i > 0)
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    indent: 4,
                    endIndent: 4,
                    color: scheme.onSurface.withValues(alpha: 0.08),
                  ),
                Expanded(child: _Stat(stat: stats[i])),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.stat});

  final ({IconData icon, String label, String value}) stat;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      label: '${stat.label}: ${stat.value}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(stat.icon, size: 12, color: scheme.onSurfaceVariant),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    stat.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                stat.value,
                maxLines: 1,
                style: AppTypography.tabularNums.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
