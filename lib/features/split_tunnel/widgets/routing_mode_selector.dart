import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/routing_mode.dart';
import 'routing_section_parts.dart';
import 'rule_l10n.dart';

/// 1-тап выбор режима маршрутизации: всё через VPN, всё кроме местного,
/// только выбранное.
///
/// При включённой строгой изоляции ([lockedToGlobal]) визуально фиксирует
/// режим «Всё через VPN» и полностью блокирует интерактивность (touch, фокус
/// клавиатуры/D-pad и Semantics).
class RoutingModeSelector extends StatelessWidget {
  /// Создаёт селектор режима.
  const RoutingModeSelector({
    super.key,
    required this.selected,
    required this.onSelected,
    this.lockedToGlobal = false,
  });

  /// Текущий выбранный режим.
  final RoutingMode selected;

  /// Обработчик выбора режима.
  final ValueChanged<RoutingMode> onSelected;

  /// Заблокирован ли выбор строгой изоляцией (всегда «Всё через VPN»).
  final bool lockedToGlobal;

  static const List<RoutingMode> _order = <RoutingMode>[
    RoutingMode.global,
    RoutingMode.smart,
    RoutingMode.selective,
  ];

  static IconData _icon(RoutingMode mode) => switch (mode) {
        RoutingMode.smart => Icons.auto_awesome_rounded,
        RoutingMode.global => Icons.shield_rounded,
        RoutingMode.selective => Icons.checklist_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final effective = lockedToGlobal ? RoutingMode.global : selected;
    final brand = AppColors.brandFor(Theme.of(context).brightness);

    return Opacity(
      opacity: lockedToGlobal ? 0.58 : 1.0,
      child: ExcludeFocus(
        excluding: lockedToGlobal,
        child: RoutingSurfaceCard(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                for (final mode in _order)
                  _ModeOptionRow(
                    icon: _icon(mode),
                    title: mode.title(l10n),
                    subtitle: mode.description(l10n),
                    selected: mode == effective,
                    enabled: !lockedToGlobal,
                    brand: brand,
                    onTap: lockedToGlobal ? null : () => onSelected(mode),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeOptionRow extends StatelessWidget {
  const _ModeOptionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.enabled,
    required this.brand,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final Color brand;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FocusHighlightBox(
      borderRadius: BorderRadius.circular(12),
      child: Semantics(
        button: true,
        enabled: enabled,
        selected: selected,
        label: '$title. $subtitle',
        excludeSemantics: true,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.resolve(context, AppMotion.standard),
          curve: AppMotion.standardCurve,
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: selected
                ? brand.withValues(alpha: 0.10)
                : AppColors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? brand.withValues(alpha: 0.28)
                  : AppColors.transparent,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  RoutingIconBadge(icon: icon, active: selected),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: AppTypography.labelMedium.copyWith(
                            color: context.palette.textPrimary,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          subtitle,
                          style: AppTypography.caption.copyWith(
                            color: context.palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 22,
                    color: selected
                        ? brand
                        : theme.colorScheme.onSurfaceVariant
                            .withValues(alpha: 0.55),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
