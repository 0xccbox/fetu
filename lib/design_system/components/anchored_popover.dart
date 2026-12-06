import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';

import '../motion/app_motion.dart';
import '../theme/app_colors.dart';
import '../typography/app_typography.dart';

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

  /// Оценка высоты окна с [tileCount] строками — для выбора направления.
  static double estimateHeight(int tileCount) =>
      headerHeight + tileHeight * tileCount + gap;
}

/// Показывает компактное мини-окно рядом с виджетом [anchor].
///
/// Окошко «вырастает» из якоря (масштаб от его угла), открывается вниз или
/// вверх в зависимости от свободного места, а строки появляются каскадом
/// ([PopoverCascade]). Это единый паттерн быстрых переключателей: канал
/// подключения на главном экране и компактные настройки.
///
/// [builder] строит содержимое под заголовком (обычно колонку `PopoverTile`).
/// [estimatedHeight] — ориентировочная высота содержимого для выбора
/// направления открытия, см. [PopoverMetrics.estimateHeight].
/// Возвращает значение, переданное в `Navigator.pop`, либо null при закрытии.
Future<T?> showAnchoredPopover<T>(
  BuildContext anchor, {
  required String title,
  required WidgetBuilder builder,
  required double estimatedHeight,
  String? subtitle,
}) {
  final box = anchor.findRenderObject() as RenderBox;
  final origin = box.localToGlobal(Offset.zero);
  return Navigator.of(anchor).push<T>(
    _PopoverRoute<T>(
      anchorRect: origin & box.size,
      screen: MediaQuery.sizeOf(anchor),
      // viewPaddingOf не обнуляется внутри SafeArea, поэтому поповер не залезает под статус-бар.
      padding: MediaQuery.viewPaddingOf(anchor),
      barrierLabelText:
          MaterialLocalizations.of(anchor).modalBarrierDismissLabel,
      title: title,
      subtitle: subtitle,
      builder: builder,
      estimatedHeight: estimatedHeight,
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
    final progress = CurvedAnimation(
      parent: animation,
      curve: Interval(
        begin,
        (begin + 0.45).clamp(0.0, 1.0),
        curve: AppMotion.enterCurve,
      ),
    );
    return AnimatedBuilder(
      animation: progress,
      builder: (context, child) => Opacity(
        opacity: progress.value,
        child: Transform.translate(
          offset: Offset(0, (1 - progress.value) * 10),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Маршрут мини-окна: прозрачный `PopupRoute` с затемнением 16% и анимацией
/// «вырастания» из угла якоря (масштаб 0.6 → 1 с лёгким перелётом).
class _PopoverRoute<T> extends PopupRoute<T> {
  _PopoverRoute({
    required this.anchorRect,
    required this.screen,
    required this.padding,
    required this.barrierLabelText,
    required this.title,
    required this.subtitle,
    required this.builder,
    required this.estimatedHeight,
  }) : openUp = _shouldOpenUp(anchorRect, screen, padding, estimatedHeight);

  final Rect anchorRect;
  final Size screen;
  final EdgeInsets padding;
  final String barrierLabelText;
  final String title;
  final String? subtitle;
  final WidgetBuilder builder;
  final double estimatedHeight;

  /// Открывать ли окошко вверх (внизу экрана не хватает места).
  final bool openUp;

  /// Нужно ли открыть окно вверх: снизу не хватает места ([needed]), а сверху
  /// его больше, чем снизу.
  static bool _shouldOpenUp(
    Rect anchor,
    Size screen,
    EdgeInsets padding,
    double needed,
  ) {
    final below = screen.height - padding.bottom - anchor.bottom;
    final above = anchor.top - padding.top;
    return below < needed && above > below;
  }

  @override
  Color? get barrierColor => AppColors.black.withOpacity(0.16);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => barrierLabelText;

  @override
  Duration get transitionDuration => AppMotion.medium;

  @override
  Duration get reverseTransitionDuration => AppMotion.fast;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final alignment = openUp ? Alignment.bottomRight : Alignment.topRight;
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.popoverCurve,
      reverseCurve: AppMotion.exitCurve,
    );
    return _DismissOnResize(
      child: CustomSingleChildLayout(
        delegate: _PopoverLayout(
          anchor: anchorRect,
          padding: padding,
          openUp: openUp,
        ),
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, child) => Opacity(
            opacity: AppMotion.enterCurve.transform(
              animation.value.clamp(0.0, 1.0),
            ),
            child: Transform.scale(
              scale: lerpDouble(0.6, 1, curved.value)!,
              alignment: alignment,
              child: child,
            ),
          ),
          child: PopoverScope(
            animation: animation,
            child: _PopoverBody(
              title: title,
              subtitle: subtitle,
              builder: builder,
            ),
          ),
        ),
      ),
    );
  }
}

/// Закрывает мини-окно при изменении размера окна приложения.
///
/// Якорь и направление открытия вычислены один раз при показе; на desktop
/// после ресайза окна они устарели бы, поэтому окно просто закрывается.
class _DismissOnResize extends StatefulWidget {
  const _DismissOnResize({required this.child});

  final Widget child;

  @override
  State<_DismissOnResize> createState() => _DismissOnResizeState();
}

class _DismissOnResizeState extends State<_DismissOnResize>
    with WidgetsBindingObserver {
  Size? _initialSize;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _initialSize ??= MediaQuery.sizeOf(context);
  }

  @override
  void didChangeMetrics() {
    final initial = _initialSize;
    if (initial == null || !mounted) return;
    final view = View.of(context);
    final current = view.physicalSize / view.devicePixelRatio;
    if ((current.width - initial.width).abs() > 1 ||
        (current.height - initial.height).abs() > 1) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Ставит окошко под (или над) якорем, выравнивая правые края.
class _PopoverLayout extends SingleChildLayoutDelegate {
  const _PopoverLayout({
    required this.anchor,
    required this.padding,
    required this.openUp,
  });

  final Rect anchor;
  final EdgeInsets padding;
  final bool openUp;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final width = (constraints.maxWidth - PopoverMetrics.margin * 2)
        .clamp(0.0, PopoverMetrics.width);
    final maxHeight =
        (constraints.maxHeight - padding.vertical - PopoverMetrics.margin * 2)
            .clamp(0.0, constraints.maxHeight);
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: maxHeight,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final left = (anchor.right - childSize.width).clamp(
      PopoverMetrics.margin,
      size.width - childSize.width - PopoverMetrics.margin,
    );
    final rawTop = openUp
        ? anchor.top - PopoverMetrics.gap - childSize.height
        : anchor.bottom + PopoverMetrics.gap;
    final minTop = padding.top + PopoverMetrics.margin;
    final maxTop = (size.height -
            padding.bottom -
            PopoverMetrics.margin -
            childSize.height)
        .clamp(minTop, size.height);
    return Offset(
      left,
      rawTop.clamp(minTop, maxTop),
    );
  }

  @override
  bool shouldRelayout(_PopoverLayout old) =>
      anchor != old.anchor || openUp != old.openUp || padding != old.padding;
}

/// Матовая карточка с заголовком и содержимым.
class _PopoverBody extends StatelessWidget {
  const _PopoverBody({
    required this.title,
    required this.subtitle,
    required this.builder,
  });

  final String title;
  final String? subtitle;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = BorderRadius.circular(PopoverMetrics.radius);
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      namesRoute: true,
      label: title,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: [
            BoxShadow(
              color: AppColors.black.withOpacity(0.28),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: shape,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surface.withOpacity(0.92),
                borderRadius: shape,
                border: Border.all(color: scheme.onSurface.withOpacity(0.08)),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: AppTypography.labelMedium.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (subtitle != null)
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.caption.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      builder(context),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
