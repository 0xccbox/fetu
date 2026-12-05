/// Единые длительности и кривые анимаций приложения.
///
/// Все анимации (переходы экранов, мини-окна, переключатели, пульсация
/// статуса) берут значения только отсюда — на Android, Windows и TV движение
/// одинаковое (правила 12 и 23 AGENTS.md: никаких разбросанных `Duration`).
library;

import 'package:flutter/material.dart';

/// Токены движения.
abstract final class AppMotion {
  // --------------------------------------------------------------------------
  // Длительности
  // --------------------------------------------------------------------------

  /// Закрытие мини-окна и мгновенные реакции.
  static const Duration fast = Duration(milliseconds: 160);

  /// Типовое состояние: наведение, выбор, переключатель, плашка.
  static const Duration standard = Duration(milliseconds: 200);

  /// Раскрытие блоков, появление мини-окна.
  static const Duration medium = Duration(milliseconds: 260);

  /// Крупные переходы: шапка статуса, смена экранов.
  static const Duration slow = Duration(milliseconds: 300);

  /// Период «дыхания» индикатора подключения.
  static const Duration pulse = Duration(milliseconds: 1100);

  /// Период медленной пульсации (ожидание, поиск).
  static const Duration pulseSlow = Duration(milliseconds: 1500);

  /// Сколько показывается уведомление о failover.
  static const Duration toastLifetime = Duration(seconds: 4);

  /// Через сколько уведомление о failover начинает плавно скрываться.
  static const Duration toastFadeOutDelay = Duration(seconds: 3);

  // --------------------------------------------------------------------------
  // Кривые
  // --------------------------------------------------------------------------

  /// Основная кривая состояний.
  static const Curve standardCurve = Curves.easeOutCubic;

  /// Раскрытие и сворачивание блоков.
  static const Curve emphasizedCurve = Curves.easeInOutCubic;

  /// Появление элементов.
  static const Curve enterCurve = Curves.easeOut;

  /// Исчезновение элементов.
  static const Curve exitCurve = Curves.easeInCubic;

  /// Мини-окно: «вырастание» с лёгким перелётом.
  static const Curve popoverCurve = Curves.easeOutBack;

  // --------------------------------------------------------------------------
  // Доступность
  // --------------------------------------------------------------------------

  /// Длительность [base] с учётом системной настройки «убрать анимации».
  static Duration resolve(BuildContext context, Duration base) =>
      MediaQuery.maybeDisableAnimationsOf(context) == true
          ? Duration.zero
          : base;
}

/// Единый переход между экранами для всех платформ: fade + лёгкий сдвиг.
///
/// Заменяет разные системные переходы (Zoom на Android, Cupertino на iOS,
/// отсутствие анимации на desktop) одним и тем же движением.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  /// Создаёт единый переход.
  const AppPageTransitionsBuilder();

  static final Animatable<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.04),
    end: Offset.zero,
  ).chain(CurveTween(curve: AppMotion.standardCurve));

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: AppMotion.enterCurve),
      child: SlideTransition(position: animation.drive(_slide), child: child),
    );
  }
}

/// Тема переходов: один билдер на всех платформах.
final PageTransitionsTheme appPageTransitions = PageTransitionsTheme(
  builders: {
    for (final platform in TargetPlatform.values)
      platform: const AppPageTransitionsBuilder(),
  },
);
