import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/focus_highlight_box.dart';
import '../../../../design_system/layout/app_breakpoints.dart';
import '../../../../design_system/motion/app_motion.dart';
import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/typography/app_typography.dart';

/// Капсула текущего значения для строки настроек.
///
/// Тот же вид, что у бейджа выбора канала на главном экране: матовая серая
/// капсула высотой 28 dp с иконкой по смыслу — вниз для выбора из списка,
/// вправо для перехода (без иконки для некликабельного значения). Зелёная
/// только когда [active] (защита или включённая настройка). Если задан [onTap],
/// область нажатия расширяется до 48×48 dp по требованиям A11y.
class SettingsValuePill extends StatelessWidget {
  /// Создаёт капсулу значения.
  const SettingsValuePill({
    super.key,
    required this.label,
    this.icon = Icons.expand_more_rounded,
    this.active = false,
    this.onTap,
  });

  /// Отображаемый текст значения.
  final String label;

  /// Иконка действия (вниз — выбор, вправо — переход; null — без иконки).
  final IconData? icon;

  /// Подсвечивать ли значение зелёным (защита/включённая настройка).
  final bool active;

  /// Обработчик нажатия; null — декоративный индикатор внутри строки.
  final VoidCallback? onTap;

  static const _radius = 12.0;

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
        duration: AppMotion.resolve(context, AppMotion.standard),
        constraints: const BoxConstraints(minHeight: 28),
        padding:
            EdgeInsetsDirectional.fromSTEB(10, 4, icon == null ? 10 : 5, 4),
        decoration: BoxDecoration(
          color: active
              ? tint.withValues(alpha: 0.12)
              : scheme.onSurface.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(_radius),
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
            if (icon != null) Icon(icon, size: 16, color: tint),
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
      child: FocusHighlightBox(
        borderRadius: BorderRadius.circular(12),
        child: Material(
          color: AppColors.transparent,
          child: InkWell(
            focusColor: AppColors.transparent,
            onTap: () {
              HapticFeedback.selectionClick();
              onTap!();
            },
            borderRadius: BorderRadius.circular(_radius),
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
      ),
    );
  }
}
