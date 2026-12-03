import 'package:flutter/material.dart';

import '../../../../design_system/design_system.dart';
import 'settings_card.dart';

/// Один сегмент инлайн-переключателя настроек.
class SettingsSegmentedOption {
  /// Создаёт описание сегмента.
  const SettingsSegmentedOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  /// Подпись сегмента.
  final String label;

  /// Иконка сегмента.
  final IconData icon;

  /// Выбран ли сегмент сейчас.
  final bool selected;

  /// Обработчик нажатия.
  final VoidCallback onTap;
}

/// Инлайн-сегментный переключатель в стиле карточек настроек.
///
/// Общий компонент для темы и языка: одинаковые отступы, радиусы,
/// анимация плашки и тактильный отклик.
class SettingsSegmentedRow extends StatelessWidget {
  /// Создаёт ряд сегментов.
  const SettingsSegmentedRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.options,
  });

  /// Иконка группы настроек.
  final IconData icon;

  /// Акцентный цвет иконки группы и выбранного сегмента.
  final Color iconColor;

  /// Заголовок группы.
  final String label;

  /// Сегменты переключателя.
  final List<SettingsSegmentedOption> options;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              SettingsIconBadge(icon: icon, color: iconColor),
              const SizedBox(width: 14),
              Text(
                label,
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
                for (final option in options)
                  Expanded(
                    child: _SegmentItem(
                      label: option.label,
                      icon: option.icon,
                      selected: option.selected,
                      accent: iconColor,
                      onTap: option.onTap,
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

class _SegmentItem extends StatelessWidget {
  const _SegmentItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color accent;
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
                  color: selected ? accent : unselectedText,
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
