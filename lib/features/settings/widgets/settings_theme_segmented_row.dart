import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import 'settings_card.dart';

/// Инлайн сегментный переключатель темы оформления.
///
/// Переключает [AppThemeMode] в 1 тап без модальных окон и гармошек,
/// предоставляя тактильный виброотклик и плавную анимацию плашки.
class SettingsThemeSegmentedRow extends StatelessWidget {
  /// Создаёт ряд переключения темы.
  const SettingsThemeSegmentedRow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final themeCtrl = context.watch<ThemeController>();

    final options = [
      (
        mode: AppThemeMode.light,
        label: l10n.themeModeLight,
        icon: Icons.light_mode_outlined,
      ),
      (
        mode: AppThemeMode.dark,
        label: l10n.themeModeDark,
        icon: Icons.dark_mode_outlined,
      ),
      (
        mode: AppThemeMode.system,
        label: l10n.themeModeSystem,
        icon: Icons.brightness_auto_outlined,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const SettingsIconBadge(
                icon: Icons.palette_outlined,
                color: AppColors.accentCool,
              ),
              const SizedBox(width: 14),
              Text(
                l10n.settingsThemeLabel,
                style: AppTypography.labelLarge.copyWith(
                  color: textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 44,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceVariant.withOpacity(0.5)
                  : AppColors.lightSurfaceVariant,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: theme.dividerColor.withOpacity(0.35),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                for (final opt in options)
                  Expanded(
                    child: _ThemeSegmentItem(
                      label: opt.label,
                      icon: opt.icon,
                      selected: themeCtrl.themeMode == opt.mode,
                      onTap: () {
                        if (themeCtrl.themeMode != opt.mode) {
                          HapticFeedback.selectionClick();
                          themeCtrl.setThemeMode(opt.mode);
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeSegmentItem extends StatelessWidget {
  const _ThemeSegmentItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final selectedBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final selectedText =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final unselectedText =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: AppColors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? selectedBg : AppColors.transparent,
              borderRadius: BorderRadius.circular(9),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color:
                            AppColors.black.withOpacity(isDark ? 0.25 : 0.06),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? AppColors.accentCool : unselectedText,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: selected ? selectedText : unselectedText,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
