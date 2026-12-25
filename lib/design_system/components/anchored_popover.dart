import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/app_motion.dart';
import '../theme/app_colors.dart';
import '../typography/app_typography.dart';

part 'popover_route.dart';

/// Размеры и отступы мини-окна, общие для всех его потребителей.
abstract final class PopoverMetrics {
  /// Максимальная ширина карточки.
  static const double width = 292;

  /// Минимальный отступ карточки от края экрана.
  static const double margin = 12;

  /// Зазор между якорем и карточкой.
  static const double gap = 6;

  /// Радиус скругления карточки.
  static const double radius = 18;

  /// Высота заголовка (используется для оценки места).
  static const double headerHeight = 44;

  /// Высота одной строки-варианта (используется для оценки места).
  static const double tileHeight = 48;

  /// Оценка высоты одного дополнительного абзаца пояснения.
  static const double extraLineHeight = 18;

  /// Оценка высоты окна с [tileCount] строками — для выбора направления.
  static double estimateHeight(
    int tileCount, {
    int extraHintLines = 0,
    double textScale = 1.0,
  }) {
    final scale = textScale.clamp(1.0, 2.0);
    return (headerHeight +
                tileHeight * tileCount +
                extraLineHeight * extraHintLines) *
            scale +
        gap;
  }
}

/// Показывает компактное мини-окно рядом с виджетом [anchor].
///
/// Окошко «вырастает» из якоря (масштаб от его угла), открывается вниз или
/// вверх в зависимости от свободного места, а строки появляются каскадом
/// ([PopoverCascade]). При увеличении шрифта ([textScaler]) оценка высоты
/// автоматически масштабируется, чтобы окно открывалось вверх при нехватке места.
Future<T?> showAnchoredPopover<T>(
  BuildContext anchor, {
  required String title,
  required WidgetBuilder builder,
  required double estimatedHeight,
  String? subtitle,
  int subtitleMaxLines = 2,
}) {
  final navigator = Navigator.of(anchor);
  final overlayBox =
      navigator.overlay?.context.findRenderObject() as RenderBox?;
  final box = anchor.findRenderObject() as RenderBox;
  // Позиция маршрута мини-окна считается в координатах Overlay, а не всего
  // окна: на TV/широком экране AppFrame центрирует содержимое шириной до
  // 1600 dp, и глобальный offset сдвигал бы окно относительно якоря.
  final origin = overlayBox != null
      ? box.localToGlobal(Offset.zero, ancestor: overlayBox)
      : box.localToGlobal(Offset.zero);
  final screen = overlayBox?.size ?? MediaQuery.sizeOf(anchor);
  final scale = MediaQuery.textScalerOf(anchor).scale(1.0).clamp(1.0, 2.0);
  final scaledEstimate = estimatedHeight * scale;
  final viewPadding = MediaQuery.viewPaddingOf(anchor);
  final viewInsets = MediaQuery.viewInsetsOf(anchor);
  final effectivePadding = viewPadding.copyWith(
    bottom: math.max(viewPadding.bottom, viewInsets.bottom),
  );
  final isDark = Theme.of(anchor).brightness == Brightness.dark;
  return navigator.push<T>(
    _PopoverRoute<T>(
      anchorRect: origin & box.size,
      screen: screen,
      // viewPaddingOf не обнуляется внутри SafeArea, а viewInsets не даёт
      // клавиатуре перекрыть окно.
      padding: effectivePadding,
      barrierAlpha: isDark ? 0.48 : 0.26,
      barrierLabelText:
          MaterialLocalizations.of(anchor).modalBarrierDismissLabel,
      title: title,
      subtitle: subtitle,
      subtitleMaxLines: subtitleMaxLines,
      builder: builder,
      estimatedHeight: scaledEstimate,
      transitionDuration: AppMotion.resolve(anchor, AppMotion.medium),
      reverseTransitionDuration: AppMotion.resolve(anchor, AppMotion.fast),
    ),
  );
}

/// Передаёт анимацию открытия потомкам для каскадного появления строк.
class PopoverScope extends InheritedWidget {
  /// Создаёт область с анимацией [animation].
  const PopoverScope({
    super.key,
    required this.animation,
    required super.child,
  });

  /// Анимация открытия маршрута (0 → 1).
  final Animation<double> animation;

  /// Анимация ближайшего окна или null, если виджет вне мини-окна.
  static Animation<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PopoverScope>()?.animation;

  @override
  bool updateShouldNotify(PopoverScope oldWidget) =>
      animation != oldWidget.animation;
}

/// Каскадное появление: каждая следующая строка чуть позже и выше.
///
/// Вне [PopoverScope] ничего не анимирует и просто возвращает [child].
class PopoverCascade extends StatelessWidget {
  /// Создаёт обёртку для строки с порядковым номером [index].
  const PopoverCascade({super.key, required this.index, required this.child});

  /// Порядковый номер строки (задаёт задержку появления).
  final int index;

  /// Содержимое строки.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = PopoverScope.maybeOf(context);
    if (animation == null) return child;
    final begin = (0.18 + index * 0.12).clamp(0.0, 0.8);
    final end = (begin + 0.45).clamp(begin + 0.05, 1.0);
    final span = end - begin;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final raw = ((animation.value - begin) / span).clamp(0.0, 1.0);
        final progress = AppMotion.enterCurve.transform(raw);
        return Opacity(
          opacity: progress,
          child: Transform.translate(
            offset: Offset(0, (1 - progress) * 10),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
