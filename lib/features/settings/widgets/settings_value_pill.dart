import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../design_system/motion/app_motion.dart';
import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/typography/app_typography.dart';

/// Интерактивная капсула текущего значения для строки настроек.
///
/// Тот же вид, что у бейджа выбора канала на главном экране: матовая серая
/// капсула с «раскрывающей» иконкой; зелёная, если [active]. Показывает,
/// что по нажатию рядом раскрывается мини-окно выбора.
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

  /// Обработчик нажатия.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint =
        active ? AppColors.brandFor(theme.brightness) : scheme.onSurfaceVariant;

    return Semantics(
      button: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: AppColors.transparent,
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: AppMotion.standard,
            padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 6, 6),
            decoration: BoxDecoration(
              color: active
                  ? tint.withOpacity(0.12)
                  : scheme.onSurface.withOpacity(0.07),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ConstrainedBox(
              // Единая минимальная ширина капсул; длинное значение сокращается «…».
              constraints: const BoxConstraints(minWidth: 84, maxWidth: 200),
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
                  if (icon != null) Icon(icon, size: 16, color: tint),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
