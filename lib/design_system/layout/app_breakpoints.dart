/// Единые брейкпоинты и классы размера окна (адаптивность Android / Windows / TV).
///
/// Все экраны принимают решения о раскладке только через этот файл:
/// никаких разбросанных `600.0` в экранах и виджетах.
library;

import 'package:flutter/widgets.dart';

/// Класс ширины окна по Material 3 window size classes.
enum WindowSizeClass {
  /// Телефон в портрете: меньше [AppBreakpoints.medium].
  compact,

  /// Планшет / небольшое окно Windows: от [AppBreakpoints.medium].
  medium,

  /// Десктопное окно: от [AppBreakpoints.expanded].
  expanded,

  /// Широкий монитор или телевизор: от [AppBreakpoints.large].
  large;

  /// Раскладка «список слева, статус справа» (правило 20 AGENTS.md).
  bool get isWide => this != WindowSizeClass.compact;

  /// Окно настолько просторное, что контент надо центрировать с лимитом.
  bool get isRoomy => index >= WindowSizeClass.expanded.index;
}

/// Числовые границы и лимиты ширины контента.
abstract final class AppBreakpoints {
  /// Нижняя граница класса [WindowSizeClass.medium] (dp).
  static const double medium = 600;

  /// Нижняя граница класса [WindowSizeClass.expanded] (dp).
  static const double expanded = 840;

  /// Нижняя граница класса [WindowSizeClass.large] (dp).
  static const double large = 1200;

  /// Максимальная ширина «формы» — настройки, диагностика, кабинет (dp).
  static const double formMaxWidth = 640;

  /// Максимальная ширина всего приложения: шире окно остаётся пустым (dp).
  static const double appMaxWidth = 1600;

  /// Доля ширины, отдаваемая списку серверов в широкой раскладке.
  static const double wideListFraction = 0.45;

  /// Минимальная и максимальная ширина списка серверов в широкой раскладке.
  static const double wideListMinWidth = 320;

  /// См. [wideListMinWidth].
  static const double wideListMaxWidth = 560;

  /// Ширина узкого телефона: ниже неё строки перестраиваются (dp).
  static const double compactPhone = 360;

  /// `true`, если ширина [width] меньше [compactPhone].
  static bool isCompact(double width) => width < compactPhone;

  /// Класс размера для ширины [width].
  static WindowSizeClass classify(double width) {
    if (width >= large) return WindowSizeClass.large;
    if (width >= expanded) return WindowSizeClass.expanded;
    if (width >= medium) return WindowSizeClass.medium;
    return WindowSizeClass.compact;
  }

  /// Ширина списка серверов в широком режиме при доступной ширине [total].
  static double wideListWidth(double total) => (total * wideListFraction)
      .clamp(wideListMinWidth, wideListMaxWidth)
      .toDouble();

  /// Горизонтальный отступ, центрирующий контент шириной [maxWidth] в [total].
  static double gutterFor(double total, double maxWidth) =>
      total > maxWidth ? (total - maxWidth) / 2 : 0;
}

/// Короткий доступ к классу размера из [BuildContext].
extension AppLayoutContext on BuildContext {
  /// Класс размера окна (учитывает изменение размера окна на desktop).
  WindowSizeClass get windowSizeClass =>
      AppBreakpoints.classify(MediaQuery.sizeOf(this).width);

  /// `true`, если окно не [WindowSizeClass.compact].
  bool get isWideWindow => windowSizeClass.isWide;

  /// `true`, если ширина экрана меньше [AppBreakpoints.compactPhone].
  bool get isCompactPhone =>
      AppBreakpoints.isCompact(MediaQuery.sizeOf(this).width);
}
