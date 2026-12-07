import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../design_system/layout/app_breakpoints.dart';
import '../../../../design_system/motion/app_motion.dart';
import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/typography/app_typography.dart';

/// Капсула текущего значения для строки настроек.
///
/// Тот же вид, что у бейджа выбора канала на главном экране: матовая серая
/// капсула с «раскрывающей» иконкой; зелёная, если [active]. Если задан [onTap],
/// область нажатия расширяется до 48×48 dp по требованиям A11y.
class SettingsValuePill extends StatelessWidget {
  /// Создаёт капсулу значения.
  const SettingsValuePill({
    super.key,
    required this.label,
    this.icon = Icons.unfold_more_rounded,
    this.active = false,
    this.onTap,
  });

  /// Отображаемый текст значения.
  final String label;

  /// Иконка раскрытия.
  final IconData? icon;

  /// Подсвечивать ли значение зелёным (настройка включена).
  final bool active;

  /// Обработчик нажатия; null — декоративный индикатор внутри строки.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint =
        active ? AppColors.brandFor(theme.brightness) : scheme.onSurfaceVariant;

    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact = AppBreakpoints.isCompact(screenWidth);
    final minPillWidth = compact ? 52.0 : 74.0;
    final maxPillWidth =
        (screenWidth * (compact ? 0.34 : 0.42)).clamp(minPillWidth, 180.0);

    final pill = ConstrainedBox(
      // Адаптивные границы капсулы: на <360dp не сжимают заголовок ряда.
      constraints: BoxConstraints(
        minWidth: minPillWidth,
        maxWidth: maxPillWidth,
      ),
      child: AnimatedContainer(
        duration: AppMotion.standard,
        padding: const EdgeInsetsDirectional.fromSTEB(9, 4, 5, 4),
        decoration: BoxDecoration(
          color: active
              ? tint.withOpacity(0.10)
              : scheme.onSurface.withOpacity(0.07),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(
                  color: tint,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (icon != null) Icon(icon, size: 15, color: tint),
          ],
        ),
      ),
    );

    if (onTap == null) {
      return pill;
    }

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: AppColors.transparent,
        child: InkWell(
          focusColor: AppColors.transparent,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap!();
          },
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Center(
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: pill,
            ),
          ),
        ),
      ),
    );
  }
}
