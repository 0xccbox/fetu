/// Единые темы интерактивных компонентов: переключатели, чекбоксы, диалоги, кнопки.
///
/// Принцип дизайна: нейтральный серый в выключенном состоянии и фирменный
/// зелёный (brand) во включённом — как карточки серверов на главном экране.
/// Все кнопки поддерживают явную рамку фокуса для Android TV и клавиатуры.
library;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Фабрики тем компонентов для заданной яркости.
abstract final class AppComponentThemes {
  /// Радиус скругления диалогов и шторок (совпадает с мини-окнами).
  static const double dialogRadius = 22;

  /// Переключатель: серая дорожка выключен, зелёная включён, без обводки.
  static SwitchThemeData switchTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final brand = AppColors.brandFor(brightness);
    final thumbOff =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final trackOff =
        isDark ? AppColors.darkSurfaceVariant : AppColors.lightBorder;
    return SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        final disabled = states.contains(WidgetState.disabled);
        final selected = states.contains(WidgetState.selected);
        final color = selected ? AppColors.white : thumbOff;
        return disabled ? color.withValues(alpha: 0.5) : color;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        final disabled = states.contains(WidgetState.disabled);
        final selected = states.contains(WidgetState.selected);
        final color = selected ? brand : trackOff;
        return disabled ? color.withValues(alpha: 0.5) : color;
      }),
      trackOutlineColor: WidgetStateProperty.all(AppColors.transparent),
    );
  }

  /// Чекбокс: зелёная заливка в выбранном состоянии.
  static CheckboxThemeData checkboxTheme(Brightness brightness) {
    final brand = AppColors.brandFor(brightness);
    return CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? brand
            : AppColors.transparent,
      ),
      checkColor: WidgetStateProperty.all(AppColors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    );
  }

  /// Радио-кнопка: зелёная в выбранном состоянии.
  static RadioThemeData radioTheme(Brightness brightness) {
    final brand = AppColors.brandFor(brightness);
    final off = brightness == Brightness.dark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    return RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? brand : off,
      ),
    );
  }

  /// Диалоги: мягкое скругление как у мини-окон.
  static DialogThemeData dialogTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return DialogThemeData(
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(dialogRadius),
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
    );
  }

  /// Уведомления: плавающая плашка со скруглением.
  static SnackBarThemeData snackBarTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor:
          isDark ? AppColors.darkSurfaceVariant : AppColors.lightTextPrimary,
      contentTextStyle: TextStyle(
        color: isDark ? AppColors.darkTextPrimary : AppColors.white,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
  }

  /// Индикаторы загрузки в фирменном цвете.
  static ProgressIndicatorThemeData progressTheme(Brightness brightness) =>
      ProgressIndicatorThemeData(color: AppColors.brandFor(brightness));

  /// Основная приподнятая кнопка с контрастной рамкой фокуса.
  static ElevatedButtonThemeData elevatedButtonTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return ElevatedButtonThemeData(
      style: focusableButtonStyle(
        brightness,
        radius: 8,
        focusBorderColor:
            isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
        focusBorderWidth: 2.5,
        base: ElevatedButton.styleFrom(
          backgroundColor:
              isDark ? AppColors.accentCool : AppColors.brandOnLight,
          foregroundColor: isDark ? AppColors.darkBackground : AppColors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  /// Заполненная кнопка с контрастной рамкой фокуса (видима на бренд-заливке).
  static FilledButtonThemeData filledButtonTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return FilledButtonThemeData(
      style: focusableButtonStyle(
        brightness,
        focusBorderColor:
            isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
        focusBorderWidth: 2.5,
        base: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  /// Контурная кнопка с рамкой фокуса.
  static OutlinedButtonThemeData outlinedButtonTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return OutlinedButtonThemeData(
      style: focusableButtonStyle(
        brightness,
        base: OutlinedButton.styleFrom(
          foregroundColor:
              isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  /// Явная рамка и подсветка фокуса для кнопок на Android TV и клавиатуре.
  static ButtonStyle focusableButtonStyle(
    Brightness brightness, {
    ButtonStyle? base,
    double radius = 14,
    Color? focusBorderColor,
    double focusBorderWidth = 2,
  }) {
    final ringColor = focusBorderColor ?? AppColors.brandFor(brightness);
    final side = WidgetStateProperty.resolveWith<BorderSide?>((states) {
      if (states.contains(WidgetState.focused)) {
        return BorderSide(color: ringColor, width: focusBorderWidth);
      }
      return base?.side?.resolve(states);
    });
    final overlay = WidgetStateProperty.resolveWith<Color?>((states) {
      // Фокус показывает только рамка 2 px — без цветной заливки поверхности.
      if (states.contains(WidgetState.focused)) return AppColors.transparent;
      return base?.overlayColor?.resolve(states);
    });
    return (base ?? const ButtonStyle()).copyWith(
      side: side,
      overlayColor: overlay,
      shape: base?.shape ??
          WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
          ),
    );
  }
}
