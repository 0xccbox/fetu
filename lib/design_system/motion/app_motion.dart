/// Единые длительности и кривые анимаций приложения.
///
/// Все анимации (переходы экранов, мини-окна, переключатели, пульсация
/// статуса) берут значения только отсюда — на Android, Windows и TV движение
/// одинаковое (правила 12 и 23 AGENTS.md: никаких разбросанных `Duration`).
/// Кривые подобраны по ощущению системных анимаций Apple: быстрый мягкий
/// разгон, длинное плавное затухание и почти незаметный «довод» в конце.
library;

import 'package:material_ui/material_ui.dart';

/// Токены движения.
abstract final class AppMotion {
  // --------------------------------------------------------------------------
  // Длительности
  // --------------------------------------------------------------------------

  /// Закрытие мини-окна и мгновенные реакции.
  static const Duration fast = Duration(milliseconds: 160);

  /// Типовое состояние: наведение, выбор, переключатель, плашка.
  static const Duration standard = Duration(milliseconds: 220);

  /// Раскрытие блоков, появление мини-окна, смена вкладок.
  static const Duration medium = Duration(milliseconds: 300);

  /// Крупные переходы: шапка статуса, смена экранов.
  static const Duration slow = Duration(milliseconds: 360);

  /// Мягкий подъём нижней шторки.
  static const Duration sheet = Duration(milliseconds: 340);

  /// Шаг каскадного появления строк списка.
  static const Duration stagger = Duration(milliseconds: 32);

  /// Один мягкий блик по строкам-скелетонам загрузки.
  static const Duration shimmer = Duration(milliseconds: 1100);

  /// Период «дыхания» индикатора подключения.
  static const Duration pulse = Duration(milliseconds: 1100);

  /// Период медленной пульсации (ожидание, поиск).
  static const Duration pulseSlow = Duration(milliseconds: 1500);

  /// Сколько показывается уведомление о failover.
  static const Duration toastLifetime = Duration(seconds: 4);

  /// Через сколько уведомление о failover начинает плавно скрываться.
  static const Duration toastFadeOutDelay = Duration(seconds: 3);

  /// Сколько держится короткое подтверждение действия (микроуведомление).
  static const Duration noticeLifetime = Duration(milliseconds: 2800);

  // --------------------------------------------------------------------------
  // Кривые
  // --------------------------------------------------------------------------

  /// Основная кривая состояний: быстро стартует и мягко останавливается.
  static const Curve standardCurve = Cubic(0.2, 0.0, 0.0, 1.0);

  /// Раскрытие и сворачивание блоков: пружинистое, но без перелёта,
  /// как раскрытие групп в настройках iOS.
  static const Curve emphasizedCurve = Cubic(0.32, 0.72, 0.0, 1.0);

  /// Пружинистый довод для переключателей и «живых» элементов.
  static const Curve springCurve = Cubic(0.30, 1.14, 0.50, 1.0);

  /// Появление элементов: мягкий вход без рывка.
  static const Curve enterCurve = Cubic(0.25, 0.46, 0.45, 0.94);

  /// Исчезновение элементов: спокойное затухание.
  static const Curve exitCurve = Cubic(0.4, 0.0, 1.0, 1.0);

  /// Мини-окно: «вырастание» с едва заметным доводом.
  static const Curve popoverCurve = Cubic(0.2, 1.12, 0.32, 1.0);

  /// Подъём нижней шторки.
  static const Curve sheetCurve = Cubic(0.32, 0.72, 0.0, 1.0);

  // --------------------------------------------------------------------------
  // Доступность и каскад
  // --------------------------------------------------------------------------

  /// Длительность [base] с учётом системной настройки «убрать анимации».
  static Duration resolve(BuildContext context, Duration base) =>
      MediaQuery.maybeDisableAnimationsOf(context) == true
          ? Duration.zero
          : base;

  /// Задержка появления строки с номером [index] (не больше 6 шагов).
  static Duration staggerDelay(int index) {
    final clamped = index < 0 ? 0 : (index > 6 ? 6 : index);
    return stagger * clamped;
  }
}

/// Единый переход между экранами для всех платформ: мягкий сдвиг вправо-влево
/// с проявлением; предыдущий экран слегка отходит и приглушается, как в
/// навигации iOS. Заменяет разные системные переходы (Zoom на Android,
/// Cupertino на iOS, отсутствие анимации на desktop) одним и тем же движением.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  /// Создаёт единый переход.
  const AppPageTransitionsBuilder();

  static final Animatable<double> _exitDim = Tween<double>(
    begin: 1,
    end: 0.88,
  ).chain(CurveTween(curve: AppMotion.standardCurve));

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) return child;
    // В RTL-локалях (урду) горизонтальный сдвиг зеркалится, чтобы переход
    // ощущался «с той же стороны», что и навигация.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final enterSlide = Tween<Offset>(
      begin: Offset(rtl ? -0.055 : 0.055, 0),
      end: Offset.zero,
    ).chain(CurveTween(curve: AppMotion.standardCurve));
    final exitSlide = Tween<Offset>(
      begin: Offset.zero,
      end: Offset(rtl ? 0.028 : -0.028, 0),
    ).chain(CurveTween(curve: AppMotion.standardCurve));
    final incoming = FadeTransition(
      opacity: animation.drive(
        CurveTween(curve: AppMotion.enterCurve),
      ),
      child: SlideTransition(
        position: animation.drive(enterSlide),
        child: child,
      ),
    );
    return FadeTransition(
      opacity: secondaryAnimation.drive(_exitDim),
      child: SlideTransition(
        position: secondaryAnimation.drive(exitSlide),
        child: incoming,
      ),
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
