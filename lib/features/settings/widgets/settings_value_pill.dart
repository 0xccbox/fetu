import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/typography/app_typography.dart';

/// Интерактивная капсула текущего значения для строки настроек.
///
/// Семиотически показывает, что при нажатии раскрывается выбор (шторка),
/// в отличие от стрелки `›`, которая обещает переход на отдельный экран.
class SettingsValuePill extends StatelessWidget {
  /// Создаёт капсулу значения.
  const SettingsValuePill({
    super.key,
    required this.label,
    this.icon = Icons.keyboard_arrow_down_rounded,
    this.onTap,
  });

  /// Отображаемый текст значения.
  final String label;

  /// Иконка раскрытия (по умолчанию стрелка вниз).
  final IconData? icon;

  /// Обработчик нажатия.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bg = isDark
        ? AppColors.darkSurfaceVariant.withOpacity(0.55)
        : AppColors.lightSurfaceVariant;
    final borderColor =
        isDark ? AppColors.darkBorder.withOpacity(0.6) : AppColors.lightBorder;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final iconColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Semantics(
      button: onTap != null,
      label: label,
      child: Material(
        color: AppColors.transparent,
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: AppTypography.caption.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (icon != null) ...[
                  const SizedBox(width: 4),
                  Icon(icon, size: 16, color: iconColor),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
