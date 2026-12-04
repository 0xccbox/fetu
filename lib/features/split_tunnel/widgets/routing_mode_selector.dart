import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../models/routing_mode.dart';
import 'rule_l10n.dart';

/// 1-тап переключатель режима маршрутизации (Умный / Весь VPN / Выборочный).
class RoutingModeSelector extends StatelessWidget {
  /// Создаёт селектор режима.
  const RoutingModeSelector({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  /// Текущий выбранный режим.
  final RoutingMode selected;

  /// Обработчик выбора режима.
  final ValueChanged<RoutingMode> onSelected;

  static const List<RoutingMode> _order = <RoutingMode>[
    RoutingMode.smart,
    RoutingMode.global,
    RoutingMode.selective,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          for (final mode in _order) ...[
            Semantics(
              button: true,
              selected: mode == selected,
              label: mode.title(l10n),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onSelected(mode),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  constraints: const BoxConstraints(minHeight: 56),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: mode == selected
                        ? AppColors.brandFor(Theme.of(context).brightness)
                            .withOpacity(0.10)
                        : surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: mode == selected
                          ? AppColors.brandFor(Theme.of(context).brightness)
                          : border,
                      width: mode == selected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        mode._icon,
                        color: mode == selected
                            ? AppColors.brandFor(Theme.of(context).brightness)
                            : textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              mode.title(l10n),
                              style: AppTypography.labelLarge.copyWith(
                                color: textPrimary,
                                fontWeight: mode == selected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              mode.description(l10n),
                              style: AppTypography.caption.copyWith(
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        mode == selected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: mode == selected
                            ? AppColors.brandFor(Theme.of(context).brightness)
                            : textSecondary.withOpacity(0.6),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (mode != _order.last) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

extension _RoutingModeIcon on RoutingMode {
  IconData get _icon => switch (this) {
        RoutingMode.smart => Icons.auto_awesome_rounded,
        RoutingMode.global => Icons.shield_rounded,
        RoutingMode.selective => Icons.checklist_rounded,
      };
}
