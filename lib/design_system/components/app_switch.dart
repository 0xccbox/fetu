import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/app_motion.dart';
import '../theme/app_colors.dart';
import 'focus_highlight_box.dart';

/// Единый современный ползунок-переключатель в стиле приложения.
///
/// Заменяет громоздкий стандартный Material Switch на компактный 38×22 тумблер:
/// зелёный трек с белым кругом во включённом состоянии и спокойный серый трек
/// с приглушённым кругом в выключенном. Отличим от чекбоксов и радиокнопок.
/// При нажатии слегка пружинит и прожимается, как системный переключатель iOS.
class AppSwitch extends StatefulWidget {
  /// Создаёт единый переключатель.
  const AppSwitch({
    super.key,
    required this.value,
    this.onChanged,
    this.enabled = true,
    this.locked = false,
  });

  /// Текущее состояние переключателя.
  final bool value;

  /// Обработчик нажатия; если null — переключатель только отображает состояние
  /// (нажатие обрабатывает родительская строка).
  final ValueChanged<bool>? onChanged;

  /// Активен ли переключатель (при `false` визуально приглушён).
  final bool enabled;

  /// Заблокирован ли переключатель режимом (остаётся ярким, без выцветания).
  final bool locked;

  @override
  State<AppSwitch> createState() => _AppSwitchState();
}

class _AppSwitchState extends State<AppSwitch> {
  static const double _trackWidth = 38;
  static const double _trackHeight = 22;
  static const double _thumbSize = 16;
  static const double _trackPadding = 3;
  static const double _borderWidth = 1.2;

  bool _pressed = false;

  void _setPressed(bool value) {
    if (value && !widget.enabled) return;
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(covariant AppSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _pressed) _pressed = false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final brand = AppColors.brandFor(theme.brightness);
    final offTrack = scheme.onSurface.withValues(alpha: isDark ? 0.14 : 0.10);
    final offBorder = scheme.onSurfaceVariant.withValues(alpha: 0.32);
    final offThumb = isDark
        ? scheme.onSurfaceVariant
        : scheme.onSurfaceVariant.withValues(alpha: 0.85);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;

    final track = Opacity(
      opacity: widget.locked
          ? 0.85
          : widget.enabled
              ? 1.0
              : 0.42,
      child: AnimatedScale(
        scale: _pressed && !reduceMotion ? 0.92 : 1.0,
        duration: AppMotion.resolve(context, AppMotion.fast),
        curve: AppMotion.emphasizedCurve,
        child: AnimatedContainer(
          duration: AppMotion.resolve(context, AppMotion.standard),
          curve: AppMotion.standardCurve,
          width: _trackWidth,
          height: _trackHeight,
          padding: const EdgeInsets.all(_trackPadding - _borderWidth),
          decoration: BoxDecoration(
            color: widget.value ? brand : offTrack,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: widget.value ? brand : offBorder,
              width: _borderWidth,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: AnimatedAlign(
              duration: AppMotion.resolve(context, AppMotion.standard),
              curve: AppMotion.springCurve,
              alignment: widget.value
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: AnimatedContainer(
                duration: AppMotion.resolve(context, AppMotion.standard),
                curve: AppMotion.standardCurve,
                width: _thumbSize,
                height: _thumbSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.value ? AppColors.white : offThumb,
                  boxShadow: widget.value
                      ? [
                          BoxShadow(
                            color: AppColors.black.withValues(alpha: 0.18),
                            blurRadius: 3,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.onChanged == null || widget.locked) return track;

    return FocusHighlightBox(
      borderRadius: BorderRadius.circular(24),
      child: Semantics(
        toggled: widget.value,
        enabled: widget.enabled,
        child: SizedBox.square(
          dimension: 48,
          child: InkResponse(
            focusColor: AppColors.transparent,
            onTap: widget.enabled
                ? () {
                    HapticFeedback.selectionClick();
                    widget.onChanged!(!widget.value);
                  }
                : null,
            onHighlightChanged: _setPressed,
            radius: 24,
            child: Center(child: track),
          ),
        ),
      ),
    );
  }
}
