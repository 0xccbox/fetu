import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../servers/models/server_health.dart';
import '../models/subscription_node.dart';

/// Сводка проверки доступности под списком серверов провайдера.
///
/// Показывает прогресс, а после завершения — сколько серверов отвечает,
/// сколько нет и сколько нельзя проверить без подключения (UDP-only).
class ServerHealthSummary extends StatelessWidget {
  /// Создаёт сводку по [report] и актуальному списку [nodes].
  const ServerHealthSummary({
    super.key,
    required this.report,
    required this.nodes,
  });

  /// Снимок проверки провайдера.
  final ServerHealthReport report;

  /// Актуальные узлы (объекты той же подписки, что и в отчёте).
  final List<SubscriptionNode> nodes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    var reachable = 0;
    var unreachable = 0;
    var unsupported = 0;
    var checking = 0;
    for (final node in nodes) {
      final result = report.resultFor(node);
      if (result == null) continue;
      switch (result.state) {
        case ServerHealthState.reachable:
          reachable++;
        case ServerHealthState.unreachable:
          unreachable++;
        case ServerHealthState.unsupported:
          unsupported++;
        case ServerHealthState.checking:
          checking++;
      }
    }
    final total = reachable + unreachable + checking;
    if (total == 0 && unsupported == 0) return const SizedBox.shrink();

    if (report.inProgress) {
      final label = l10n.serverHealthChecking(
        reachable + unreachable,
        total,
      );
      return Semantics(
        container: true,
        liveRegion: true,
        label: label,
        child: ExcludeSemantics(
          child: Row(
            children: [
              SizedBox.square(
                dimension: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 1.6,
                  color: AppColors.brandFor(theme.brightness),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final parts = <String>[
      if (reachable > 0) l10n.serverHealthReachable(reachable),
      if (unreachable > 0) l10n.serverHealthUnreachable(unreachable),
      if (unsupported > 0) l10n.serverHealthUnsupported(unsupported),
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    final label = parts.join(' · ');
    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: scheme.onSurface.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (reachable > 0)
                _HealthCount(
                  color: AppColors.brandFor(theme.brightness),
                  label: l10n.serverHealthReachable(reachable),
                ),
              if (unreachable > 0)
                _HealthCount(
                  color: scheme.error,
                  label: l10n.serverHealthUnreachable(unreachable),
                ),
              if (unsupported > 0)
                _HealthCount(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
                  hollow: true,
                  label: l10n.serverHealthUnsupported(unsupported),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HealthCount extends StatelessWidget {
  const _HealthCount({
    required this.color,
    required this.label,
    this.hollow = false,
  });

  final Color color;
  final String label;
  final bool hollow;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: hollow ? null : color,
            border: hollow ? Border.all(color: color, width: 1.2) : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppTypography.caption.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
