/// Семантическая палитра, зависящая от яркости темы.
///
/// Заменяет повторяющиеся в фичах конструкции
/// `isDark ? AppColors.darkX : AppColors.lightX`: цвет меняется в одном месте.
library;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Набор семантических цветов одной яркости.
@immutable
class AppPalette {
  /// Создаёт палитру.
  const AppPalette._({
    required this.background,
    required this.surface,
    required this.surfaceVariant,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
  });

  /// Тёмная палитра.
  static const AppPalette dark = AppPalette._(
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    surfaceVariant: AppColors.darkSurfaceVariant,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    border: AppColors.darkBorder,
  );

  /// Светлая палитра.
  static const AppPalette light = AppPalette._(
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    surfaceVariant: AppColors.lightSurfaceVariant,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    border: AppColors.lightBorder,
  );

  /// Палитра для яркости [brightness].
  static AppPalette of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  /// Фон экрана.
  final Color background;

  /// Карточки и шторки.
  final Color surface;

  /// Вторичная поверхность.
  final Color surfaceVariant;

  /// Основной текст.
  final Color textPrimary;

  /// Вторичный текст.
  final Color textSecondary;

  /// Границы и разделители.
  final Color border;
}

/// Доступ к палитре текущей темы: `context.palette.textPrimary`.
extension AppPaletteContext on BuildContext {
  /// Палитра по яркости текущей темы.
  AppPalette get palette => AppPalette.of(Theme.of(this).brightness);
}
