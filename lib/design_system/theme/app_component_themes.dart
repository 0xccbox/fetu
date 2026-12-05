/// Единые темы интерактивных компонентов: переключатели, чекбоксы, диалоги.
///
/// Принцип дизайна: нейтральный серый в выключенном состоянии и фирменный
/// зелёный (brand) во включённом — как карточки серверов на главном экране.
/// Подключается в `darkTheme` / `lightTheme`, поэтому любой `Switch`,
/// `SwitchListTile`, `Checkbox` или диалог в приложении выглядит одинаково.
library;

import 'package:flutter/material.dart';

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
        return disabled ? color.withOpacity(0.5) : color;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        final disabled = states.contains(WidgetState.disabled);
        final selected = states.contains(WidgetState.selected);
        final color = selected ? brand : trackOff;
        return disabled ? color.withOpacity(0.5) : color;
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
  static DialogTheme dialogTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return DialogTheme(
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
  static ProgressIndicatorThemeData progressTheme(Brightness brightness) {
    return ProgressIndicatorThemeData(color: AppColors.brandFor(brightness));
  }
}
