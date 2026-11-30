import 'package:flutter/material.dart';

/// Базовый контейнер-карточка для группы настроек.
class SettingsCard extends StatelessWidget {
  /// Создаёт карточку с единым скруглением и обводкой.
  const SettingsCard({super.key, required this.child});

  /// Содержимое карточки (список рядов или раскрывающийся блок).
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: theme.dividerColor.withOpacity(0.35),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

/// Фирменный бейдж-иконка слева от названия пункта настроек.
class SettingsIconBadge extends StatelessWidget {
  /// Создаёт скруглённую иконку с полупрозрачным акцентным фоном.
  const SettingsIconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 20,
  });

  /// Отображаемая иконка.
  final IconData icon;

  /// Акцентный цвет иконки и фона.
  final Color color;

  /// Размер иконки.
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: color, size: size),
    );
  }
}
