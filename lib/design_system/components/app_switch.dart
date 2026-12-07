import 'package:flutter/material.dart';

import '../motion/app_motion.dart';
import '../theme/app_colors.dart';

/// Единый современный индикатор-переключатель в стиле галочек приложения.
///
/// Заменяет громоздкий ползунок Material Switch на компактный 20×20 скруглённый
/// чек-индикатор в едином визуальном языке с галочками выбора (`PopoverTile.option`):
/// зелёная заливка с белой галочкой во включённом состоянии и тонкий серый контур
/// в выключенном.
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

  static const double _size = 20;
  static const double _radius = 6.5;
  static const double _borderWidth = 1.6;
  static const double _checkSize = 14;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brand = AppColors.brandFor(theme.brightness);
    final borderColor = scheme.onSurfaceVariant.withOpacity(0.5);

    final box = Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: AnimatedContainer(
        duration: AppMotion.standard,
        curve: AppMotion.standardCurve,
        width: _size,
        height: _size,
        decoration: BoxDecoration(
          color: value ? brand : AppColors.transparent,
          borderRadius: BorderRadius.circular(_radius),
          border: Border.all(
            color: value ? brand : borderColor,
            width: _borderWidth,
          ),
        ),
        child: AnimatedOpacity(
          duration: AppMotion.fast,
          opacity: value ? 1.0 : 0.0,
          child: const Icon(
            Icons.check_rounded,
            size: _checkSize,
            color: AppColors.white,
          ),
        ),
      ),
    );

    if (onChanged == null) return box;

    return Semantics(
      toggled: value,
      enabled: enabled,
      child: SizedBox.square(
        dimension: 48,
        child: InkResponse(
          onTap: enabled ? () => onChanged!(!value) : null,
          radius: 24,
          child: Center(child: box),
        ),
      ),
    );
  }
}
