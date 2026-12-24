import 'package:material_ui/material_ui.dart';

import '../../../../design_system/motion/app_motion.dart';
import '../../../../design_system/theme/app_colors.dart';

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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.10),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

/// Фирменный бейдж-иконка слева от названия пункта настроек.
///
/// Единая палитра: серый в покое и зелёный, когда настройка включена —
/// как значки каналов и серверов на главном экране.
class SettingsIconBadge extends StatelessWidget {
  /// Создаёт скруглённую иконку с нейтральным или активным (зелёным) фоном.
  const SettingsIconBadge({
    super.key,
    required this.icon,
    this.active = false,
    this.size = 18,
  });

  /// Отображаемая иконка.
  final IconData icon;

  /// Включена ли настройка (опциональная подсветка бейджа).
  final bool active;

  /// Размер иконки.
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brand = AppColors.brandFor(theme.brightness);
    return AnimatedContainer(
      duration: AppMotion.resolve(context, AppMotion.standard),
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active
            ? brand.withValues(alpha: 0.12)
            : scheme.onSurface.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        icon,
        color: active ? brand : scheme.onSurfaceVariant,
        size: size,
      ),
    );
  }
}
