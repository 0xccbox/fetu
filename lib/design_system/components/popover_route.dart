part of 'anchored_popover.dart';

/// Маршрут мини-окна: прозрачный `PopupRoute` с мягким затемнением и анимацией
/// «вырастания» из угла якоря (масштаб 0.6 → 1 с лёгким перелётом).
class _PopoverRoute<T> extends PopupRoute<T> {
  _PopoverRoute({
    required this.anchorRect,
    required this.screen,
    required this.padding,
    required this.barrierAlpha,
    required this.barrierLabelText,
    required this.title,
    required this.subtitle,
    this.subtitleMaxLines = 2,
    required this.builder,
    required this.estimatedHeight,
    required Duration transitionDuration,
    required Duration reverseTransitionDuration,
  })  : _transitionDuration = transitionDuration,
        _reverseTransitionDuration = reverseTransitionDuration,
        openUp = _shouldOpenUp(anchorRect, screen, padding, estimatedHeight);

  final Rect anchorRect;
  final Size screen;
  final EdgeInsets padding;
  final double barrierAlpha;
  final String barrierLabelText;
  final String title;
  final String? subtitle;
  final int subtitleMaxLines;
  final WidgetBuilder builder;
  final double estimatedHeight;
  final Duration _transitionDuration;
  final Duration _reverseTransitionDuration;

  /// Открывать ли окошко вверх (внизу экрана не хватает места).
  final bool openUp;

  CurvedAnimation? _scaleAnimation;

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
  Color? get barrierColor => AppColors.black.withValues(alpha: barrierAlpha);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => barrierLabelText;

  @override
  Duration get transitionDuration => _transitionDuration;

  @override
  Duration get reverseTransitionDuration => _reverseTransitionDuration;

  @override
  void dispose() {
    _scaleAnimation?.dispose();
    _scaleAnimation = null;
    super.dispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final dir = Directionality.of(context);
    final alignment =
        (openUp ? AlignmentDirectional.bottomEnd : AlignmentDirectional.topEnd)
            .resolve(dir);
    final curved = _scaleAnimation ??= CurvedAnimation(
      parent: animation,
      curve: AppMotion.popoverCurve,
      reverseCurve: AppMotion.exitCurve,
    );
    final insetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final dynamicPadding = padding.copyWith(
      bottom: math.max(padding.bottom, insetsBottom),
    );
    return _DismissOnResize(
      child: CustomSingleChildLayout(
        delegate: _PopoverLayout(
          anchor: anchorRect,
          padding: dynamicPadding,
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
              subtitleMaxLines: subtitleMaxLines,
              builder: builder,
            ),
          ),
        ),
      ),
    );
  }
}

/// Закрывает мини-окно при реальном изменении размера окна (сравнивает
/// одинаковую метрику [View.of], не реагируя на клампинг [AppFrame]).
class _DismissOnResize extends StatefulWidget {
  const _DismissOnResize({required this.child});

  final Widget child;

  @override
  State<_DismissOnResize> createState() => _DismissOnResizeState();
}

class _DismissOnResizeState extends State<_DismissOnResize>
    with WidgetsBindingObserver {
  Size? _initialViewSize;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialViewSize == null) {
      final view = View.of(context);
      _initialViewSize = view.physicalSize / view.devicePixelRatio;
    }
  }

  @override
  void didChangeMetrics() {
    final initial = _initialViewSize;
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
    required this.subtitleMaxLines,
    required this.builder,
  });

  final String title;
  final String? subtitle;
  final int subtitleMaxLines;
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
      child: RepaintBoundary(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            boxShadow: [
              BoxShadow(
                color: AppColors.black.withValues(alpha: 0.28),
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
                  color: scheme.surface.withValues(alpha: 0.92),
                  borderRadius: shape,
                  border: Border.all(
                    color: scheme.onSurface.withValues(alpha: 0.08),
                  ),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: Shortcuts(
                    shortcuts: const <ShortcutActivator, Intent>{
                      SingleActivator(LogicalKeyboardKey.escape):
                          DismissIntent(),
                      SingleActivator(LogicalKeyboardKey.goBack):
                          DismissIntent(),
                    },
                    child: Actions(
                      actions: <Type, Action<Intent>>{
                        DismissIntent: CallbackAction<DismissIntent>(
                          onInvoke: (_) {
                            Navigator.of(context).maybePop();
                            return null;
                          },
                        ),
                      },
                      child: FocusTraversalGroup(
                        policy: ReadingOrderTraversalPolicy(),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(10, 8, 10, 6),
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
                                        maxLines: subtitleMaxLines,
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
            ),
          ),
        ),
      ),
    );
  }
}
