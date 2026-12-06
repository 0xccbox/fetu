/// Конфигурация тем приложения (светлая и тёмная).
///
/// Тёмная тема — основная, светлая — опциональная.
/// Используется Material Design 3 (useMaterial3: true).
library;

import 'package:flutter/material.dart';
import '../motion/app_motion.dart';
import 'app_colors.dart';
import 'app_component_themes.dart';

/// Основная тема приложения (тёмная).
///
/// Базируется на глубоком slate (#0B0E14) с холодными акцентами.
ThemeData get darkTheme => ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      pageTransitionsTheme: appPageTransitions,

      // ========================================================================
      // ЦВЕТОВАЯ СХЕМА
      // ========================================================================
      colorScheme: const ColorScheme.dark(
        // Основные цвета
        primary: AppColors.accentCool, // Brand
        onPrimary: AppColors.darkBackground,
        primaryContainer: AppColors.brandContainerDark,
        onPrimaryContainer: AppColors.accentCool,
        secondary: AppColors.accentCoolAlt,
        onSecondary: AppColors.darkBackground,
        secondaryContainer: AppColors.brandContainerDark,
        onSecondaryContainer: AppColors.accentCool,
        tertiary: AppColors.accentWarm,

        // Фоны
        surface: AppColors.darkSurface, // Карточки
        onSurface: AppColors.darkTextPrimary, // Текст на поверхностях
        onSurfaceVariant: AppColors.darkTextSecondary,

        // Ошибки
        error: AppColors.statusError,
        onError: AppColors.darkTextPrimary,

        // Границы и overlay
        outline: AppColors.darkBorder,
        outlineVariant: AppColors.darkSurfaceVariant,
      ),

      // ========================================================================
      // БАЗОВЫЕ ЭЛЕМЕНТЫ
      // ========================================================================
      scaffoldBackgroundColor: AppColors.darkBackground,
      dividerColor: AppColors.darkBorder,

      // Единые компоненты: серый → зелёный (см. AppComponentThemes)
      switchTheme: AppComponentThemes.switchTheme(Brightness.dark),
      checkboxTheme: AppComponentThemes.checkboxTheme(Brightness.dark),
      radioTheme: AppComponentThemes.radioTheme(Brightness.dark),
      dialogTheme: AppComponentThemes.dialogTheme(Brightness.dark),
      snackBarTheme: AppComponentThemes.snackBarTheme(Brightness.dark),
      progressIndicatorTheme: AppComponentThemes.progressTheme(Brightness.dark),

      // ========================================================================
      // КАРТОЧКИ
      // ========================================================================
      cardTheme: CardTheme(
        color: AppColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(
            color: AppColors.darkBorder,
            width: 1,
          ),
        ),
      ),

      // ========================================================================
      // КНОПКИ
      // ========================================================================
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accentCool,
          foregroundColor: AppColors.darkBackground,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkTextPrimary,
          side: const BorderSide(color: AppColors.darkBorder),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),

      // ========================================================================
      // APP BAR
      // ========================================================================
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkBackground,
        foregroundColor: AppColors.darkTextPrimary,
        elevation: 0,
        centerTitle: true,
      ),

      // ========================================================================
      // BOTTOM SHEET
      // ========================================================================
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.darkSurface,
        modalBackgroundColor: AppColors.darkSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),

      // ========================================================================
      // INPUT FIELDS
      // ========================================================================
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurfaceVariant,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.accentCool, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.statusError),
        ),
        labelStyle: const TextStyle(color: AppColors.darkTextSecondary),
        hintStyle: const TextStyle(color: AppColors.darkTextSecondary),
      ),
    );

/// Светлая тема (опциональная).
///
/// Инверсия тёмной темы для дневного использования.
ThemeData get lightTheme => ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      pageTransitionsTheme: appPageTransitions,

      // ========================================================================
      // ЦВЕТОВАЯ СХЕМА
      // ========================================================================
      colorScheme: const ColorScheme.light(
        // Основные цвета
        primary: AppColors.brandOnLight,
        onPrimary: AppColors.white,
        primaryContainer: AppColors.brandContainerLight,
        onPrimaryContainer: AppColors.brandOnLight,
        secondary: AppColors.brandOnLight,
        onSecondary: AppColors.white,
        secondaryContainer: AppColors.brandContainerLight,
        onSecondaryContainer: AppColors.brandOnLight,
        tertiary: AppColors.accentWarm,

        // Фоны
        surface: AppColors.lightSurface,
        onSurface: AppColors.lightTextPrimary,
        onSurfaceVariant: AppColors.lightTextSecondary,

        // Ошибки
        error: AppColors.lightErrorText,
        onError: Colors.white,

        // Границы
        outline: AppColors.lightBorder,
        outlineVariant: AppColors.lightSurfaceVariant,
      ),

      // ========================================================================
      // БАЗОВЫЕ ЭЛЕМЕНТЫ
      // ========================================================================
      scaffoldBackgroundColor: AppColors.lightBackground,
      dividerColor: AppColors.lightBorder,

      // Единые компоненты: серый → зелёный (см. AppComponentThemes)
      switchTheme: AppComponentThemes.switchTheme(Brightness.light),
      checkboxTheme: AppComponentThemes.checkboxTheme(Brightness.light),
      radioTheme: AppComponentThemes.radioTheme(Brightness.light),
      dialogTheme: AppComponentThemes.dialogTheme(Brightness.light),
      snackBarTheme: AppComponentThemes.snackBarTheme(Brightness.light),
      progressIndicatorTheme:
          AppComponentThemes.progressTheme(Brightness.light),

      // ========================================================================
      // КАРТОЧКИ
      // ========================================================================
      cardTheme: CardTheme(
        color: AppColors.lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(
            color: AppColors.lightBorder,
            width: 1,
          ),
        ),
      ),

      // ========================================================================
      // КНОПКИ
      // ========================================================================
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.brandOnLight,
          foregroundColor: AppColors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.lightTextPrimary,
          side: const BorderSide(color: AppColors.lightBorder),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),

      // ========================================================================
      // APP BAR
      // ========================================================================
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lightBackground,
        foregroundColor: AppColors.lightTextPrimary,
        elevation: 0,
        centerTitle: true,
      ),

      // ========================================================================
      // BOTTOM SHEET
      // ========================================================================
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.lightSurface,
        modalBackgroundColor: AppColors.lightSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),

      // ========================================================================
      // INPUT FIELDS
      // ========================================================================
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.lightSurfaceVariant,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.accentCool, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.statusError),
        ),
        labelStyle: const TextStyle(color: AppColors.lightTextSecondary),
        hintStyle: const TextStyle(color: AppColors.lightTextSecondary),
      ),
    );
