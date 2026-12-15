import 'package:flutter/material.dart';

import '../motion/app_motion.dart';
import '../theme/app_colors.dart';

/// Единый современный ползунок-переключатель в стиле приложения.
///
/// Заменяет громоздкий стандартный Material Switch на компактный 38×22 тумблер:
/// зелёный трек с белым кругом во включённом состоянии и спокойный серый трек
/// с приглушённым кругом в выключенном. Отличим от чекбоксов и радиокнопок.
class AppSwitch extends StatelessWidget {
  /// Создаёт единый переключатель.
  const AppSwitch({
    super.key,
    required this.value,
    this.onChanged,
    this.enabled = true,
  });

  /// Текущее состояние переключателя.
  final bool value;

  /// Обработчик нажатия; если null — переключатель только отображает состояние
  /// (нажатие обрабатывает родительская строка).
  final ValueChanged<bool>? onChanged;

  /// Активен ли переключатель (при `false` визуально приглушён).
  final bool enabled;

  static const double _trackWidth = 38;
  static const double _trackHeight = 22;
  static const double _thumbSize = 16;
  static const double _trackPadding = 3;
  static const double _borderWidth = 1.2;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final brand = AppColors.brandFor(theme.brightness);
    final offTrack = scheme.onSurface.withOpacity(isDark ? 0.14 : 0.10);
    final offBorder = scheme.onSurfaceVariant.withOpacity(0.32);
    final offThumb = isDark
        ? scheme.onSurfaceVariant
        : scheme.onSurfaceVariant.withOpacity(0.85);

    final track = Opacity(
      opacity: enabled ? 1.0 : 0.42,
      child: AnimatedContainer(
        duration: AppMotion.standard,
        curve: AppMotion.standardCurve,
        width: _trackWidth,
        height: _trackHeight,
        padding: const EdgeInsets.all(_trackPadding - _borderWidth),
        decoration: BoxDecoration(
          color: value ? brand : offTrack,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: value ? brand : offBorder,
            width: _borderWidth,
          ),
        ),
        child: AnimatedAlign(
          duration: AppMotion.standard,
          curve: AppMotion.standardCurve,
          alignment: value
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: AnimatedContainer(
            duration: AppMotion.standard,
            curve: AppMotion.standardCurve,
            width: _thumbSize,
            height: _thumbSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: value ? AppColors.white : offThumb,
              boxShadow: value
                  ? [
                      BoxShadow(
                        color: AppColors.black.withOpacity(0.18),
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
          ),
        ),
      ),
    );

    if (onChanged == null) return track;

    return Semantics(
      toggled: value,
      enabled: enabled,
      child: SizedBox.square(
        dimension: 48,
        child: InkResponse(
          onTap: enabled ? () => onChanged!(!value) : null,
          radius: 24,
          child: Center(child: track),
        ),
      ),
    );
  }
}
