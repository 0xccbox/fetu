/// Конфигурация тем приложения (светлая и тёмная).
///
/// Тёмная тема — основная, светлая — опциональная.
/// Используется Material Design 3 (useMaterial3: true).
library;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import '../motion/app_motion.dart';
import '../typography/app_typography.dart';
import 'app_colors.dart';
import 'app_component_themes.dart';

final Map<TargetPlatform, ThemeData> _darkThemes =
    <TargetPlatform, ThemeData>{};
final Map<TargetPlatform, ThemeData> _lightThemes =
    <TargetPlatform, ThemeData>{};

/// Основная тема приложения (тёмная).
///
/// Базируется на глубоком slate (#0B0E14) с холодными акцентами.
/// Собирается один раз на платформу: [MaterialApp] перестраивается на каждое
/// изменение языка/режима, а построение [ThemeData] — заметная работа.
ThemeData get darkTheme {
  final platform = defaultTargetPlatform;
  final cached = _darkThemes[platform];
  if (cached != null) return cached;
  return _darkThemes[platform] = _buildTheme(
    platform: platform,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.accentCool,
      onPrimary: AppColors.darkBackground,
      primaryContainer: AppColors.brandContainerDark,
      onPrimaryContainer: AppColors.accentCool,
      secondary: AppColors.accentCoolAlt,
      onSecondary: AppColors.darkBackground,
      secondaryContainer: AppColors.brandContainerDark,
      onSecondaryContainer: AppColors.accentCool,
      tertiary: AppColors.accentWarm,
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkTextPrimary,
      onSurfaceVariant: AppColors.darkTextSecondary,
      error: AppColors.statusError,
      onError: AppColors.darkTextPrimary,
      outline: AppColors.darkBorder,
      outlineVariant: AppColors.darkSurfaceVariant,
    ),
    scaffoldBg: AppColors.darkBackground,
    cardBg: AppColors.darkSurface,
    borderColor: AppColors.darkBorder,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    inputFill: AppColors.darkSurfaceVariant,
    // Фокус — только рамка 2 px (FocusHighlightBox/кнопки), без зелёной заливки.
    focusColor: AppColors.transparent,
  );
}

/// Светлая тема (опциональная).
///
/// Инверсия тёмной темы для дневного использования. Собирается один раз на
/// платформу.
ThemeData get lightTheme {
  final platform = defaultTargetPlatform;
  final cached = _lightThemes[platform];
  if (cached != null) return cached;
  return _lightThemes[platform] = _buildTheme(
    platform: platform,
    brightness: Brightness.light,
    colorScheme: const ColorScheme.light(
      primary: AppColors.brandOnLight,
      onPrimary: AppColors.white,
      primaryContainer: AppColors.brandContainerLight,
      onPrimaryContainer: AppColors.brandOnLight,
      secondary: AppColors.brandOnLight,
      onSecondary: AppColors.white,
      secondaryContainer: AppColors.brandContainerLight,
      onSecondaryContainer: AppColors.brandOnLight,
      tertiary: AppColors.accentWarm,
      surface: AppColors.lightSurface,
      onSurface: AppColors.lightTextPrimary,
      onSurfaceVariant: AppColors.lightTextSecondary,
      error: AppColors.lightErrorText,
      onError: Colors.white,
      outline: AppColors.lightBorder,
      outlineVariant: AppColors.lightSurfaceVariant,
    ),
    scaffoldBg: AppColors.lightBackground,
    cardBg: AppColors.lightSurface,
    borderColor: AppColors.lightBorder,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    inputFill: AppColors.lightSurfaceVariant,
    focusColor: AppColors.transparent,
  );
}

ThemeData _buildTheme({
  required TargetPlatform platform,
  required Brightness brightness,
  required ColorScheme colorScheme,
  required Color scaffoldBg,
  required Color cardBg,
  required Color borderColor,
  required Color textPrimary,
  required Color textSecondary,
  required Color inputFill,
  required Color focusColor,
}) {
  return ThemeData(
    useMaterial3: true,
    platform: platform,
    brightness: brightness,
    // Inter подключается явно в AppTypography; запасной шрифт нужен и
    // стандартным текстам Material (кнопки, подсказки), которые его не задают.
    fontFamilyFallback: AppTypography.arabicScriptFallback,
    pageTransitionsTheme: appPageTransitions,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: scaffoldBg,
    dividerColor: borderColor,
    focusColor: focusColor,
    switchTheme: AppComponentThemes.switchTheme(brightness),
    checkboxTheme: AppComponentThemes.checkboxTheme(brightness),
    radioTheme: AppComponentThemes.radioTheme(brightness),
    dialogTheme: AppComponentThemes.dialogTheme(brightness),
    snackBarTheme: AppComponentThemes.snackBarTheme(brightness),
    progressIndicatorTheme: AppComponentThemes.progressTheme(brightness),
    cardTheme: CardThemeData(
      color: cardBg,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor, width: 1),
      ),
    ),
    elevatedButtonTheme: AppComponentThemes.elevatedButtonTheme(brightness),
    filledButtonTheme: AppComponentThemes.filledButtonTheme(brightness),
    outlinedButtonTheme: AppComponentThemes.outlinedButtonTheme(brightness),
    textButtonTheme: TextButtonThemeData(
      style: AppComponentThemes.focusableButtonStyle(brightness),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: AppComponentThemes.focusableButtonStyle(brightness, radius: 999),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scaffoldBg,
      foregroundColor: textPrimary,
      elevation: 0,
      centerTitle: true,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cardBg,
      modalBackgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      dragHandleColor: colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
      dragHandleSize: const Size(36, 4),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: inputFill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: AppColors.brandFor(brightness),
          width: 2,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.statusError),
      ),
      labelStyle: TextStyle(color: textSecondary),
      hintStyle: TextStyle(color: textSecondary),
    ),
  );
}
