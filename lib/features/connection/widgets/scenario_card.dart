import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/connection_scenario.dart';
import 'scenario_l10n.dart';

/// Карточка одного сценария защиты в нижней шторке.
class ScenarioCard extends StatelessWidget {
  /// Создаёт карточку сценария.
  const ScenarioCard({
    super.key,
    required this.scenario,
    required this.active,
    required this.applying,
    required this.enabled,
    required this.onTap,
    this.onDelete,
  });

  /// Сценарий, который показывает карточка.
  final ConnectionScenario scenario;

  /// Совпадают ли настройки сценария с текущими.
  final bool active;

  /// Сценарий применяется прямо сейчас.
  final bool applying;

  /// Можно ли нажимать на карточку.
  final bool enabled;

  /// Запускает применение сценария.
  final VoidCallback onTap;

  /// Удаляет пользовательский сценарий; null для встроенных.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brightness = theme.brightness;
    final brand = AppColors.brandFor(brightness);
    final isDark = brightness == Brightness.dark;
    final shape = BorderRadius.circular(16);
    final title = scenario.title(l10n);
    final description = scenario.description(l10n);
    final channel = scenario.channelLabel();
    final chipColor = scheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.06);
    final chipTextColor =
        scheme.onSurfaceVariant.withValues(alpha: isDark ? 0.95 : 0.9);

    final chips = <Widget>[
      _ScenarioChip(
        icon: Icons.alt_route_rounded,
        label: scenario.routingLabel(l10n),
        color: chipColor,
        textColor: chipTextColor,
      ),
      if (scenario.strictIsolation)
        _ScenarioChip(
          icon: Icons.verified_user_rounded,
          label: l10n.scenariosChipStrict,
          color: chipColor,
          textColor: chipTextColor,
        ),
      _ScenarioChip(
        icon: _serverIcon(),
        label: scenario.serverTargetLabel(l10n),
        color: chipColor,
        textColor: chipTextColor,
      ),
      if (channel != null)
        _ScenarioChip(
          icon: Icons.settings_ethernet_rounded,
          label: l10n.scenariosChipChannel(channel),
          color: chipColor,
          textColor: chipTextColor,
        ),
    ];

    return Semantics(
      button: true,
      enabled: enabled,
      selected: active,
      child: AppPressScale(
        enabled: enabled,
        scale: 0.988,
        child: FocusHighlightBox(
          borderRadius: shape,
          child: Material(
            color: AppColors.transparent,
            borderRadius: shape,
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(
                color: active
                    ? brand.withValues(alpha: isDark ? 0.12 : 0.08)
                    : scheme.onSurface.withValues(alpha: isDark ? 0.04 : 0.025),
                borderRadius: shape,
                border: Border.all(
                  color: active
                      ? brand.withValues(alpha: isDark ? 0.55 : 0.6)
                      : scheme.onSurface.withValues(alpha: 0.1),
                  width: active ? 1.3 : 1,
                ),
              ),
              child: InkWell(
                borderRadius: shape,
                onTap: enabled ? onTap : null,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: brand.withValues(alpha: isDark ? 0.16 : 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _presetIcon(),
                          size: 20,
                          color: brand,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelLarge.copyWith(
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              ),
                            ),
                            if (description != null) ...[
                              const SizedBox(height: 3),
                              Text(
                                description,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySmall.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  height: 1.35,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: chips,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (applying)
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: brand,
                          ),
                        )
                      else if (scenario.isCustom)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (active)
                              Icon(
                                Icons.check_circle_rounded,
                                size: 20,
                                color: brand,
                                semanticLabel: l10n.scenariosActiveTooltip,
                              ),
                            if (onDelete != null)
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 20,
                                ),
                                tooltip: l10n.scenariosDeleteTooltip,
                                onPressed: enabled ? onDelete : null,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                              ),
                          ],
                        )
                      else
                        Icon(
                          active
                              ? Icons.check_circle_rounded
                              : Icons.chevron_right_rounded,
                          size: 22,
                          color: active ? brand : scheme.onSurfaceVariant,
                          semanticLabel:
                              active ? l10n.scenariosActiveTooltip : null,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  IconData _presetIcon() => switch (scenario.preset) {
        ScenarioPreset.home => Icons.home_rounded,
        ScenarioPreset.maximum => Icons.verified_user_rounded,
        ScenarioPreset.selective => Icons.filter_alt_rounded,
        ScenarioPreset.custom => Icons.bookmark_rounded,
      };

  IconData _serverIcon() {
    if (scenario.hasPinnedNode) return Icons.dns_rounded;
    return scenario.smartSelection
        ? Icons.auto_awesome_rounded
        : Icons.history_rounded;
  }
}

class _ScenarioChip extends StatelessWidget {
  const _ScenarioChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.textColor,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: textColor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelSmall.copyWith(
                color: textColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
